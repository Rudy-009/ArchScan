import Foundation
import simd

/// Analyzes a foot point cloud to produce FootMeasurement values.
struct MeshAnalyzer {

    // MARK: - Constants

    /// Arch region: X-axis 40%–60% of foot length
    static let archRegionStart: Float = 0.40
    static let archRegionEnd:   Float = 0.60

    // MARK: - Main Analysis

    /// Analyzes a foot point cloud and returns a FootMeasurement.
    /// - Parameters:
    ///   - points: World-space foot points (filtered to 0–150 mm above floor)
    ///   - floorY: Y-coordinate of the detected floor plane (meters)
    /// - Returns: FootMeasurement with arch height, AHI, CSI, length, width
    func analyzeMesh(points: [SIMD3<Float>], floorY: Float) -> FootMeasurement? {
        guard points.count >= 10 else { return nil }

        let detector = FootDetector()
        guard let bounds = detector.calculateFootBounds(from: points) else { return nil }

        // --- Arch Height ---
        // Region: X-axis 40%–60% of foot (mid-foot arch area)
        let archMinX = bounds.minX + bounds.footLength * Self.archRegionStart
        let archMaxX = bounds.minX + bounds.footLength * Self.archRegionEnd

        let archPoints = points.filter { $0.x >= archMinX && $0.x <= archMaxX }
        let archY: Float
        if archPoints.isEmpty {
            archY = floorY
        } else {
            archY = archPoints.map { $0.y }.max()!
        }

        // archHeight in mm
        let archHeightMeters: Float = max(archY - floorY, 0.0)
        let archHeightMM: Float     = archHeightMeters * 1000.0

        // --- Arch Height Index (AHI) ---
        // AHI = archHeight(m) / footLength(m)
        let footLengthMeters = bounds.footLength
        let ahi: Float = footLengthMeters > 0 ? archHeightMeters / footLengthMeters : 0.0

        // --- Chippaux-Smirak Index (CSI) ---
        // CSI = (midFootWidth / maxFootWidth) × 100 (%)
        let csi: Float = bounds.footWidth > 0
            ? (bounds.midFootWidth / bounds.footWidth) * 100.0
            : 0.0

        // Convert meter measurements to mm for FootMeasurement
        let footLengthMM = footLengthMeters * 1000.0
        let footWidthMM  = bounds.footWidth  * 1000.0

        return FootMeasurement(
            side:             .left,  // 기본값; 호출처에서 side를 재지정
            archHeight:       archHeightMM,
            archHeightIndex:  ahi,
            chippauxIndex:    csi,
            footLength:       footLengthMM,
            footWidth:        footWidthMM
        )
    }

    // MARK: - Confidence Estimation

    /// Estimates scan quality (0–1) based on point density and coverage.
    func estimateConfidence(points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0.0 }

        // Density-based heuristic: 500+ points = good coverage
        let densityScore: Float = min(Float(points.count) / 500.0, 1.0)

        // Coverage: check that arch region has points
        let detector = FootDetector()
        guard let bounds = detector.calculateFootBounds(from: points) else {
            return densityScore * 0.5
        }

        let archMinX = bounds.minX + bounds.footLength * Self.archRegionStart
        let archMaxX = bounds.minX + bounds.footLength * Self.archRegionEnd
        let archPointCount = points.filter { $0.x >= archMinX && $0.x <= archMaxX }.count

        let archCoverageScore: Float = archPointCount > 20 ? 1.0 : Float(archPointCount) / 20.0

        // Weighted: density 60%, arch coverage 40%
        return densityScore * 0.6 + archCoverageScore * 0.4
    }
}
