import ARKit
import RealityKit
import Combine
import Foundation
import simd

// MARK: - Scan State

enum ScanState: Equatable {
    case notStarted
    case scanning
    case completed(FootMeasurement)
    case unsupported
    case failed(String)
}

// MARK: - LiDARScanner (Depth Map Direct Analysis)

@MainActor
final class LiDARScanner: NSObject, ObservableObject {

    // MARK: - Published State

    @Published var scanState: ScanState = .notStarted
    @Published var confidence: Float = 0.0
    @Published var pointCount: Int = 0
    @Published var elapsedTime: TimeInterval = 0
    @Published var footPoints: [SIMD3<Float>] = []

    /// Whether the scan can be manually completed
    var canComplete: Bool {
        elapsedTime >= 15.0 && accumulatedPoints.count >= 5000
    }

    // MARK: - AR Session

    let session = ARSession()

    // MARK: - Private

    private var accumulatedPoints: [SIMD3<Float>] = []
    private var floorY: Float = 0.0
    private var hasFloor: Bool = false
    private var scanStartDate: Date?
    private var depthTimer: Timer?

    private static let autoCompleteSeconds: TimeInterval = 45.0
    private static let targetFrameRate: TimeInterval = 1.0 / 7.0  // ~7fps
    private static let subsampleStep: Int = 4  // every 4th pixel

    private let detector = FootDetector()
    private let analyzer = MeshAnalyzer()

    // MARK: - Init

    override init() {
        super.init()
        session.delegate = self
    }

    // MARK: - Public API

