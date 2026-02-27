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

        // NEW: Side-scan arch height algorithm
        // Instead of max(Y) which measures dorsum thickness,
        // find the underside of the foot (lowest Y points above floor)
        // to measure actual arch clearance
        let archHeightMeters: Float
        if archPoints.isEmpty {
            archHeightMeters = 0.0
        } else {
            // Filter out floor-level points (within 5mm of floor)
            let floorThreshold = floorY + 0.005
            let aboveFloorArchPoints = archPoints.filter { $0.y > floorThreshold }

            if aboveFloorArchPoints.count >= 3 {
                // Use 10th percentile Y to find the underside of the arch (noise-robust)
                let sortedY = aboveFloorArchPoints.map { $0.y }.sorted()
                let p10Index = max(0, Int(Float(sortedY.count) * 0.10))
                let archUndersideY = sortedY[min(p10Index, sortedY.count - 1)]
                archHeightMeters = max(archUndersideY - floorY, 0.0)
            } else {
                // Fallback: use max Y (top-down only data)
                let maxY = archPoints.map { $0.y }.max() ?? floorY
                archHeightMeters = max(maxY - floorY, 0.0)
            }
        }

        let archHeightMM: Float = archHeightMeters * 1000.0

        let footLengthMeters = bounds.footLength
        let ahi: Float = footLengthMeters > 0 ? archHeightMeters / footLengthMeters : 0.0

        let csi: Float = bounds.footWidth > 0
            ? (bounds.midFootWidth / bounds.footWidth) * 100.0
            : 0.0

        let footLengthMM = footLengthMeters * 1000.0
        let footWidthMM = bounds.footWidth * 1000.0

        // Downsample points for visualization
        let vizPoints = detector.downsamplePoints(points, targetCount: 500)

        return FootMeasurement(
            side:             .left,
            archHeight:       archHeightMM,
            archHeightIndex:  ahi,
            chippauxIndex:    csi,
            footLength:       footLengthMM,
            footWidth:        footWidthMM,
            scanPoints:       vizPoints,
            floorY:           floorY
        )
    }

    // MARK: - Confidence Estimation

    /// Estimate scan confidence with density, arch coverage, shape, and side-data factors
    func estimateConfidence(points: [SIMD3<Float>], floorY: Float = 0, hasSideData: Bool = false) -> Float {
        guard !points.isEmpty else { return 0.0 }

        // 1. Density score (30%)
        let densityScore: Float = min(Float(points.count) / 500.0, 1.0)

        let detector = FootDetector()
        guard let bounds = detector.calculateFootBounds(from: points) else {
            return densityScore * 0.3
        }

        // 2. Arch coverage score (25%)
        let archMinX = bounds.minX + bounds.footLength * Self.archRegionStart
        let archMaxX = bounds.minX + bounds.footLength * Self.archRegionEnd
        let archPoints = points.filter { $0.x >= archMinX && $0.x <= archMaxX }
        let archCoverageScore: Float = archPoints.count > 20 ? 1.0 : Float(archPoints.count) / 20.0

        // 3. Shape score (20%) — foot-like aspect ratio
        let aspectRatio = bounds.footLength / max(bounds.footWidth, 0.001)
        let shapeScore: Float
        if aspectRatio >= 2.0 && aspectRatio <= 4.0 {
            shapeScore = 1.0
        } else if aspectRatio >= 1.5 && aspectRatio <= 5.0 {
            shapeScore = 0.6
        } else {
            shapeScore = 0.2
        }

        // 4. Side data score (25%)
        let sideDataScore: Float
        if hasSideData {
            // Check if we have low-Y points in the arch region (actual underside data)
            let floorThreshold = floorY + 0.005
            let lowArchPoints = archPoints.filter { $0.y > floorThreshold && $0.y < floorY + 0.050 }
            sideDataScore = lowArchPoints.count >= 5 ? 1.0 : Float(lowArchPoints.count) / 5.0
        } else {
            sideDataScore = 0.0
        }

        return densityScore * 0.30
             + archCoverageScore * 0.25
             + shapeScore * 0.20
             + sideDataScore * 0.25
    }
}
