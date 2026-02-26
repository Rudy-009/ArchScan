import Foundation
import simd

struct MeshAnalyzer {
    
    // MARK: - Constants
    
    static let archRegionStart: Float = 0.40
    static let archRegionEnd: Float = 0.60
    
    // MARK: - Main Analysis
    
    func analyzeMesh(points: [SIMD3<Float>], floorY: Float) -> FootMeasurement? {
        guard points.count >= 10 else { return nil }
        
        let detector = FootDetector()
        guard let bounds = detector.calculateFootBounds(from: points) else { return nil }
        
        let archMinX = bounds.minX + bounds.footLength * Self.archRegionStart
        let archMaxX = bounds.minX + bounds.footLength * Self.archRegionEnd
        
        let archPoints = points.filter { $0.x >= archMinX && $0.x <= archMaxX }
        let archY: Float
        if archPoints.isEmpty {
            archY = floorY
        } else {
            archY = archPoints.map { $0.y }.max()!
        }
        
        let archHeightMeters: Float = max(archY - floorY, 0.0)
        let archHeightMM: Float = archHeightMeters * 1000.0
        
        let footLengthMeters = bounds.footLength
        let ahi: Float = footLengthMeters > 0 ? archHeightMeters / footLengthMeters : 0.0
        
        let csi: Float = bounds.footWidth > 0
            ? (bounds.midFootWidth / bounds.footWidth) * 100.0
            : 0.0
        
        let footLengthMM = footLengthMeters * 1000.0
        let footWidthMM = bounds.footWidth  * 1000.0
        
        return FootMeasurement(
            side:             .left,
            archHeight:       archHeightMM,
            archHeightIndex:  ahi,
            chippauxIndex:    csi,
            footLength:       footLengthMM,
            footWidth:        footWidthMM
        )
    }
    
    // MARK: - Confidence Estimation
    
    func estimateConfidence(points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0.0 }
        
        let densityScore: Float = min(Float(points.count) / 500.0, 1.0)
        
        let detector = FootDetector()
        guard let bounds = detector.calculateFootBounds(from: points) else {
            return densityScore * 0.5
        }
        
        let archMinX = bounds.minX + bounds.footLength * Self.archRegionStart
        let archMaxX = bounds.minX + bounds.footLength * Self.archRegionEnd
        let archPointCount = points.filter { $0.x >= archMinX && $0.x <= archMaxX }.count
        
        let archCoverageScore: Float = archPointCount > 20 ? 1.0 : Float(archPointCount) / 20.0
        
        return densityScore * 0.6 + archCoverageScore * 0.4
    }
}
