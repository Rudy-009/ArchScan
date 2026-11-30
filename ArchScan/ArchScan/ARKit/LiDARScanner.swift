import ARKit
import RealityKit
import Combine
import Foundation

// MARK: - Scan State

enum ScanState: Equatable {
    case notStarted
    case scanning(confidence: Float)   // 0–1
    case completed(FootMeasurement)
    case unsupported
    case failed(String)
}

// MARK: - LiDARScanner

/// Manages the ARKit LiDAR scanning session and produces a FootMeasurement on completion.
@MainActor
final class LiDARScanner: NSObject, ObservableObject {

    // MARK: - Published State

    @Published var scanState: ScanState       = .notStarted
    @Published var footPoints: [SIMD3<Float>] = []
    @Published var confidence: Float          = 0.0

    // MARK: - AR Session

    /// The underlying AR session — expose so ScanView can attach it to an ARView.
    let session = ARSession()

    // MARK: - Private

    private var meshAnchors: [UUID: ARMeshAnchor] = [:]
    private var floorY: Float                     = 0.0
    private var scanStartDate: Date?

    /// Auto-complete thresholds
    private static let confidenceThreshold: Float = 0.90
    private static let timeoutSeconds: TimeInterval = 3.0

    private let detector  = FootDetector()
    private let analyzer  = MeshAnalyzer()

    // MARK: - Init

    override init() {
        super.init()
        session.delegate = self
    }

    // MARK: - Public API

    /// Checks whether LiDAR scanning is supported on this device.
    static var isSupported: Bool {
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }

    /// Starts the ARKit session with LiDAR mesh reconstruction.
    func startSession() {
        guard Self.isSupported else {
            scanState = .unsupported
            return
        }

        let config = ARWorldTrackingConfiguration()
        config.sceneReconstruction = .meshWithClassification
        config.planeDetection      = [.horizontal]
        config.frameSemantics      = [.sceneDepth, .smoothedSceneDepth]

        session.run(config, options: [.resetTracking, .removeExistingAnchors])
        scanStartDate = nil
        meshAnchors   = [:]
        floorY        = 0.0
        footPoints    = []
        confidence    = 0.0
        scanState     = .scanning(confidence: 0.0)
    }

    /// Pauses the session.
    func pauseSession() {
        session.pause()
    }

    /// Resets and restarts the scanning session.
    func resetScan() {
        meshAnchors   = [:]
        floorY        = 0.0
        footPoints    = []
        confidence    = 0.0
        scanStartDate = nil
        startSession()
    }

    // MARK: - Analysis Trigger

    /// Extracts foot points from current mesh anchors and runs analysis.
    private func performAnalysis() {
        let anchors = Array(meshAnchors.values)
        let points  = detector.extractFootPoints(from: anchors, floorY: floorY)

        footPoints = points

        guard var measurement = analyzer.analyzeMesh(points: points, floorY: floorY) else {
            scanState = .failed("발 포인트 클라우드 분석에 실패했습니다.")
            return
        }

        // 3D 시각화를 위해 포인트 클라우드 데이터 첨부
        measurement.scanPoints = points
        measurement.floorY = floorY

        session.pause()
        scanState = .completed(measurement)
    }

    /// Updates confidence and triggers auto-complete when threshold/timeout is met.
    private func updateConfidence(from anchors: [ARMeshAnchor]) {
        let points     = detector.extractFootPoints(from: anchors, floorY: floorY)
        let newConf    = analyzer.estimateConfidence(points: points)
        confidence     = newConf
        scanState      = .scanning(confidence: newConf)

        // Auto-start timer on first frame with any foot points
        if !points.isEmpty && scanStartDate == nil {
            scanStartDate = Date()
        }

        // Auto-complete: confidence threshold OR timeout
        let elapsed = scanStartDate.map { Date().timeIntervalSince($0) } ?? 0
        if newConf >= Self.confidenceThreshold || elapsed >= Self.timeoutSeconds {
            performAnalysis()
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
                // Use the lowest horizontal plane as the floor reference
                let planeY = planeAnchor.transform.columns.3.y
                if planeY < floorY || floorY == 0 {
                    floorY = planeY
                }
            }
        }

        // Only re-evaluate confidence if we have mesh data
        guard updated, case .scanning = scanState else { return }
        updateConfidence(from: Array(meshAnchors.values))
    }
}
