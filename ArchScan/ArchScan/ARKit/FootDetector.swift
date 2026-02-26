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
