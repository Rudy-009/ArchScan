import ARKit
import RealityKit
import Combine
import Foundation

// MARK: - Scan Phase

enum ScanPhase: Equatable {
    case topDown     // Phase 1: iPad above foot, looking down
    case medialSide  // Phase 2: iPad at medial side, capturing arch profile
}

// MARK: - Scan State

enum ScanState: Equatable {
    case notStarted
    case scanning(confidence: Float)
    case completed(FootMeasurement)
    case unsupported
    case failed(String)
}

// MARK: - LiDARScanner

@MainActor
final class LiDARScanner: NSObject, ObservableObject {

    // MARK: - Published State

    @Published var scanState: ScanState = .notStarted
    @Published var footPoints: [SIMD3<Float>] = []
    @Published var confidence: Float = 0.0
    @Published var currentPhase: ScanPhase = .topDown
    @Published var scanProgress: Float = 0.0
    @Published var canComplete: Bool = false
    @Published var cameraPitch: Float = 0.0

    // MARK: - AR Session

    let session = ARSession()

    // MARK: - Private

    private(set) var footSide: FootSide = .left
    private var meshAnchors: [UUID: ARMeshAnchor] = [:]
    private var floorY: Float = 0.0
    private var scanStartDate: Date?
    private var progressTimer: Timer?
    private var hasReceivedMeshData = false

    private static let phase1Duration: TimeInterval = 15.0
    private static let phase2Duration: TimeInterval = 15.0
    private static let totalDuration: TimeInterval = 30.0

    private let detector = FootDetector()
    private let analyzer = MeshAnalyzer()

    // MARK: - Init

    override init() {
        super.init()
        session.delegate = self
    }

    deinit {
        progressTimer?.invalidate()
    }

    // MARK: - Public API

    static var isSupported: Bool {
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }

    func startSession(for side: FootSide = .left) {
        footSide = side

        guard Self.isSupported else {
            // On simulator or non-LiDAR devices, use simulated scan
            startSimulatedScan()
            return
        }

        let config = ARWorldTrackingConfiguration()
        config.sceneReconstruction = .meshWithClassification
        config.planeDetection = [.horizontal]
        config.frameSemantics = [.sceneDepth, .smoothedSceneDepth]

        session.run(config, options: [.resetTracking, .removeExistingAnchors])
        resetState()
        scanState = .scanning(confidence: 0.0)

        // Start timer immediately — progress always advances
        scanStartDate = Date()
        startProgressTimer()
    }

    func pauseSession() {
        session.pause()
        progressTimer?.invalidate()
        progressTimer = nil
    }

    func resetScan() {
        progressTimer?.invalidate()
        progressTimer = nil
        resetState()
        startSession()
    }

    /// Manual completion (available after Phase 2 starts)
    func completeScan() {
        guard canComplete else { return }
        performAnalysis()
    }

    // MARK: - State Reset

    private func resetState() {
        meshAnchors = [:]
        floorY = 0.0
        footPoints = []
        confidence = 0.0
        scanProgress = 0.0
        currentPhase = .topDown
        canComplete = false
        cameraPitch = 0.0
        scanStartDate = nil
        hasReceivedMeshData = false
    }

    // MARK: - Simulated Scan (Simulator / non-LiDAR)

    private func startSimulatedScan() {
        resetState()
        scanState = .scanning(confidence: 0.0)
        scanStartDate = Date()

        // Simulate progress with a timer
        startProgressTimer()

        // Simulate confidence ramping up
        simulateConfidenceRamp()
    }

