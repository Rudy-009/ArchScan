import SwiftUI

struct ResultView: View {
    let bilateralResult: BilateralResult
    var onRescan: () -> Void

    @State private var selectedFootSide: FootSide = .left

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 28) {
                    ResultHeaderView()

                    OverallLevelSection(bilateralResult: bilateralResult)

                    StageIndicatorView(level: bilateralResult.overallLevel)
                        .padding(.horizontal, 32)

                    if bilateralResult.isAsymmetric {
                        AsymmetryWarningView(
                            leftScore: bilateralResult.leftScore,
                            rightScore: bilateralResult.rightScore
                        )
                        .padding(.horizontal, 24)
                    }

                    // 3D Scan Visualization Section
                    ScanVisualizationSection(
                        bilateralResult: bilateralResult,
                        selectedSide: $selectedFootSide
                    )
                    .padding(.horizontal, 24)

                    BilateralComparisonSection(bilateralResult: bilateralResult)
                        .padding(.horizontal, 24)

                    DisclaimerView()
                        .padding(.horizontal, 24)

                    Button(action: onRescan) {
                        Text("Scan Again")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(AppColor.primary)
                            .cornerRadius(12)
                            .shadow(color: AppColor.primary.opacity(0.3), radius: 8, x: 0, y: 4)
                    }
                    .padding(.horizontal, 40)
                    .padding(.bottom, 32)
                }
                .padding(.top, 24)
            }
        }
    }
}

// MARK: - 3D Scan Visualization Section

private struct ScanVisualizationSection: View {
    let bilateralResult: BilateralResult
    @Binding var selectedSide: FootSide
    @State private var dragOffset: CGSize = .zero

    private var selectedMeasurement: FootMeasurement {
        selectedSide == .left ? bilateralResult.left : bilateralResult.right
    }

    var body: some View {
        VStack(spacing: 12) {
            Text("3D Scan Result")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(AppColor.text)

            // Foot side selector tabs
            HStack(spacing: 0) {
                ForEach(FootSide.allCases) { side in
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedSide = side
                        }
                    }) {
                        Text(side.rawValue)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(selectedSide == side ? .white : AppColor.text.opacity(0.6))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selectedSide == side ? AppColor.primary : Color.clear)
                            .cornerRadius(10)
                    }
                }
            }
            .padding(3)
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.06), radius: 4, x: 0, y: 2)

            // Point cloud heatmap canvas
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(hex: "#1A2332"))

                if selectedMeasurement.scanPoints.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "cube.transparent")
                            .font(.system(size: 32))
                            .foregroundColor(.white.opacity(0.3))
                        Text("No scan data available")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.4))
                    }
                } else {
                    FootHeatmapCanvas(
                        points: selectedMeasurement.scanPoints,
                        floorY: selectedMeasurement.floorY,
                        rotationAngle: atan2(dragOffset.width, 300)
                    )
                    .padding(16)
                }
            }
            .frame(height: 300)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation
                    }
                    .onEnded { _ in
                        withAnimation(.easeOut(duration: 0.3)) {
                            dragOffset = .zero
                        }
                    }
            )

            // Legend
            HStack(spacing: 16) {
                LegendItem(color: Color(hex: "#4A90D9"), label: "Floor")
                LegendItem(color: Color(hex: "#5EC98A"), label: "Mid")
                LegendItem(color: Color(hex: "#E05C5C"), label: "Top")
            }
            .font(.system(size: 11, weight: .medium))
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
    }
}

private struct LegendItem: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .foregroundColor(AppColor.text.opacity(0.5))
        }
    }
}

// MARK: - Foot Heatmap Canvas

private struct FootHeatmapCanvas: View {
    let points: [SIMD3<Float>]
    let floorY: Float
    let rotationAngle: CGFloat

