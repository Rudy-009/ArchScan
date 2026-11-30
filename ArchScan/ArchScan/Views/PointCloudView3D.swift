import SwiftUI
import SceneKit

/// 스캔된 포인트 클라우드를 SceneKit으로 3D 시각화하는 뷰
struct PointCloudView3D: UIViewRepresentable {

    let points: [SIMD3<Float>]
    let floorY: Float
    let accentColor: Color

    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.scene = buildScene()
        scnView.backgroundColor = UIColor(Color(hex: "#1C2B3A"))
        scnView.allowsCameraControl = true  // 드래그로 회전/줌
        scnView.autoenablesDefaultLighting = true
        scnView.antialiasingMode = .multisampling4X
        return scnView
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    // MARK: - Scene Construction

    private func buildScene() -> SCNScene {
        let scene = SCNScene()

        guard !points.isEmpty else { return scene }

        // 포인트 중심 계산 (카메라 타겟)
        let center = computeCenter()

        // 포인트 클라우드 노드
        let cloudNode = createPointCloudNode(center: center)
        scene.rootNode.addChildNode(cloudNode)

        // 바닥 그리드
        let gridNode = createFloorGrid(center: center)
        scene.rootNode.addChildNode(gridNode)

        // 카메라
        let cameraNode = createCamera(center: center)
        scene.rootNode.addChildNode(cameraNode)

        // 조명
        let lightNode = createLight(center: center)
        scene.rootNode.addChildNode(lightNode)

        // 앰비언트 라이트
        let ambientNode = SCNNode()
        ambientNode.light = SCNLight()
        ambientNode.light?.type = .ambient
        ambientNode.light?.intensity = 400
        ambientNode.light?.color = UIColor.white
        scene.rootNode.addChildNode(ambientNode)

        return scene
    }

    // MARK: - Point Cloud

    private func createPointCloudNode(center: SIMD3<Float>) -> SCNNode {
        let parentNode = SCNNode()

        // 높이 범위 계산 (색상 매핑용)
        let heights = points.map { $0.y - floorY }
        let minH = heights.min() ?? 0
        let maxH = heights.max() ?? 1
        let range = max(maxH - minH, 0.001)

        // 포인트 수가 많으면 다운샘플
        let maxPoints = 3000
        let stride = max(1, points.count / maxPoints)

        for i in Swift.stride(from: 0, to: points.count, by: stride) {
            let p = points[i]
            let height = p.y - floorY
            let ratio = (height - minH) / range

            // 높이에 따른 색상: 파란색(낮음) → 녹색(중간) → 빨간색(높음)
            let color = heightColor(ratio: ratio)

            let sphere = SCNSphere(radius: 0.001) // 1mm 구체
            sphere.firstMaterial?.diffuse.contents = color
            sphere.firstMaterial?.lightingModel = .constant

            let node = SCNNode(geometry: sphere)
            node.position = SCNVector3(
                p.x - center.x,
                p.y - center.y,
                p.z - center.z
            )
            parentNode.addChildNode(node)
        }

        return parentNode
    }

    // MARK: - Floor Grid

    private func createFloorGrid(center: SIMD3<Float>) -> SCNNode {
        let gridNode = SCNNode()
        let gridSize: Float = 0.2  // 20cm 범위
        let step: Float = 0.02     // 2cm 간격

        let material = SCNMaterial()
        material.diffuse.contents = UIColor.white.withAlphaComponent(0.15)
        material.lightingModel = .constant

        // X 방향 라인
        var x: Float = -gridSize / 2
        while x <= gridSize / 2 {
            let line = createLine(
                from: SCNVector3(x, floorY - center.y, -gridSize / 2),
                to: SCNVector3(x, floorY - center.y, gridSize / 2),
                material: material
            )
            gridNode.addChildNode(line)
            x += step
        }

        // Z 방향 라인
        var z: Float = -gridSize / 2
        while z <= gridSize / 2 {
            let line = createLine(
                from: SCNVector3(-gridSize / 2, floorY - center.y, z),
                to: SCNVector3(gridSize / 2, floorY - center.y, z),
                material: material
            )
            gridNode.addChildNode(line)
            z += step
        }

        return gridNode
    }

