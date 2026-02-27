import ARKit

struct FootDetector {

    // MARK: - Constants

    static let minHeightAboveFloor: Float = 0.0
    static let maxHeightAboveFloor: Float = 0.150
    static let midFootSliceHalfThickness: Float = 0.005

    // MARK: - Point Extraction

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
                let heightAboveFloor = worldPos.y - floorY

                if heightAboveFloor >= Self.minHeightAboveFloor &&
                    heightAboveFloor <= Self.maxHeightAboveFloor {
                    footPoints.append(worldPos)
                }
            }
        }

        return footPoints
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

        let midX        = (minX + maxX) * 0.5
        let midSlice    = points.filter { abs($0.x - midX) <= Self.midFootSliceHalfThickness }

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

    // MARK: - Clustering (BFS 8-connected on 5mm grid)

    /// Cluster foot points using grid-based BFS to isolate the largest foot-shaped cluster
    func clusterFootPoints(_ points: [SIMD3<Float>]) -> [SIMD3<Float>] {
        guard points.count >= 10 else { return points }

        let gridSize: Float = 0.005 // 5mm grid

        // Map points to grid cells
        var grid: [GridCell: [Int]] = [:]
        for (i, p) in points.enumerated() {
            let cell = GridCell(
                gx: Int(floor(p.x / gridSize)),
                gz: Int(floor(p.z / gridSize))
            )
            grid[cell, default: []].append(i)
        }

        // BFS to find connected components
        var visited = Set<GridCell>()
        var clusters: [[Int]] = []

        for startCell in grid.keys {
            guard !visited.contains(startCell) else { continue }

            var queue = [startCell]
            var clusterIndices: [Int] = []
            visited.insert(startCell)

            while !queue.isEmpty {
                let current = queue.removeFirst()
                if let indices = grid[current] {
                    clusterIndices.append(contentsOf: indices)
                }

                // 8-connected neighbors
                for dx in -1...1 {
                    for dz in -1...1 {
                        if dx == 0 && dz == 0 { continue }
                        let neighbor = GridCell(gx: current.gx + dx, gz: current.gz + dz)
                        if !visited.contains(neighbor) && grid[neighbor] != nil {
                            visited.insert(neighbor)
                            queue.append(neighbor)
                        }
                    }
                }
            }

            clusters.append(clusterIndices)
        }

        // Return largest cluster
        guard let largest = clusters.max(by: { $0.count < $1.count }) else {
            return points
        }

        return largest.map { points[$0] }
    }

    // MARK: - Downsampling

    /// Downsample points for visualization (random subset)
    func downsamplePoints(_ points: [SIMD3<Float>], targetCount: Int) -> [SIMD3<Float>] {
        guard points.count > targetCount else { return points }

        let step = points.count / targetCount
        var result: [SIMD3<Float>] = []
        result.reserveCapacity(targetCount)

        for i in stride(from: 0, to: points.count, by: step) {
            result.append(points[i])
            if result.count >= targetCount { break }
        }

        return result
    }

    // MARK: - Private Helpers

    private func transformPoint(_ local: SIMD3<Float>, by transform: simd_float4x4) -> SIMD3<Float> {
        let h = SIMD4<Float>(local.x, local.y, local.z, 1.0)
        let w = transform * h
        return SIMD3<Float>(w.x, w.y, w.z)
    }
}

// MARK: - GridCell

private struct GridCell: Hashable {
    let gx: Int
    let gz: Int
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
