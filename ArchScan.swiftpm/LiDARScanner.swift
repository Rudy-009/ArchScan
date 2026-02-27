import ARKit
import RealityKit
import Combine
import Foundation

// MARK: - Scan State

enum ScanState: Equatable {
    case notStarted
    case scanning(phase: ScanPhase, confidence: Float)
    case waitingForMedial
    case completed(FootMeasurement)
    case unsupported
    case failed(String)
}

// MARK: - Debug Info

struct ScanDebugInfo: Equatable {
    var meshAnchorCount: Int = 0
    var rawPointCount: Int = 0
    var cleanedPointCount: Int = 0
    var floorY: Float = 0.0
    var cameraPitchDeg: Float = 0.0
    var elapsedSeconds: Double = 0.0
    var storedTopDownCount: Int = 0
    var lastFailureReason: String = ""
    var qualityConfidence: Float = 0.0
    var densityConfidence: Float = 0.0
}

// MARK: - LiDARScanner

@MainActor
final class LiDARScanner: NSObject, ObservableObject {

    // MARK: - Published State

    @Published var scanState: ScanState = .notStarted
    @Published var currentPhase: ScanPhase = .topDown
    @Published var confidence: Float = 0.0
    @Published var pointCount: Int = 0
    @Published var isCameraAngleValid: Bool = false
    @Published var debugInfo: ScanDebugInfo = ScanDebugInfo()

    // MARK: - AR Session

    let session = ARSession()

    // MARK: - Private State

    private var meshAnchors: [UUID: ARMeshAnchor] = [:]
    private var floorY: Float = 0.0
    private var phaseStartDate: Date?
    private var storedTopDownPoints: [SIMD3<Float>] = []

    private let detector = FootDetector()
    private let analyzer = MeshAnalyzer()

    // MARK: - Constants

    private static let minScanSeconds: TimeInterval = 8.0
    private static let maxScanSeconds: TimeInterval = 15.0
    private static let confidenceThreshold: Float = 0.85
    private static let targetPointCount: Int = 2000

    // MARK: - Init

    override init() {
        super.init()
        session.delegate = self
    }

    // MARK: - Public API

    static var isSupported: Bool {
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }

    /// Convenience — starts Phase 1 (top-down)
    func startSession() {
        startPhase(.topDown)
    }

    /// Start a specific scan phase
    func startPhase(_ phase: ScanPhase) {
        guard Self.isSupported else {
            scanState = .unsupported
            return
        }

        currentPhase = phase
        phaseStartDate = nil
        confidence = 0.0
        pointCount = 0
        isCameraAngleValid = false
        debugInfo.lastFailureReason = ""

        if phase == .topDown {
            meshAnchors = [:]
            floorY = 0.0
            storedTopDownPoints = []
            debugInfo = ScanDebugInfo()

            let config = ARWorldTrackingConfiguration()
            config.sceneReconstruction = .meshWithClassification
            config.planeDetection = [.horizontal]
            config.frameSemantics = [.sceneDepth, .smoothedSceneDepth]
            session.run(config, options: [.resetTracking, .removeExistingAnchors])
        } else {
            // Phase 2 — keep AR session running (preserve floor detection)
            meshAnchors = [:]
        }

        scanState = .scanning(phase: phase, confidence: 0.0)
    }

    func pauseSession() {
        session.pause()
    }

    func resetScan() {
        startPhase(.topDown)
    }

    // MARK: - Camera Angle Validation

    private func updateCameraAngleValid() {
        guard let frame = session.currentFrame else {
            isCameraAngleValid = false
            debugInfo.cameraPitchDeg = 0
            return
        }

        let transform = frame.camera.transform
        let forward = -SIMD3<Float>(transform.columns.2.x,
                                     transform.columns.2.y,
                                     transform.columns.2.z)
        let pitch = asin(max(-1, min(1, forward.y)))
        debugInfo.cameraPitchDeg = pitch * 180.0 / .pi

        switch currentPhase {
        case .topDown:
            isCameraAngleValid = abs(pitch + .pi / 2) < (20.0 * .pi / 180.0)
        case .medialSide:
            let absAngle = abs(pitch)
            isCameraAngleValid = absAngle >= (30.0 * .pi / 180.0)
                              && absAngle <= (60.0 * .pi / 180.0)
        }
    }

    // MARK: - Phase Completion

