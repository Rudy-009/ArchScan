import Foundation
import simd

enum MeasurementCalculator {

    // MARK: - Arch Height (uses 90th percentile for noise robustness)

    static func archHeight(from points: [SIMD3<Float>], floorY: Float) -> Float {
        guard !points.isEmpty else { return 0 }

        let xValues = points.map { $0.x }
        guard let xMin = xValues.min(), let xMax = xValues.max() else { return 0 }
        let xRange = xMax - xMin
        guard xRange > 0 else { return 0 }

        let archPoints = points.filter { point in
            let ratio = (point.x - xMin) / xRange
            return ratio >= 0.4 && ratio <= 0.6
        }

        guard !archPoints.isEmpty else { return 0 }

        // Use 90th percentile instead of raw max for noise robustness
        let archY = percentile(archPoints.map { $0.y }, p: 0.90)
        return (archY - floorY) * 1000.0
    }

    // MARK: - Arch Height Index (AHI)

    static func archHeightIndex(archHeightMM: Float, footLengthMM: Float) -> Float {
        guard footLengthMM > 0 else { return 0 }
        return archHeightMM / footLengthMM
    }

    // MARK: - Chippaux-Smirak Index (CSI)

    static func chippauxSmriakIndex(from points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0 }

        let zValues = points.map { $0.z }
        guard let zMin = zValues.min(), let zMax = zValues.max() else { return 0 }
        let zMid = (zMin + zMax) / 2.0
        let sliceHalfWidth: Float = 0.005

        let midSlicePoints = points.filter { abs($0.z - zMid) <= sliceHalfWidth }
        let xValues = points.map { $0.x }
        let midXValues = midSlicePoints.map { $0.x }

        guard
            let xMin = xValues.min(),
            let xMax = xValues.max(),
            let midXMin = midXValues.min(),
            let midXMax = midXValues.max()
        else { return 0 }

        let maxFootWidth = xMax - xMin
        let midFootWidth = midXMax - midXMin

        guard maxFootWidth > 0 else { return 0 }
        return (midFootWidth / maxFootWidth) * 100.0
    }

    // MARK: - Foot Dimensions

    static func footLength(from points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0 }
        let xValues = points.map { $0.x }
        guard let xMin = xValues.min(), let xMax = xValues.max() else { return 0 }
        return (xMax - xMin) * 1000.0
    }

    static func footWidth(from points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0 }
        let zValues = points.map { $0.z }
        guard let zMin = zValues.min(), let zMax = zValues.max() else { return 0 }
        return (zMax - zMin) * 1000.0
    }

    // MARK: - Full Measurement

    static func calculate(from points: [SIMD3<Float>], floorY: Float) -> FootMeasurement {
        let archH = archHeight(from: points, floorY: floorY)
        let footL = footLength(from: points)
        let footW = footWidth(from: points)
        let ahi = archHeightIndex(archHeightMM: archH, footLengthMM: footL)
        let csi = chippauxSmriakIndex(from: points)

        return FootMeasurement(
            side: .left,
            archHeight: archH,
            archHeightIndex: ahi,
            chippauxIndex: csi,
            footLength: footL,
            footWidth: footW,
            scanPoints: points,
            floorY: floorY
        )
    }

    // MARK: - Normalization

    static func normalize(_ value: Float, min: Float, max: Float) -> Float {
        guard max > min else { return 0 }
        return Swift.max(0, Swift.min(1, (value - min) / (max - min)))
    }

    // MARK: - Percentile Helper

    private static func percentile(_ values: [Float], p: Float) -> Float {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let index = Int(Float(sorted.count - 1) * p)
        return sorted[min(index, sorted.count - 1)]
    }
}
