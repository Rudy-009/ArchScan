import Foundation
import simd

struct MeshAnalyzer {

    // MARK: - Constants

    static let archRegionStart: Float = 0.40
    static let archRegionEnd: Float = 0.60
    static let minimumPointCount: Int = 100  // Increased for depth-accumulated clouds

    // MARK: - Main Analysis

    func analyzeMesh(points: [SIMD3<Float>], floorY: Float) -> FootMeasurement? {
        guard points.count >= Self.minimumPointCount else { return nil }

        let detector = FootDetector()
        guard let bounds = detector.calculateFootBounds(from: points) else { return nil }

        let archMinX = bounds.minX + bounds.footLength * Self.archRegionStart
        let archMaxX = bounds.minX + bounds.footLength * Self.archRegionEnd

        let archPoints = points.filter { $0.x >= archMinX && $0.x <= archMaxX }

        // Use 90th percentile Y for noise robustness instead of raw max
        let archY: Float
        if archPoints.isEmpty {
            archY = floorY
        } else {
            archY = percentile(archPoints.map { $0.y }, p: 0.90)
        }

        let archHeightMeters: Float = max(archY - floorY, 0.0)
        let archHeightMM: Float = archHeightMeters * 1000.0

        let footLengthMeters = bounds.footLength
        let ahi: Float = footLengthMeters > 0 ? archHeightMeters / footLengthMeters : 0.0

        let csi: Float = bounds.footWidth > 0
            ? (bounds.midFootWidth / bounds.footWidth) * 100.0
            : 0.0

        let footLengthMM = footLengthMeters * 1000.0
        let footWidthMM = bounds.footWidth * 1000.0

        return FootMeasurement(
            side: .left,
            archHeight: archHeightMM,
            archHeightIndex: ahi,
            chippauxIndex: csi,
            footLength: footLengthMM,
            footWidth: footWidthMM,
            scanPoints: points,
            floorY: floorY
        )
    }

    // MARK: - Confidence Estimation

    func estimateConfidence(points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0.0 }

        // Density score: target 5000+ points for depth-accumulated clouds
        let densityScore: Float = min(Float(points.count) / 5000.0, 1.0)

        let detector = FootDetector()
        guard let bounds = detector.calculateFootBounds(from: points) else {
            return densityScore * 0.3
        }

        // Arch coverage score
        let archMinX = bounds.minX + bounds.footLength * Self.archRegionStart
        let archMaxX = bounds.minX + bounds.footLength * Self.archRegionEnd
        let archPointCount = points.filter { $0.x >= archMinX && $0.x <= archMaxX }.count
        let archCoverageScore: Float = archPointCount > 200 ? 1.0 : Float(archPointCount) / 200.0

        // Spatial coverage: check that points span a reasonable foot shape
        let spatialScore: Float
        let lengthMM = bounds.footLength * 1000.0
        let widthMM = bounds.footWidth * 1000.0
        if lengthMM > 150 && lengthMM < 400 && widthMM > 50 && widthMM < 200 {
            spatialScore = 1.0
        } else if lengthMM > 100 && widthMM > 30 {
            spatialScore = 0.5
        } else {
            spatialScore = 0.2
        }

        return densityScore * 0.4 + archCoverageScore * 0.3 + spatialScore * 0.3
    }

    // MARK: - Percentile Helper

    private func percentile(_ values: [Float], p: Float) -> Float {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let index = Int(Float(sorted.count - 1) * p)
        return sorted[min(index, sorted.count - 1)]
    }
}
