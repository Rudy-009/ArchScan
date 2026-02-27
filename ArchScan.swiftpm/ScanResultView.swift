import SwiftUI
import SceneKit
import simd

// MARK: - Scan Result View

struct ScanResultView: View {
    let measurement: FootMeasurement
    let footSide: FootSide
    var onRescan: () -> Void
    var onContinue: () -> Void

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 36))
                        .foregroundColor(AppColor.normal)

                    Text("\(footSide == .left ? "Left" : "Right") Foot Scan Complete")
                        .font(.system(.title3, design: .rounded).bold())
                        .foregroundColor(AppColor.text)
                }
                .padding(.top, 24)

                // 3D Point Cloud Viewer
                PointCloudSceneView(
                    topDownPoints: measurement.topDownPoints,
                    medialPoints: measurement.medialPoints,
                    floorY: measurement.floorY
                )
                .frame(maxWidth: .infinity)
                .frame(height: 360)
                .cornerRadius(16)
                .padding(.horizontal, 16)
                .padding(.top, 16)

                // Scan quality info
                HStack(spacing: 24) {
                    QualityPill(
                        label: "Top-Down",
                        value: "\(measurement.topDownPoints.count) pts"
                    )
                    QualityPill(
                        label: "Medial",
                        value: "\(measurement.medialPoints.count) pts"
                    )
                }
                .padding(.top, 16)

                // Color legend
                HStack(spacing: 16) {
                    LegendItem(color: .red, label: "Floor contact")
                    LegendItem(color: .blue, label: "Arch (elevated)")
                }
                .font(.system(size: 12, design: .rounded))
                .foregroundColor(AppColor.text.opacity(0.6))
                .padding(.top, 8)

                Spacer()

                // Action buttons
                HStack(spacing: 16) {
                    Button(action: onRescan) {
                        Text("Rescan")
                            .font(.system(.body, design: .rounded).bold())
                            .foregroundColor(AppColor.primary)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 12)
                            .background(AppColor.primary.opacity(0.12))
                            .cornerRadius(12)
                    }

                    Button(action: onContinue) {
                        Text(footSide == .left ? "Continue to Right Foot" : "See Results")
                            .font(.system(.body, design: .rounded).bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 12)
                            .background(AppColor.primary)
                            .cornerRadius(12)
                    }
                }
                .padding(.bottom, 40)
            }
        }
    }
}

// MARK: - Point Cloud Scene View (SceneKit)

struct PointCloudSceneView: UIViewRepresentable {
    let topDownPoints: [SIMD3<Float>]
    let medialPoints: [SIMD3<Float>]
    let floorY: Float

    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.scene = makeScene()
        scnView.allowsCameraControl = true
        scnView.backgroundColor = UIColor(AppColor.background)
        return scnView
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    private func makeScene() -> SCNScene {
        let scene = SCNScene()

        let allPoints = topDownPoints + medialPoints
        guard !allPoints.isEmpty else {
            addPlaceholder(to: scene)
            return scene
        }

        let node = makePointCloudNode(points: allPoints, floorY: floorY)
        scene.rootNode.addChildNode(node)

        // Camera
        let center = centroid(of: allPoints)
        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.usesOrthographicProjection = false
        cameraNode.position = SCNVector3(center.x, center.y + 0.3, center.z + 0.2)
        cameraNode.look(at: SCNVector3(center.x, center.y, center.z))
        scene.rootNode.addChildNode(cameraNode)

        // Ambient light
        let lightNode = SCNNode()
        lightNode.light = SCNLight()
        lightNode.light?.type = .ambient
        lightNode.light?.intensity = 800
        scene.rootNode.addChildNode(lightNode)

        return scene
    }

    private func makePointCloudNode(points: [SIMD3<Float>], floorY: Float) -> SCNNode {
        let yValues = points.map { $0.y }
        let minY = floorY
        let maxY = yValues.max() ?? floorY
        let yRange = max(maxY - minY, 0.001)

        var vertices = [SCNVector3]()
        var colorFloats = [Float]()
        vertices.reserveCapacity(points.count)
        colorFloats.reserveCapacity(points.count * 4)

        for p in points {
            vertices.append(SCNVector3(p.x, p.y, p.z))

            let t = max(0, min(1, (p.y - minY) / yRange))
            colorFloats.append(1.0 - t)  // R: high at floor
            colorFloats.append(0.15)     // G
            colorFloats.append(t)        // B: high at arch
            colorFloats.append(1.0)      // A
        }

        let vertexSource = SCNGeometrySource(vertices: vertices)

        let colorData = Data(bytes: colorFloats, count: colorFloats.count * MemoryLayout<Float>.size)
        let colorSource = SCNGeometrySource(
            data: colorData,
            semantic: .color,
            vectorCount: vertices.count,
            usesFloatComponents: true,
            componentsPerVector: 4,
            bytesPerComponent: MemoryLayout<Float>.size,
            dataOffset: 0,
            dataStride: MemoryLayout<Float>.size * 4
        )

        let indices: [Int32] = (0..<Int32(vertices.count)).map { $0 }
        let indexData = Data(bytes: indices, count: indices.count * MemoryLayout<Int32>.size)
        let element = SCNGeometryElement(
            data: indexData,
            primitiveType: .point,
            primitiveCount: vertices.count,
            bytesPerIndex: MemoryLayout<Int32>.size
        )
        element.pointSize = 3
        element.minimumPointScreenSpaceRadius = 2
        element.maximumPointScreenSpaceRadius = 5

        let geometry = SCNGeometry(sources: [vertexSource, colorSource], elements: [element])
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.isDoubleSided = true
        geometry.materials = [material]

        return SCNNode(geometry: geometry)
    }

    private func addPlaceholder(to scene: SCNScene) {
        let textGeo = SCNText(string: "No scan data", extrusionDepth: 0.5)
        textGeo.font = UIFont.systemFont(ofSize: 4)
        textGeo.firstMaterial?.diffuse.contents = UIColor.gray
        let textNode = SCNNode(geometry: textGeo)
        textNode.scale = SCNVector3(0.01, 0.01, 0.01)
        scene.rootNode.addChildNode(textNode)

        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.position = SCNVector3(0, 0, 0.5)
        scene.rootNode.addChildNode(cameraNode)
    }

    private func centroid(of points: [SIMD3<Float>]) -> SIMD3<Float> {
        guard !points.isEmpty else { return .zero }
        var sum = SIMD3<Float>.zero
        for p in points { sum += p }
        return sum / Float(points.count)
    }
}

// MARK: - Supporting Views

private struct QualityPill: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(AppColor.text.opacity(0.5))
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundColor(AppColor.primary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.white)
        .cornerRadius(10)
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
}

private struct LegendItem: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
        }
    }
}
