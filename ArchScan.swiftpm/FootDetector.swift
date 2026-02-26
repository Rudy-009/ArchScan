import Foundation
import simd
#if canImport(ARKit)
import ARKit
#endif

struct FootDetector {

    // MARK: - Constants

    static let minHeightAboveFloor: Float = 0.0
    static let maxHeightAboveFloor: Float = 0.150
    static let midFootSliceHalfThickness: Float = 0.005
    static let gridCellSize: Float = 0.005  // 5mm grid cells for clustering

    // Foot dimension constraints (meters)
    static let minFootLength: Float = 0.100  // 100mm
    static let maxFootLength: Float = 0.400  // 400mm
    static let minFootWidth: Float  = 0.040  // 40mm
    static let maxFootWidth: Float  = 0.200  // 200mm

    // MARK: - Extract from ARMeshAnchors

    #if !targetEnvironment(simulator)
    /// Extract all vertices from ARMeshAnchors, transformed to world coordinates.
    func extractRawPoints(from anchors: [ARMeshAnchor]) -> [SIMD3<Float>] {
        var allPoints: [SIMD3<Float>] = []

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
                allPoints.append(worldPos)
            }
        }

        return allPoints
    }
    #endif

    // MARK: - Height Filtering

    /// Filter raw point cloud to only points in the foot height range above the floor.
    func filterByHeight(_ points: [SIMD3<Float>], floorY: Float) -> [SIMD3<Float>] {
        points.filter { pt in
            let h = pt.y - floorY
            return h >= Self.minHeightAboveFloor && h <= Self.maxHeightAboveFloor
        }
    }

    // MARK: - Grid-Based Spatial Clustering

    /// Grid key for XZ projection
    private struct GridCell: Hashable {
        let col: Int
        let row: Int
    }

    /// Find the largest connected foot-shaped blob using grid-based BFS clustering.
    /// Projects points onto XZ plane, discretizes into grid cells, then finds
    /// connected components using 8-connectivity flood fill.
    func clusterLargestFoot(from points: [SIMD3<Float>]) -> [SIMD3<Float>] {
        guard points.count >= 50 else { return points }

        let cellSize = Self.gridCellSize

        // Build grid: map each point to a grid cell
        var cellToPoints: [GridCell: [Int]] = [:]
        for (idx, pt) in points.enumerated() {
            let col = Int(floor(pt.x / cellSize))
            let row = Int(floor(pt.z / cellSize))
            let cell = GridCell(col: col, row: row)
            cellToPoints[cell, default: []].append(idx)
        }

        let occupiedCells = Set(cellToPoints.keys)

        // BFS to find connected components (8-connectivity)
        var visited = Set<GridCell>()
        var components: [([GridCell], Int)] = []  // (cells, total point count)

        let neighbors: [(Int, Int)] = [
            (-1, -1), (-1, 0), (-1, 1),
            ( 0, -1),          ( 0, 1),
            ( 1, -1), ( 1, 0), ( 1, 1)
        ]

        for cell in occupiedCells {
            guard !visited.contains(cell) else { continue }

            var queue = [cell]
            var component: [GridCell] = []
            var pointCount = 0
            visited.insert(cell)
            var head = 0

            while head < queue.count {
                let current = queue[head]
                head += 1
                component.append(current)
                pointCount += cellToPoints[current]?.count ?? 0

                for (dc, dr) in neighbors {
                    let neighbor = GridCell(col: current.col + dc, row: current.row + dr)
                    if occupiedCells.contains(neighbor) && !visited.contains(neighbor) {
                        visited.insert(neighbor)
                        queue.append(neighbor)
                    }
                }
            }

            components.append((component, pointCount))
        }

        // Find clusters that match foot dimensions, pick the largest by point count
        var bestCells: [GridCell]?
        var bestCount = 0

        for (cells, count) in components {
            // Quick bounding box check on grid cells
            guard let minCol = cells.map({ $0.col }).min(),
                  let maxCol = cells.map({ $0.col }).max(),
                  let minRow = cells.map({ $0.row }).min(),
                  let maxRow = cells.map({ $0.row }).max() else { continue }

            let length = Float(maxCol - minCol) * Self.gridCellSize
            let width = Float(maxRow - minRow) * Self.gridCellSize

            let lengthOK = length >= Self.minFootLength && length <= Self.maxFootLength
            let widthOK = width >= Self.minFootWidth && width <= Self.maxFootWidth

            if lengthOK && widthOK && count > bestCount {
                bestCount = count
                bestCells = cells
            }
        }

        // If no cluster matched foot dimensions, use the largest component
        if bestCells == nil {
            bestCells = components.max(by: { $0.1 < $1.1 })?.0
        }

        guard let chosen = bestCells else { return points }

        var resultIndices: [Int] = []
        for cell in chosen {
            if let indices = cellToPoints[cell] {
                resultIndices.append(contentsOf: indices)
            }
        }

        return resultIndices.map { points[$0] }
    }

    // MARK: - Combined Pipeline: Filter + Cluster

    /// Full extraction pipeline: height filter then spatial clustering.
    func extractFootPoints(from rawPoints: [SIMD3<Float>], floorY: Float) -> [SIMD3<Float>] {
        let heightFiltered = filterByHeight(rawPoints, floorY: floorY)
        return clusterLargestFoot(from: heightFiltered)
    }

    // MARK: - Downsampling

    /// Downsample points to approximately targetCount using voxel grid averaging.
    func downsamplePoints(_ points: [SIMD3<Float>], targetCount: Int) -> [SIMD3<Float>] {
        guard points.count > targetCount, targetCount > 0 else { return points }

        // Calculate appropriate voxel size
        let bounds = calculateFootBounds(from: points)
        guard let b = bounds else { return points }

        let volume = b.footLength * b.footWidth * 0.15
        let idealVoxelVolume = volume / Float(targetCount)
        let voxelSize = max(pow(idealVoxelVolume, 1.0 / 3.0), 0.001)

        struct VoxelKey: Hashable {
            let vx: Int
            let vy: Int
            let vz: Int
        }

        var voxels: [VoxelKey: (sum: SIMD3<Float>, count: Int)] = [:]

        for p in points {
            let key = VoxelKey(
                vx: Int(floor(p.x / voxelSize)),
                vy: Int(floor(p.y / voxelSize)),
                vz: Int(floor(p.z / voxelSize))
            )
            if let existing = voxels[key] {
                voxels[key] = (sum: existing.sum + p, count: existing.count + 1)
            } else {
                voxels[key] = (sum: p, count: 1)
            }
        }

        return voxels.values.map { $0.sum / Float($0.count) }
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