    private func createLine(from: SCNVector3, to: SCNVector3, material: SCNMaterial) -> SCNNode {
        let dx = to.x - from.x
        let dy = to.y - from.y
        let dz = to.z - from.z
        let distance = sqrt(dx*dx + dy*dy + dz*dz)

        let cylinder = SCNCylinder(radius: 0.0003, height: CGFloat(distance))
        cylinder.firstMaterial = material

        let node = SCNNode(geometry: cylinder)
        node.position = SCNVector3(
            (from.x + to.x) / 2,
            (from.y + to.y) / 2,
            (from.z + to.z) / 2
        )

        node.look(at: to, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 1, 0))
        return node
    }

    // MARK: - Camera

    private func createCamera(center: SIMD3<Float>) -> SCNNode {
        let camera = SCNCamera()
        camera.fieldOfView = 45
        camera.zNear = 0.01
        camera.zFar = 10

        let node = SCNNode()
        node.camera = camera
        // 45° 위에서 바라보는 시점
        node.position = SCNVector3(0, 0.15, 0.25)
        node.look(at: SCNVector3(0, 0, 0))
        return node
    }

    // MARK: - Light

    private func createLight(center: SIMD3<Float>) -> SCNNode {
        let light = SCNLight()
        light.type = .directional
        light.intensity = 800
        light.color = UIColor.white

        let node = SCNNode()
        node.light = light
        node.position = SCNVector3(0, 0.3, 0.2)
        node.look(at: SCNVector3(0, 0, 0))
        return node
    }

    // MARK: - Helpers

    private func computeCenter() -> SIMD3<Float> {
        guard !points.isEmpty else { return .zero }
        var sum = SIMD3<Float>.zero
        for p in points { sum += p }
        return sum / Float(points.count)
    }

    private func heightColor(ratio: Float) -> UIColor {
        // 파란(0) → 청록(0.25) → 녹색(0.5) → 노랑(0.75) → 빨강(1.0)
        let r = ratio
        if r < 0.25 {
            let t = r / 0.25
            return UIColor(
                red: 0,
                green: CGFloat(t * 0.8),
                blue: CGFloat(1.0 - t * 0.3),
                alpha: 1
            )
        } else if r < 0.5 {
            let t = (r - 0.25) / 0.25
            return UIColor(
                red: 0,
                green: CGFloat(0.8 + t * 0.2),
                blue: CGFloat(0.7 - t * 0.7),
                alpha: 1
            )
        } else if r < 0.75 {
            let t = (r - 0.5) / 0.25
            return UIColor(
                red: CGFloat(t),
                green: CGFloat(1.0 - t * 0.2),
                blue: 0,
                alpha: 1
            )
        } else {
            let t = (r - 0.75) / 0.25
            return UIColor(
                red: CGFloat(1.0),
                green: CGFloat(0.8 - t * 0.8),
                blue: 0,
                alpha: 1
            )
        }
    }
}

// MARK: - Wrapper View with Controls

/// 결과 화면에 삽입되는 3D 스캔 결과 카드
struct ScanResult3DCard: View {

    let leftMeasurement: FootMeasurement
    let rightMeasurement: FootMeasurement

    @State private var selectedSide: FootSide = .left

    private var currentMeasurement: FootMeasurement {
        selectedSide == .left ? leftMeasurement : rightMeasurement
    }

    var body: some View {
        VStack(spacing: 12) {
            // 헤더
            HStack {
                Image(systemName: "cube.transparent")
                    .font(.system(size: 16))
                    .foregroundColor(Color(hex: "#4A90D9"))
                Text("3D 스캔 결과")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(hex: "#1C2B3A"))
                Spacer()

                // 좌/우 발 전환
                Picker("", selection: $selectedSide) {
                    Text("왼발").tag(FootSide.left)
                    Text("오른발").tag(FootSide.right)
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
            }

            // 3D 뷰
            if let points = currentMeasurement.scanPoints,
               let floor = currentMeasurement.floorY,
               !points.isEmpty {
                PointCloudView3D(
                    points: points,
                    floorY: floor,
                    accentColor: Color(hex: "#4A90D9")
                )
                .frame(height: 260)
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color(hex: "#4A90D9").opacity(0.2), lineWidth: 1)
                )

                // 안내 텍스트
                HStack(spacing: 4) {
                    Image(systemName: "hand.draw")
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#1C2B3A").opacity(0.4))
                    Text("드래그하여 회전 · 핀치로 확대/축소")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(Color(hex: "#1C2B3A").opacity(0.4))
                }
            } else {
                // 포인트 데이터 없음 (시뮬레이터 등)
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(hex: "#1C2B3A").opacity(0.05))
                        .frame(height: 200)

                    VStack(spacing: 8) {
                        Image(systemName: "cube.transparent.fill")
                            .font(.system(size: 36))
                            .foregroundColor(Color(hex: "#4A90D9").opacity(0.4))
                        Text("3D 데이터 없음")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Color(hex: "#1C2B3A").opacity(0.4))
                        Text("실제 LiDAR 기기에서 스캔하면\n포인트 클라우드가 표시됩니다")
                            .font(.system(size: 12))
                            .foregroundColor(Color(hex: "#1C2B3A").opacity(0.3))
                            .multilineTextAlignment(.center)
                    }
                }
            }

            // 포인트 수 · 범위 정보
            if let points = currentMeasurement.scanPoints, !points.isEmpty {
                HStack(spacing: 16) {
                    InfoChip(label: "포인트", value: "\(points.count)")
                    InfoChip(label: "발 길이", value: String(format: "%.0fmm", currentMeasurement.footLength))
                    InfoChip(label: "발 너비", value: String(format: "%.0fmm", currentMeasurement.footWidth))
                }
            }
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)
    }
}

// MARK: - Info Chip

private struct InfoChip: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.45))
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(Color(hex: "#4A90D9"))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(hex: "#F8F9FB"))
        .cornerRadius(8)
    }
}

// MARK: - Preview

#Preview {
    ScanResult3DCard(
        leftMeasurement: .sampleLeft,
        rightMeasurement: .sampleRight
    )
    .padding()
}
