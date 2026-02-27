import ARKit
import simd

struct FootDetector {

    // MARK: - Constants

    static let minHeightAboveFloor: Float = 0.0
    static let maxHeightAboveFloor: Float = 0.150  // 150mm
    static let midFootSliceHalfThickness: Float = 0.005

    // Foot size ranges (meters)
    static let minFootLength: Float = 0.150
    static let maxFootLength: Float = 0.350
    static let minFootWidth: Float = 0.060
    static let maxFootWidth: Float = 0.130

    // MARK: - Point Extraction (raw — for real-time confidence)

    func extractFootPoints(from anchors: [ARMeshAnchor], floorY: Float) -> [SIMD3<Float>] {
        var footPoints: [SIMD3<Float>] = []

        for anchor in anchors {
            let geometry = anchor.geometry
            let transform = anchor.transform

            let vertexSource = geometry.vertices
            let vertexCount = vertexSource.count
            let stride = vertexSource.stride
            let offset = vertexSource.offset
            let rawBase = vertexSource.buffer.contents().advanced(by: offset)

            for i in 0..<vertexCount {
                let localPos = rawBase
                    .advanced(by: i * stride)
                    .assumingMemoryBound(to: SIMD3<Float>.self)
                    .pointee

                let worldPos = transformPoint(localPos, by: transform)
                let h = worldPos.y - floorY

                if h >= Self.minHeightAboveFloor && h <= Self.maxHeightAboveFloor {
                    footPoints.append(worldPos)
                }
            }
        }

        return footPoints
    }

    // MARK: - Cleaned Point Extraction (SOR + DBSCAN — for final analysis)

    func extractCleanedFootPoints(from anchors: [ARMeshAnchor], floorY: Float) -> [SIMD3<Float>] {
        var points = extractFootPoints(from: anchors, floorY: floorY)
        guard points.count >= 20 else { return points }

        points = removeOutliers(points, k: 10, threshold: 2.0)
        points = isolateLargestCluster(points, eps: 0.02, minPts: 5)

        return points
    }

    // MARK: - Bounds Calculation

    func calculateFootBounds(from points: [SIMD3<Float>]) -> FootBounds? {
        guard !points.isEmpty else { return nil }

        var minX = Float.greatestFiniteMagnitude
        var maxX = -Float.greatestFiniteMagnitude
        var minZ = Float.greatestFiniteMagnitude
        var maxZ = -Float.greatestFiniteMagnitude

        for p in points {
            if p.x < minX { minX = p.x }
            if p.x > maxX { maxX = p.x }
            if p.z < minZ { minZ = p.z }
            if p.z > maxZ { maxZ = p.z }
        }

        let footLength = maxX - minX
        let footWidth  = maxZ - minZ

        let midX     = (minX + maxX) * 0.5
        let midSlice = points.filter { abs($0.x - midX) <= Self.midFootSliceHalfThickness }

        let midFootWidth: Float
        if midSlice.count < 2 {
            midFootWidth = footWidth
        } else {
            let sliceMinZ = midSlice.map { $0.z }.min()!
            let sliceMaxZ = midSlice.map { $0.z }.max()!
            midFootWidth  = sliceMaxZ - sliceMinZ
        }

        return FootBounds(
            minX: minX, maxX: maxX,
            minZ: minZ, maxZ: maxZ,
            footLength: footLength,
            footWidth: footWidth,
            midFootWidth: midFootWidth
        )
    }

    // MARK: - PCA Foot Orientation

    func computeFootOrientation(from points: [SIMD3<Float>]) -> Float? {
        guard points.count >= 20 else { return nil }

        var cx: Float = 0, cz: Float = 0
        for p in points { cx += p.x; cz += p.z }
        let n = Float(points.count)
        cx /= n; cz /= n

        var cxx: Float = 0, cxz: Float = 0, czz: Float = 0
        for p in points {
            let dx = p.x - cx, dz = p.z - cz
            cxx += dx * dx
            cxz += dx * dz
            czz += dz * dz
        }
        cxx /= n; cxz /= n; czz /= n

        return 0.5 * atan2(2 * cxz, cxx - czz)
    }

