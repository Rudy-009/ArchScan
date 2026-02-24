import ARKit
import simd

/// Extracts and analyzes foot geometry from ARMeshAnchors
struct FootDetector {

    // MARK: - Constants

    /// Minimum height above floor to include (meters)
    static let minHeightAboveFloor: Float = 0.0
    /// Maximum height above floor to include — 150 mm (meters)
    static let maxHeightAboveFloor: Float = 0.150
    /// Half-width of mid-foot slice for CSI calculation — ±5 mm
    static let midFootSliceHalfThickness: Float = 0.005

    // MARK: - Point Extraction

    /// Extracts foot point cloud from ARMeshAnchors, filtering to 0–150 mm above floor.
    /// - Parameters:
    ///   - anchors: Array of ARMeshAnchor from the AR session
    ///   - floorY: Y-coordinate of the detected floor plane (world space, meters)
    /// - Returns: Array of world-space points belonging to the foot
    func extractFootPoints(from anchors: [ARMeshAnchor], floorY: Float) -> [SIMD3<Float>] {
        var footPoints: [SIMD3<Float>] = []

        for anchor in anchors {
            let geometry = anchor.geometry
            let transform = anchor.transform

            let vertexSource = geometry.vertices
            let vertexCount  = vertexSource.count
            let stride       = vertexSource.stride
            let offset       = vertexSource.offset
            let rawBase      = vertexSource.buffer.contents().advanced(by: offset)

            for i in 0..<vertexCount {
                let localPos = rawBase
                    .advanced(by: i * stride)
                    .assumingMemoryBound(to: SIMD3<Float>.self)
                    .pointee

                let worldPos      = transformPoint(localPos, by: transform)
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

    /// Computes bounding measurements for the foot point cloud.
    /// - Parameter points: World-space foot point cloud
    /// - Returns: FootBounds with length, width, and mid-foot width, or nil if empty
    func calculateFootBounds(from points: [SIMD3<Float>]) -> FootBounds? {
        guard !points.isEmpty else { return nil }

        // Foot length along X axis, width along Z axis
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

        // Mid-foot width: slice at the X midpoint ±5 mm (used for CSI)
        let midX        = (minX + maxX) * 0.5
        let midSlice    = points.filter { abs($0.x - midX) <= Self.midFootSliceHalfThickness }

        let midFootWidth: Float
        if midSlice.count < 2 {
            midFootWidth = footWidth   // fallback to full width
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

    /// Transforms a local-space vertex to world space using the anchor transform.
    private func transformPoint(_ local: SIMD3<Float>, by transform: simd_float4x4) -> SIMD3<Float> {
        let h = SIMD4<Float>(local.x, local.y, local.z, 1.0)
        let w = transform * h
        return SIMD3<Float>(w.x, w.y, w.z)
    }
}

// MARK: - FootBounds

/// Bounding measurements for the extracted foot geometry (all in meters).
struct FootBounds {
    let minX: Float
    let maxX: Float
    let minZ: Float
    let maxZ: Float

    /// Foot length along X axis (meters)
    let footLength: Float

    /// Maximum foot width along Z axis (meters)
    let footWidth: Float

    /// Width at mid-foot X slice (meters); used for CSI calculation
    let midFootWidth: Float
}