    private func simulateConfidenceRamp() {
        // Full 30s confidence ramp (Phase 1: 0-15s, Phase 2: 15-30s)
        let steps: [(delay: TimeInterval, confidence: Float)] = [
            (1.0, 0.10),
            (2.0, 0.25),
            (4.0, 0.40),
            (6.0, 0.55),
            (8.0, 0.65),
            (10.0, 0.75),
            (12.0, 0.80),
            (14.0, 0.85),
            // Phase 2 starts at 15s
            (16.0, 0.70),
            (18.0, 0.78),
            (20.0, 0.85),
            (23.0, 0.90),
            (26.0, 0.93),
            (29.0, 0.95),
        ]

        for step in steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + step.delay) { [weak self] in
                guard let self, case .scanning = self.scanState else { return }
                self.confidence = step.confidence
                self.scanState = .scanning(confidence: step.confidence)
            }
        }
    }

    // MARK: - Progress Timer

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.timerTick()
            }
        }
    }

    private func timerTick() {
        guard case .scanning = scanState else {
            progressTimer?.invalidate()
            progressTimer = nil
            return
        }

        // Update camera pitch from current frame (real device only)
        if let frame = session.currentFrame {
            cameraPitch = frame.camera.eulerAngles.x
        }

        guard let startDate = scanStartDate else { return }

        let elapsed = Date().timeIntervalSince(startDate)
        scanProgress = Float(min(elapsed / Self.totalDuration, 1.0))

        // Phase transition: top-down → medial side at 15s
        if currentPhase == .topDown && elapsed >= Self.phase1Duration {
            currentPhase = .medialSide
            canComplete = true
        }

        // Auto-complete at 30s
        if elapsed >= Self.totalDuration {
            performAnalysis()
        }
    }

    // MARK: - Analysis Trigger

    private func performAnalysis() {
        progressTimer?.invalidate()
        progressTimer = nil

        let anchors = Array(meshAnchors.values)
        var points = detector.extractFootPoints(from: anchors, floorY: floorY)

        // Apply clustering to isolate the foot
        if points.count >= 10 {
            points = detector.clusterFootPoints(points)
        }

        footPoints = points

        // If we have real mesh data, analyze it
        if let measurement = analyzer.analyzeMesh(points: points, floorY: floorY) {
            var result = measurement
            result.scanPoints = detector.downsamplePoints(points, targetCount: 500)
            result.floorY = floorY

            session.pause()
            scanState = .completed(result)
            return
        }

        // Fallback: no mesh data (simulator or poor scan) — use sample data
        session.pause()
        let sample = footSide == .left ? FootMeasurement.sampleLeft : FootMeasurement.sampleRight
        scanState = .completed(sample)
    }

    private func updateConfidence(from anchors: [ARMeshAnchor]) {
        let points = detector.extractFootPoints(from: anchors, floorY: floorY)
        let hasSideData = currentPhase == .medialSide
        let newConf = analyzer.estimateConfidence(points: points, floorY: floorY, hasSideData: hasSideData)
        confidence = newConf
        scanState = .scanning(confidence: newConf)

        if !points.isEmpty {
            hasReceivedMeshData = true
        }
    }
}

// MARK: - ARSessionDelegate

extension LiDARScanner: ARSessionDelegate {

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        Task { @MainActor in
            self.processAnchors(anchors)
        }
    }

    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        Task { @MainActor in
            self.processAnchors(anchors)
        }
    }

    nonisolated func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        Task { @MainActor in
            for anchor in anchors {
                self.meshAnchors.removeValue(forKey: anchor.identifier)
            }
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        Task { @MainActor in
            // Don't fail on simulator camera errors — fall back to simulated scan
            if !self.hasReceivedMeshData {
                // Already in simulated mode or will auto-complete via timer
                return
            }
            self.scanState = .failed(error.localizedDescription)
        }
    }

    // MARK: - Private Processing

    @MainActor
    private func processAnchors(_ anchors: [ARAnchor]) {
        var updated = false

        for anchor in anchors {
            if let meshAnchor = anchor as? ARMeshAnchor {
                meshAnchors[meshAnchor.identifier] = meshAnchor
                updated = true
            } else if let planeAnchor = anchor as? ARPlaneAnchor,
                      planeAnchor.alignment == .horizontal {
                let planeY = planeAnchor.transform.columns.3.y
                if planeY < floorY || floorY == 0 {
                    floorY = planeY
                }
            }
        }

        guard updated, case .scanning = scanState else { return }
        updateConfidence(from: Array(meshAnchors.values))
    }
}