    func alignPoints(_ points: [SIMD3<Float>], rotationAngle: Float) -> [SIMD3<Float>] {
        guard !points.isEmpty else { return points }

        var cx: Float = 0, cz: Float = 0
        for p in points { cx += p.x; cz += p.z }
        let n = Float(points.count)
        cx /= n; cz /= n

        let cosA = cos(-rotationAngle)
        let sinA = sin(-rotationAngle)

        return points.map { p in
            let dx = p.x - cx, dz = p.z - cz
            return SIMD3<Float>(cx + dx * cosA - dz * sinA, p.y, cz + dx * sinA + dz * cosA)
        }
    }

    // MARK: - Foot Size Validation

    func validateFootSize(from points: [SIMD3<Float>]) -> FootValidationResult {
        guard points.count >= 50 else { return .insufficientData }
        guard let bounds = calculateFootBounds(from: points) else { return .insufficientData }

        if bounds.footLength < Self.minFootLength || bounds.footWidth < Self.minFootWidth {
            return .tooSmall
        }
        if bounds.footLength > Self.maxFootLength || bounds.footWidth > Self.maxFootWidth {
            return .tooLarge
        }
        return .valid
    }

    // MARK: - Statistical Outlier Removal (SOR)

    func removeOutliers(_ points: [SIMD3<Float>], k: Int, threshold: Float) -> [SIMD3<Float>] {
        let n = points.count
        guard n > k else { return points }

        var meanDistances = [Float](repeating: 0, count: n)

        for i in 0..<n {
            var kBest = [Float](repeating: Float.greatestFiniteMagnitude, count: k)

            for j in 0..<n where j != i {
                let dSq = simd_distance_squared(points[i], points[j])
                var maxIdx = 0
                for m in 1..<k where kBest[m] > kBest[maxIdx] { maxIdx = m }
                if dSq < kBest[maxIdx] { kBest[maxIdx] = dSq }
            }

            meanDistances[i] = kBest.reduce(0) { $0 + sqrt($1) } / Float(k)
        }

        let globalMean = meanDistances.reduce(0, +) / Float(n)
        let variance = meanDistances.reduce(0) { $0 + ($1 - globalMean) * ($1 - globalMean) } / Float(n)
        let cutoff = globalMean + threshold * sqrt(variance)

        return (0..<n).compactMap { meanDistances[$0] <= cutoff ? points[$0] : nil }
    }

    // MARK: - DBSCAN Clustering

    func isolateLargestCluster(_ points: [SIMD3<Float>], eps: Float, minPts: Int) -> [SIMD3<Float>] {
        let n = points.count
        guard n >= minPts else { return points }

        var labels = [Int](repeating: -1, count: n)
        var clusterID = 0
        let epsSq = eps * eps

        for i in 0..<n {
            guard labels[i] == -1 else { continue }

            let neighbors = rangeQuery(points, i, epsSq)
            guard neighbors.count >= minPts else {
                labels[i] = 0  // noise
                continue
            }

            clusterID += 1
            labels[i] = clusterID
            var queue = neighbors
            var qi = 0

            while qi < queue.count {
                let j = queue[qi]; qi += 1
                if labels[j] == 0 { labels[j] = clusterID }
                guard labels[j] == -1 else { continue }
                labels[j] = clusterID

                let jn = rangeQuery(points, j, epsSq)
                if jn.count >= minPts { queue.append(contentsOf: jn) }
            }
        }

        guard clusterID > 0 else { return points }

        var counts = [Int: Int]()
        for l in labels where l > 0 { counts[l, default: 0] += 1 }
        guard let best = counts.max(by: { $0.value < $1.value })?.key else { return points }

        return (0..<n).compactMap { labels[$0] == best ? points[$0] : nil }
    }

    private func rangeQuery(_ points: [SIMD3<Float>], _ idx: Int, _ epsSq: Float) -> [Int] {
        let p = points[idx]
        return (0..<points.count).filter { simd_distance_squared(p, points[$0]) <= epsSq }
    }

    // MARK: - Private Helpers

    private func transformPoint(_ local: SIMD3<Float>, by transform: simd_float4x4) -> SIMD3<Float> {
        let h = SIMD4<Float>(local.x, local.y, local.z, 1.0)
        let w = transform * h
        return SIMD3<Float>(w.x, w.y, w.z)
    }
}

// MARK: - FootBounds

struct FootBounds {
    let minX: Float
    let maxX: Float
    let minZ: Float
    let maxZ: Float
    let footLength: Float
    let footWidth: Float
    let midFootWidth: Float
}