    var body: some View {
        Canvas { context, size in
            guard !points.isEmpty else { return }

            // Find bounds
            var minX = Float.greatestFiniteMagnitude
            var maxX = -Float.greatestFiniteMagnitude
            var minZ = Float.greatestFiniteMagnitude
            var maxZ = -Float.greatestFiniteMagnitude
            var minY = Float.greatestFiniteMagnitude
            var maxY = -Float.greatestFiniteMagnitude

            for p in points {
                if p.x < minX { minX = p.x }
                if p.x > maxX { maxX = p.x }
                if p.z < minZ { minZ = p.z }
                if p.z > maxZ { maxZ = p.z }
                if p.y < minY { minY = p.y }
                if p.y > maxY { maxY = p.y }
            }

            let rangeX = maxX - minX
            let rangeZ = maxZ - minZ
            let rangeY = maxY - minY

            guard rangeX > 0 && rangeZ > 0 else { return }

            // Fit to canvas with padding
            let padding: CGFloat = 10
            let availW = size.width - padding * 2
            let availH = size.height - padding * 2

            let scaleX = availW / CGFloat(rangeX)
            let scaleZ = availH / CGFloat(rangeZ)
            let scale = min(scaleX, scaleZ)

            let offsetX = padding + (availW - CGFloat(rangeX) * scale) / 2
            let offsetZ = padding + (availH - CGFloat(rangeZ) * scale) / 2

            // Determine rotation center for drag interaction
            let cosA = Float(cos(rotationAngle))
            let sinA = Float(sin(rotationAngle))
            let centerX = (minX + maxX) / 2
            let centerZ = (minZ + maxZ) / 2

            // Downsample for rendering: max ~2000 points
            let stride = max(1, points.count / 2000)

            for i in Swift.stride(from: 0, to: points.count, by: stride) {
                let p = points[i]

                // Apply rotation around center
                let dx = p.x - centerX
                let dz = p.z - centerZ
                let rx = dx * cosA - dz * sinA + centerX
                let rz = dx * sinA + dz * cosA + centerZ

                let canvasX = offsetX + CGFloat(rx - minX) * scale
                let canvasY = offsetZ + CGFloat(rz - minZ) * scale

                // Color by Y height: blue (floor) -> green (mid) -> red (top)
                let heightNorm = rangeY > 0 ? (p.y - minY) / rangeY : 0.5
                let color = heightColor(heightNorm)

                let dotSize: CGFloat = max(2, scale * CGFloat(0.002))
                let rect = CGRect(
                    x: canvasX - dotSize / 2,
                    y: canvasY - dotSize / 2,
                    width: dotSize,
                    height: dotSize
                )
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
    }

    private func heightColor(_ t: Float) -> Color {
        // Blue -> Green -> Red gradient
        if t < 0.5 {
            let localT = t / 0.5
            return Color(
                red: Double(0.29 * (1 - localT) + 0.37 * localT),
                green: Double(0.56 * (1 - localT) + 0.79 * localT),
                blue: Double(0.85 * (1 - localT) + 0.54 * localT)
            )
        } else {
            let localT = (t - 0.5) / 0.5
            return Color(
                red: Double(0.37 * (1 - localT) + 0.88 * localT),
                green: Double(0.79 * (1 - localT) + 0.36 * localT),
                blue: Double(0.54 * (1 - localT) + 0.36 * localT)
            )
        }
    }
}

// MARK: - Header

private struct ResultHeaderView: View {
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(AppColor.normal)
                Text("Measurement Complete")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(AppColor.text)
            }
            Text("Both feet have been analyzed")
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(AppColor.text.opacity(0.55))
        }
        .scaleEffect(appeared ? 1 : 0.9)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                appeared = true
            }
        }
    }
}

// MARK: - Overall Level Section

private struct OverallLevelSection: View {
    let bilateralResult: BilateralResult

    var body: some View {
        VStack(spacing: 12) {
            Text(bilateralResult.overallLevel.rawValue)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 28)
                .padding(.vertical, 10)
                .background(bilateralResult.overallLevel.color)
                .cornerRadius(20)

            Text(String(format: "Overall Score: %.0f", bilateralResult.overallScore))
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundColor(AppColor.text.opacity(0.55))

            Text(bilateralResult.overallLevel.description)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(AppColor.text.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 48)

            HStack(spacing: 16) {
                FootLevelBadge(side: .left, level: bilateralResult.leftLevel, score: bilateralResult.leftScore)
                FootLevelBadge(side: .right, level: bilateralResult.rightLevel, score: bilateralResult.rightScore)
            }
            .padding(.top, 4)
        }
    }
}

private struct FootLevelBadge: View {
    let side: FootSide
    let level: FlatFootLevel
    let score: Float

    var body: some View {
        VStack(spacing: 4) {
            Text(side.rawValue)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(AppColor.text.opacity(0.5))
            Text(level.rawValue)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(level.color)
                .cornerRadius(12)
            Text(String(format: "%.0f pts", score))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundColor(AppColor.text.opacity(0.5))
        }
    }
}

// MARK: - Asymmetry Warning

private struct AsymmetryWarningView: View {
    let leftScore: Float
    let rightScore: Float

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundColor(AppColor.moderate)
            VStack(alignment: .leading, spacing: 2) {
                Text("Asymmetry Warning")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(AppColor.moderate)
                Text(String(format: "Score difference: %.0f pts (Left %.0f / Right %.0f)", abs(leftScore - rightScore), leftScore, rightScore))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(AppColor.text.opacity(0.6))
            }
            Spacer()
        }
        .padding(14)
        .background(AppColor.warningBackground)
        .cornerRadius(12)
    }
}