    static var isSupported: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
        #endif
    }

    func startSession() {
        #if targetEnvironment(simulator)
        // Simulator: generate sample data after a delay
        scanState = .scanning
        scanStartDate = Date()
        startSimulatorTimer()
        return
        #else
        guard Self.isSupported else {
            scanState = .unsupported
            return
        }

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.frameSemantics = [.smoothedSceneDepth]

        session.run(config, options: [.resetTracking, .removeExistingAnchors])

        accumulatedPoints = []
        floorY = 0.0
        hasFloor = false
        footPoints = []
        pointCount = 0
        elapsedTime = 0
        confidence = 0.0
        scanStartDate = Date()
        scanState = .scanning

        startDepthTimer()
        #endif
    }

    func pauseSession() {
        stopDepthTimer()
        #if !targetEnvironment(simulator)
        session.pause()
        #endif
    }

    func resetScan() {
        stopDepthTimer()
        accumulatedPoints = []
        floorY = 0.0
        hasFloor = false
        footPoints = []
        pointCount = 0
        elapsedTime = 0
        confidence = 0.0
        scanStartDate = nil
        startSession()
    }

    /// Manual completion triggered by user
    func completeScan() {
        guard canComplete else { return }
        performAnalysis()
    }

    // MARK: - Depth Frame Processing

    private func startDepthTimer() {
        stopDepthTimer()
        depthTimer = Timer.scheduledTimer(withTimeInterval: Self.targetFrameRate, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.processCurrentFrame()
            }
        }
    }

    private func stopDepthTimer() {
        depthTimer?.invalidate()
        depthTimer = nil
    }

    #if targetEnvironment(simulator)
    private func startSimulatorTimer() {
        depthTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                guard case .scanning = self.scanState else {
                    self.stopDepthTimer()
                    return
                }

                if let start = self.scanStartDate {
                    self.elapsedTime = Date().timeIntervalSince(start)
                }

                // Simulate accumulating points
                let simCount = min(Int(self.elapsedTime * 400), 8000)
                self.pointCount = simCount
                self.confidence = min(Float(simCount) / 5000.0, 1.0) * 0.7 + (self.hasFloor ? 0.3 : 0.0)

                // Simulate floor detection after 3 seconds
                if self.elapsedTime > 3 && !self.hasFloor {
                    self.hasFloor = true
                }

                // Auto-complete at timeout
                if self.elapsedTime >= Self.autoCompleteSeconds {
                    self.stopDepthTimer()
                    self.performSimulatorAnalysis()
                }
            }
        }
    }

    private func performSimulatorAnalysis() {
        let samplePoints = FootMeasurement.generateSamplePoints(side: .left)
        self.accumulatedPoints = samplePoints
        self.footPoints = samplePoints
        let measurement = FootMeasurement(
            side: .left,
            archHeight: 14.2,
            archHeightIndex: 0.28,
            chippauxIndex: 52.0,
            footLength: 260.0,
            footWidth: 95.0,
            scanPoints: samplePoints,
            floorY: 0.0
        )
        scanState = .completed(measurement)
    }
    #endif

    private func processCurrentFrame() {
        #if targetEnvironment(simulator)
        return
        #else
        guard case .scanning = scanState else {
            stopDepthTimer()
            return
        }

        guard let frame = session.currentFrame else { return }

        // Update elapsed time
        if let start = scanStartDate {
            elapsedTime = Date().timeIntervalSince(start)
        }

        // Process depth map
        if let sceneDepth = frame.smoothedSceneDepth {
            let newPoints = convertDepthToWorldPoints(
                depthMap: sceneDepth.depthMap,
                camera: frame.camera
            )
            accumulatedPoints.append(contentsOf: newPoints)
            pointCount = accumulatedPoints.count
        }

        // Update confidence
        let pointScore: Float = min(Float(accumulatedPoints.count) / 5000.0, 1.0)
        let timeScore: Float = min(Float(elapsedTime) / 20.0, 1.0)
        let floorScore: Float = hasFloor ? 1.0 : 0.0
        confidence = pointScore * 0.4 + timeScore * 0.3 + floorScore * 0.3

        // Auto-complete at timeout
        if elapsedTime >= Self.autoCompleteSeconds {
            performAnalysis()
        }
        #endif
    }

    #if !targetEnvironment(simulator)
    /// Convert depth pixels to world 3D points, subsampling every Nth pixel
    private func convertDepthToWorldPoints(
        depthMap: CVPixelBuffer,
        camera: ARCamera
    ) -> [SIMD3<Float>] {
        let width = CVPixelBufferGetWidth(depthMap)
        let height = CVPixelBufferGetHeight(depthMap)

        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(depthMap) else { return [] }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(depthMap)
        let floatBuffer = baseAddress.assumingMemoryBound(to: Float32.self)

        let intrinsics = camera.intrinsics
        let fx = intrinsics[0][0]
        let fy = intrinsics[1][1]
        let cx = intrinsics[2][0]
        let cy = intrinsics[2][1]

        let cameraTransform = camera.transform
        let step = Self.subsampleStep

        var points: [SIMD3<Float>] = []
        points.reserveCapacity((width / step) * (height / step))

        let floatsPerRow = bytesPerRow / MemoryLayout<Float32>.size

        for pixelY in stride(from: 0, to: height, by: step) {
            for pixelX in stride(from: 0, to: width, by: step) {
                let depth = floatBuffer[pixelY * floatsPerRow + pixelX]

                // Filter invalid / too-far depths
                guard depth > 0.1 && depth < 1.0 else { continue }

                // Depth pixel to camera-space 3D
                let xCam = (Float(pixelX) - cx) * depth / fx
                let yCam = -(Float(pixelY) - cy) * depth / fy
                let zCam = -depth

                // Camera-space to world-space
                let camPoint = SIMD4<Float>(xCam, yCam, zCam, 1.0)
                let worldPoint = cameraTransform * camPoint

                points.append(SIMD3<Float>(worldPoint.x, worldPoint.y, worldPoint.z))
            }
        }

        return points
    }
    #endif

    // MARK: - Analysis

    private func performAnalysis() {
        stopDepthTimer()

        guard !accumulatedPoints.isEmpty else {
            scanState = .failed("No depth data collected. Please try again.")
            return
        }

        // Use FootDetector to filter by height and cluster
        let footPts: [SIMD3<Float>]
        if hasFloor {
            footPts = detector.extractFootPoints(from: accumulatedPoints, floorY: floorY)
        } else {
            // If no floor detected, estimate floor as lowest Y
            let estimatedFloor = accumulatedPoints.map { $0.y }.min() ?? 0
            floorY = estimatedFloor
            footPts = detector.extractFootPoints(from: accumulatedPoints, floorY: estimatedFloor)
        }

        self.footPoints = footPts

        guard let measurement = analyzer.analyzeMesh(points: footPts, floorY: floorY) else {
            scanState = .failed("Could not identify foot in scan data. Please try again.")
            return
        }

        #if !targetEnvironment(simulator)
        session.pause()
        #endif
        scanState = .completed(measurement)
    }
}

// MARK: - ARSessionDelegate

extension LiDARScanner: ARSessionDelegate {

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        Task { @MainActor in
            self.processPlaneAnchors(anchors)
        }
    }

    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        Task { @MainActor in
            self.processPlaneAnchors(anchors)
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        Task { @MainActor in
            self.stopDepthTimer()
            self.scanState = .failed(error.localizedDescription)
        }
    }

    // MARK: - Private Processing

    @MainActor
    private func processPlaneAnchors(_ anchors: [ARAnchor]) {
        for anchor in anchors {
            if let planeAnchor = anchor as? ARPlaneAnchor,
               planeAnchor.alignment == .horizontal {
                let planeY = planeAnchor.transform.columns.3.y
                if planeY < floorY || !hasFloor {
                    floorY = planeY
                    hasFloor = true
                }
            }
        }
    }
}
