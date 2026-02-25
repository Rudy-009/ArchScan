import Foundation
import simd

/// LiDAR 포인트 클라우드 데이터에서 발 측정값을 계산하는 유틸리티
enum MeasurementCalculator {

    // MARK: - Arch Height

    /// 아치 높이 계산 (mm 단위)
    /// - Parameters:
    ///   - points: 발 영역 포인트 클라우드 (월드 좌표, 단위: m)
    ///   - floorY: 바닥면 Y값 (m)
    /// - Returns: 아치 높이 (mm)
    static func archHeight(from points: [SIMD3<Float>], floorY: Float) -> Float {
        guard !points.isEmpty else { return 0 }

        let xValues = points.map { $0.x }
        guard let xMin = xValues.min(), let xMax = xValues.max() else { return 0 }
        let xRange = xMax - xMin

        // 발 길이 방향(X축) 40%~60% 구간 포인트 추출 (아치 위치)
        let archPoints = points.filter { point in
            let ratio = (point.x - xMin) / xRange
            return ratio >= 0.4 && ratio <= 0.6
        }

        guard let archY = archPoints.map({ $0.y }).max() else { return 0 }

        // m → mm 변환
        return (archY - floorY) * 1000.0
    }

    // MARK: - Arch Height Index (AHI)

    /// AHI 계산: archHeight(m) / footLength(m)
    /// - Parameters:
    ///   - archHeightMM: 아치 높이 (mm)
    ///   - footLengthMM: 발 길이 (mm)
    /// - Returns: AHI (정상 기준: 0.31 이상)
    static func archHeightIndex(archHeightMM: Float, footLengthMM: Float) -> Float {
        guard footLengthMM > 0 else { return 0 }
        return archHeightMM / footLengthMM
    }

    // MARK: - Chippaux-Smirak Index (CSI)

    /// CSI 계산: (midFootWidth / maxFootWidth) × 100
    /// - Parameters:
    ///   - points: 발 영역 포인트 클라우드 (월드 좌표, 단위: m)
    /// - Returns: CSI % (정상 기준: 45% 이하)
    static func chippauxSmriakIndex(from points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0 }

        let zValues = points.map { $0.z }
        guard let zMin = zValues.min(), let zMax = zValues.max() else { return 0 }
        let zMid = (zMin + zMax) / 2.0
        let sliceHalfWidth: Float = 0.005 // ±5mm = 0.005m

        // 발 Z축 중간 지점 ±5mm 슬라이스 포인트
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

    /// 발 길이 계산 (mm)
    static func footLength(from points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0 }
        let xValues = points.map { $0.x }
        guard let xMin = xValues.min(), let xMax = xValues.max() else { return 0 }
        return (xMax - xMin) * 1000.0
    }

    /// 발 너비 계산 (mm)
    static func footWidth(from points: [SIMD3<Float>]) -> Float {
        guard !points.isEmpty else { return 0 }
        let zValues = points.map { $0.z }
        guard let zMin = zValues.min(), let zMax = zValues.max() else { return 0 }
        return (zMax - zMin) * 1000.0
    }

    // MARK: - Full Measurement

    /// 포인트 클라우드에서 전체 FootMeasurement 계산
    static func calculate(from points: [SIMD3<Float>], floorY: Float) -> FootMeasurement {
        let archH = archHeight(from: points, floorY: floorY)
        let footL = footLength(from: points)
        let footW = footWidth(from: points)
        let ahi = archHeightIndex(archHeightMM: archH, footLengthMM: footL)
        let csi = chippauxSmriakIndex(from: points)

        return FootMeasurement(
            side: .left,  // 기본값; 호출처에서 side를 재지정
            archHeight: archH,
            archHeightIndex: ahi,
            chippauxIndex: csi,
            footLength: footL,
            footWidth: footW
        )
    }

    // MARK: - Normalization

    /// 값을 0~1 범위로 정규화
    static func normalize(_ value: Float, min: Float, max: Float) -> Float {
        guard max > min else { return 0 }
        return Swift.max(0, Swift.min(1, (value - min) / (max - min)))
    }
}
