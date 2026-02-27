import Foundation
import simd

struct MeshAnalyzer {

    // MARK: - Constants

    static let archRegionStart: Float = 0.40
    static let archRegionEnd: Float = 0.60

    // MARK: - Main Analysis (backward compatible)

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
        let footWidthMM = bounds.footWidth * 1000.0

        return FootMeasurement(
            side:             .left,
            archHeight:       archHeightMM,
            archHeightIndex:  ahi,
            chippauxIndex:    csi,
            footLength:       footLengthMM,
            footWidth:        footWidthMM
        )
    }

    // MARK: - Medial Arch Height (strip-based clearance)

    func analyzeMedialArchHeight(points: [SIMD3<Float>], floorY: Float, bounds: FootBounds) -> Float {
        let stripWidth: Float = 0.005  // 5mm strips
        let archMinX = bounds.minX + bounds.footLength * Self.archRegionStart
        let archMaxX = bounds.minX + bounds.footLength * Self.archRegionEnd

        let archPoints = points.filter { $0.x >= archMinX && $0.x <= archMaxX }
        guard !archPoints.isEmpty else { return 0 }

        var maxClearance: Float = 0
        var x = archMinX

        while x < archMaxX {
            let stripEnd = x + stripWidth
            let stripPts = archPoints.filter { $0.x >= x && $0.x < stripEnd }

            // Find the lowest foot-surface point (above floor by > 2mm)
            let footSurface = stripPts.filter { $0.y - floorY > 0.002 }

            if let lowestY = footSurface.map({ $0.y }).min() {
                let clearance = lowestY - floorY
                maxClearance = max(maxClearance, clearance)
            }

            x += stripWidth
        }

        return maxClearance * 1000.0  // mm
    }

    // MARK: - Combined 2-Phase Measurement

    func combinedMeasurement(
        topDownPoints: [SIMD3<Float>],
        medialPoints: [SIMD3<Float>],
        floorY: Float
    ) -> FootMeasurement? {
        // Top-down → footprint metrics (length, width, CSI)
        guard let topDown = analyzeMesh(points: topDownPoints, floorY: floorY) else {
            return nil
        }

        let detector = FootDetector()

        // Try medial arch clearance first
        if !medialPoints.isEmpty,
           let medialBounds = detector.calculateFootBounds(from: medialPoints) {
            let medialArch = analyzeMedialArchHeight(
                points: medialPoints, floorY: floorY, bounds: medialBounds
            )

            if medialArch > 0 {
                let ahi = topDown.footLength > 0 ? (medialArch / topDown.footLength) : 0

                return FootMeasurement(
                    side:            .left,
                    archHeight:      medialArch,
                    archHeightIndex: ahi,
                    chippauxIndex:   topDown.chippauxIndex,
                    footLength:      topDown.footLength,
                    footWidth:       topDown.footWidth
                )
            }
        }

        // Fallback to top-down only measurement
        return topDown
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