    private func completeCurrentPhase() {
        let anchors = Array(meshAnchors.values)
        let rawPoints = detector.extractFootPoints(from: anchors, floorY: floorY)
        let cleanedPoints = detector.extractCleanedFootPoints(from: anchors, floorY: floorY)

        debugInfo.rawPointCount = rawPoints.count
        debugInfo.cleanedPointCount = cleanedPoints.count
        debugInfo.floorY = floorY
        debugInfo.meshAnchorCount = anchors.count

        switch currentPhase {
        case .topDown:
            storedTopDownPoints = cleanedPoints
            debugInfo.storedTopDownCount = cleanedPoints.count
            scanState = .waitingForMedial

        case .medialSide:
            performAnalysis(topDownPoints: storedTopDownPoints, medialPoints: cleanedPoints)
        }
    }

    // MARK: - Analysis

    private func performAnalysis(topDownPoints: [SIMD3<Float>], medialPoints: [SIMD3<Float>]) {
        debugInfo.storedTopDownCount = topDownPoints.count

        // Detailed failure diagnosis
        if topDownPoints.count < 10 {
            let msg = "Top-down points too few: \(topDownPoints.count) (need ≥10). "
                + "Raw: \(debugInfo.rawPointCount), Cleaned: \(debugInfo.cleanedPointCount), "
                + "FloorY: \(String(format: "%.4f", floorY)), Anchors: \(debugInfo.meshAnchorCount)"
            debugInfo.lastFailureReason = msg
            scanState = .failed(msg)
            return
        }

        if medialPoints.count < 10 {
            let msg = "Medial points too few: \(medialPoints.count) (need ≥10). "
                + "Raw: \(debugInfo.rawPointCount), Cleaned: \(debugInfo.cleanedPointCount), "
                + "FloorY: \(String(format: "%.4f", floorY)), Anchors: \(debugInfo.meshAnchorCount)"
            debugInfo.lastFailureReason = msg
            scanState = .failed(msg)
            return
        }

        guard let measurement = analyzer.combinedMeasurement(
            topDownPoints: topDownPoints,
            medialPoints: medialPoints,
            floorY: floorY
        ) else {
            let msg = "combinedMeasurement returned nil. "
                + "TopDown: \(topDownPoints.count) pts, Medial: \(medialPoints.count) pts, "
                + "FloorY: \(String(format: "%.4f", floorY))"
            debugInfo.lastFailureReason = msg
            scanState = .failed(msg)
            return
        }

        var result = measurement
        result.topDownPoints = topDownPoints
        result.medialPoints = medialPoints
        result.floorY = floorY

        session.pause()
        scanState = .completed(result)
    }

    // MARK: - Confidence Update

    private func updateConfidence() {
        let anchors = Array(meshAnchors.values)
        let points = detector.extractFootPoints(from: anchors, floorY: floorY)
        let count = points.count

        pointCount = count
        updateCameraAngleValid()

        let qualityConf = analyzer.estimateConfidence(points: points)
        let densityConf = min(Float(count) / Float(Self.targetPointCount), 1.0)
        let newConf = qualityConf * 0.5 + densityConf * 0.5

        confidence = newConf
        scanState = .scanning(phase: currentPhase, confidence: newConf)

        // Update debug info
        debugInfo.meshAnchorCount = anchors.count
        debugInfo.rawPointCount = count
        debugInfo.floorY = floorY
        debugInfo.qualityConfidence = qualityConf
        debugInfo.densityConfidence = densityConf

        if count > 0 && phaseStartDate == nil {
            phaseStartDate = Date()
        }

        let elapsed = phaseStartDate.map { Date().timeIntervalSince($0) } ?? 0
        debugInfo.elapsedSeconds = elapsed

        let meetsQuality = count >= Self.targetPointCount
            && newConf >= Self.confidenceThreshold
            && elapsed >= Self.minScanSeconds
        let timedOut = elapsed >= Self.maxScanSeconds

        if meetsQuality || timedOut {
            completeCurrentPhase()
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
            self.debugInfo.lastFailureReason = "ARSession error: \(error.localizedDescription)"
            self.scanState = .failed(error.localizedDescription)
        }
    }

    // MARK: - Private Processing

    @MainActor
    private func processAnchors(_ anchors: [ARAnchor]) {
        var meshUpdated = false

        for anchor in anchors {
            if let meshAnchor = anchor as? ARMeshAnchor {
                meshAnchors[meshAnchor.identifier] = meshAnchor
                meshUpdated = true
            } else if let planeAnchor = anchor as? ARPlaneAnchor,
                      planeAnchor.alignment == .horizontal {
                let planeY = planeAnchor.transform.columns.3.y
                if planeY < floorY || floorY == 0 {
                    floorY = planeY
                }
            }
        }

        guard meshUpdated, case .scanning = scanState else { return }
        updateConfidence()
    }
}