// MARK: - Stage Indicator

private struct StageIndicatorView: View {
    let level: FlatFootLevel

    private var levelIndex: Int {
        switch level {
        case .normal:   return 0
        case .mild:     return 1
        case .moderate: return 2
        case .severe:   return 3
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let indicatorX = geo.size.width * (CGFloat(levelIndex) / 3.0 + 1.0 / 6.0)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: AppColor.levelGradient,
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 8)

                    Circle()
                        .fill(.white)
                        .overlay(Circle().stroke(level.color, lineWidth: 3))
                        .frame(width: 20, height: 20)
                        .offset(x: indicatorX - 10)
                        .animation(.spring(response: 0.6, dampingFraction: 0.75), value: levelIndex)
                }
            }
            .frame(height: 20)

            HStack {
                Text("Normal")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColor.text.opacity(0.5))
                Spacer()
                Text("Severe")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColor.text.opacity(0.5))
            }
        }
    }
}

// MARK: - Bilateral Comparison Section

private struct BilateralComparisonSection: View {
    let bilateralResult: BilateralResult

    var body: some View {
        VStack(spacing: 12) {
            BilateralMetricCard(
                title: "Arch Height",
                leftValue: Double(bilateralResult.left.archHeight),
                rightValue: Double(bilateralResult.right.archHeight),
                normal: Double(FootMeasurement.normalArchHeight),
                unit: "mm",
                comparison: .atLeast,
                format: "%.1f"
            )
            BilateralMetricCard(
                title: "AHI (Arch Height Index)",
                leftValue: Double(bilateralResult.left.archHeightIndex),
                rightValue: Double(bilateralResult.right.archHeightIndex),
                normal: Double(FootMeasurement.normalAHI),
                unit: "",
                comparison: .atLeast,
                format: "%.2f"
            )
            BilateralMetricCard(
                title: "CSI (Chippaux Index)",
                leftValue: Double(bilateralResult.left.chippauxIndex),
                rightValue: Double(bilateralResult.right.chippauxIndex),
                normal: Double(FootMeasurement.normalCSI),
                unit: "%",
                comparison: .atMost,
                format: "%.0f"
            )
        }
    }
}

private enum ComparisonDirection {
    case atLeast, atMost
}

private struct BilateralMetricCard: View {
    let title: String
    let leftValue: Double
    let rightValue: Double
    let normal: Double
    let unit: String
    let comparison: ComparisonDirection
    let format: String

    private func isNormal(_ value: Double) -> Bool {
        switch comparison {
        case .atLeast: return value >= normal
        case .atMost:  return value <= normal
        }
    }

    private func statusColor(_ value: Double) -> Color {
        isNormal(value) ? AppColor.normal : AppColor.severe
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(AppColor.text.opacity(0.6))
                Spacer()
                let dirSymbol = comparison == .atLeast ? "↑" : "↓"
                Text("Ref. " + String(format: format, normal) + (unit.isEmpty ? "" : unit) + dirSymbol)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundColor(AppColor.text.opacity(0.45))
            }

            HStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text("Left")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(AppColor.text.opacity(0.45))
                    HStack(spacing: 4) {
                        Text(String(format: format, leftValue) + (unit.isEmpty ? "" : " " + unit))
                            .font(.system(size: 20, weight: .bold, design: .monospaced))
                            .foregroundColor(statusColor(leftValue))
                        Image(systemName: isNormal(leftValue) ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(statusColor(leftValue))
                    }
                }
                .frame(maxWidth: .infinity)

                Divider().frame(height: 40)

                VStack(spacing: 4) {
                    Text("Right")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(AppColor.text.opacity(0.45))
                    HStack(spacing: 4) {
                        Text(String(format: format, rightValue) + (unit.isEmpty ? "" : " " + unit))
                            .font(.system(size: 20, weight: .bold, design: .monospaced))
                            .foregroundColor(statusColor(rightValue))
                        Image(systemName: isNormal(rightValue) ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(statusColor(rightValue))
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
    }
}

// MARK: - Disclaimer

struct DisclaimerView: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundColor(AppColor.mild)
                .padding(.top, 1)
            Text("This result is for reference only. Please consult a specialist for an accurate diagnosis.")
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(AppColor.text.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(AppColor.disclaimerBackground)
        .cornerRadius(10)
    }
}

// MARK: - Preview

#Preview {
    ResultView(
        bilateralResult: .sample,
        onRescan: {}
    )
}
