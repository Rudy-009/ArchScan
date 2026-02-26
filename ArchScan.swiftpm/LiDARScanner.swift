import ARKit
import RealityKit
import Combine
import Foundation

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
    
    // MARK: - AR Session
    
    let session = ARSession()
    
    // MARK: - Private
    
    private var meshAnchors: [UUID: ARMeshAnchor] = [:]
    private var floorY: Float = 0.0
    private var scanStartDate: Date?
    
    private static let confidenceThreshold: Float = 0.90
    private static let timeoutSeconds: TimeInterval = 3.0
    
    private let detector = FootDetector()
    private let analyzer = MeshAnalyzer()
    
    // MARK: - Init
    
    override init() {
        super.init()
        session.delegate = self
    }
    
    // MARK: - Public API
    
    static var isSupported: Bool {
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }
    
    func startSession() {
        guard Self.isSupported else {
            scanState = .unsupported
            return
        }
        
        let config = ARWorldTrackingConfiguration()
        config.sceneReconstruction = .meshWithClassification
        config.planeDetection = [.horizontal]
        config.frameSemantics = [.sceneDepth, .smoothedSceneDepth]
        
        session.run(config, options: [.resetTracking, .removeExistingAnchors])
        scanStartDate = nil
        meshAnchors = [:]
        floorY = 0.0
        footPoints = []
        confidence = 0.0
        scanState = .scanning(confidence: 0.0)
    }
    
    func pauseSession() {
        session.pause()
    }
    
    func resetScan() {
        meshAnchors = [:]
        floorY = 0.0
        footPoints = []
        confidence = 0.0
        scanStartDate = nil
        startSession()
    }
    
    // MARK: - Analysis Trigger
    
    private func performAnalysis() {
        let anchors = Array(meshAnchors.values)
        let points = detector.extractFootPoints(from: anchors, floorY: floorY)
        
        footPoints = points
        
        guard let measurement = analyzer.analyzeMesh(points: points, floorY: floorY) else {
            scanState = .failed("Failed to analyze the foot point cloud.")
            return
        }
        
        session.pause()
        scanState = .completed(measurement)
    }
    
    private func updateConfidence(from anchors: [ARMeshAnchor]) {
        let points = detector.extractFootPoints(from: anchors, floorY: floorY)
        let newConf = analyzer.estimateConfidence(points: points)
        confidence = newConf
        scanState = .scanning(confidence: newConf)
        
        if !points.isEmpty && scanStartDate == nil {
            scanStartDate = Date()
        }
        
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
