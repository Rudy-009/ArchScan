import SwiftUI

struct ResultView: View {
    let bilateralResult: BilateralResult
    var onRescan: () -> Void
    var onSave: (() -> Void)?
    var onViewHistory: (() -> Void)?

    @State private var isSaved = false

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

                    // Foot Height Map (only if scan points available)
                    if !bilateralResult.left.scanPoints.isEmpty || !bilateralResult.right.scanPoints.isEmpty {
                        FootHeatmapSection(bilateralResult: bilateralResult)
                            .padding(.horizontal, 24)
                    }

                    DisclaimerView()
                        .padding(.horizontal, 24)

                    VStack(spacing: 12) {
                        if let onSave {
                            Button(action: {
                                onSave()
                                isSaved = true
                            }) {
                                HStack(spacing: 8) {
                                    Image(systemName: isSaved ? "checkmark.circle.fill" : "square.and.arrow.down")
                                        .font(.system(size: 16, weight: .medium))
                                    Text(isSaved ? "Saved" : "Save Result")
                                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(isSaved ? AppColor.normal : AppColor.primary)
                                .cornerRadius(12)
                                .shadow(color: (isSaved ? AppColor.normal : AppColor.primary).opacity(0.3), radius: 8, x: 0, y: 4)
                            }
                            .disabled(isSaved)
                        }

                        if let onViewHistory {
                            Button(action: onViewHistory) {
                                HStack(spacing: 6) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.system(size: 15))
                                    Text("View History")
                                        .font(.system(size: 16, weight: .medium, design: .rounded))
                                }
                                .foregroundColor(AppColor.primary)
                            }
                        }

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
                    }
                    .padding(.horizontal, 40)
                    .padding(.bottom, 32)
                }
                .padding(.top, 24)
            }
        }
    }
}

// MARK: - Foot Heatmap Section

private struct FootHeatmapSection: View {
    let bilateralResult: BilateralResult

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Foot Height Map")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(AppColor.text)

            HStack(spacing: 16) {
                if !bilateralResult.left.scanPoints.isEmpty {
                    VStack(spacing: 6) {
                        Text("Left")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(AppColor.text.opacity(0.5))
                        FootHeatmapCanvas(
                            points: bilateralResult.left.scanPoints,
                            floorY: bilateralResult.left.floorY
                        )
                        .frame(height: 200)
                    }
                }

                if !bilateralResult.right.scanPoints.isEmpty {
                    VStack(spacing: 6) {
                        Text("Right")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(AppColor.text.opacity(0.5))
                        FootHeatmapCanvas(
                            points: bilateralResult.right.scanPoints,
                            floorY: bilateralResult.right.floorY
                        )
                        .frame(height: 200)
                    }
                }
            }

            // Color legend
            HStack(spacing: 4) {
                Text("Low")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(AppColor.text.opacity(0.4))
                HeatmapLegendBar()
                    .frame(height: 8)
                Text("High")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(AppColor.text.opacity(0.4))
            }
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
    }
}

// MARK: - Foot Heatmap Canvas

private struct FootHeatmapCanvas: View {
    let points: [SIMD3<Float>]
    let floorY: Float

    var body: some View {
        Canvas { context, size in
            guard !points.isEmpty else { return }

            // Compute bounds
            var minX = Float.greatestFiniteMagnitude
            var maxX = -Float.greatestFiniteMagnitude
            var minZ = Float.greatestFiniteMagnitude
            var maxZ = -Float.greatestFiniteMagnitude
            var maxHeight: Float = 0.001

            for p in points {
                if p.x < minX { minX = p.x }
                if p.x > maxX { maxX = p.x }
                if p.z < minZ { minZ = p.z }
                if p.z > maxZ { maxZ = p.z }
                let h = p.y - floorY
                if h > maxHeight { maxHeight = h }
            }

            let rangeX = max(maxX - minX, 0.001)
            let rangeZ = max(maxZ - minZ, 0.001)

            // Aspect-fit the foot into the canvas
            let scaleX = size.width / CGFloat(rangeX)
            let scaleY = size.height / CGFloat(rangeZ)
            let scale = min(scaleX, scaleY) * 0.9
            let offsetX = (size.width - CGFloat(rangeX) * scale) / 2
            let offsetY = (size.height - CGFloat(rangeZ) * scale) / 2

            for p in points {
                let nx = CGFloat(p.x - minX) * scale + offsetX
                let ny = CGFloat(p.z - minZ) * scale + offsetY
                let heightNorm = max(0, min(1, CGFloat((p.y - floorY) / maxHeight)))

                let color = heatmapColor(t: heightNorm)
                let dotSize: CGFloat = min(max(2, 4 * scale / 1000), 8)

                context.fill(
                    Path(ellipseIn: CGRect(
                        x: nx - dotSize / 2,
                        y: ny - dotSize / 2,
                        width: dotSize,
                        height: dotSize
                    )),
                    with: .color(color)
                )
            }
        }
    }

    /// Map normalized height [0,1] to color: blue → green → yellow → red
    private func heatmapColor(t: CGFloat) -> Color {
        if t < 0.33 {
            let s = t / 0.33
            return Color(
                red: 0,
                green: s * 0.8,
                blue: 1.0 - s * 0.5
            )
        } else if t < 0.66 {
            let s = (t - 0.33) / 0.33
            return Color(
                red: s * 1.0,
                green: 0.8 + s * 0.2,
                blue: 0.5 - s * 0.5
            )
        } else {
            let s = (t - 0.66) / 0.34
            return Color(
                red: 1.0,
                green: 1.0 - s * 0.7,
                blue: 0
            )
        }
    }
}

// MARK: - Heatmap Legend Bar

private struct HeatmapLegendBar: View {
    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                let steps = 30
                let stepWidth = size.width / CGFloat(steps)
                for i in 0..<steps {
                    let t = CGFloat(i) / CGFloat(steps - 1)
                    let color = legendColor(t: t)
                    let rect = CGRect(
                        x: CGFloat(i) * stepWidth,
                        y: 0,
                        width: stepWidth + 1,
                        height: size.height
                    )
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .cornerRadius(4)
    }

    private func legendColor(t: CGFloat) -> Color {
        if t < 0.33 {
            let s = t / 0.33
            return Color(red: 0, green: s * 0.8, blue: 1.0 - s * 0.5)
        } else if t < 0.66 {
            let s = (t - 0.33) / 0.33
            return Color(red: s * 1.0, green: 0.8 + s * 0.2, blue: 0.5 - s * 0.5)
        } else {
            let s = (t - 0.66) / 0.34
            return Color(red: 1.0, green: 1.0 - s * 0.7, blue: 0)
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
        onRescan: {},
        onSave: {},
        onViewHistory: {}
    )
}
