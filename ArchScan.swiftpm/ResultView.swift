import SwiftUI
import SceneKit

struct ResultView: View {
    let bilateralResult: BilateralResult
    var onRescan: () -> Void
    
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
                    
                    BilateralPointCloudSection(bilateralResult: bilateralResult)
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

// MARK: - Bilateral Point Cloud Section

private struct BilateralPointCloudSection: View {
    let bilateralResult: BilateralResult

    var body: some View {
        VStack(spacing: 12) {
            Text("3D Scan Result")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(AppColor.text.opacity(0.7))

            HStack(spacing: 12) {
                // Left foot
                VStack(spacing: 6) {
                    Text("Left")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(AppColor.text.opacity(0.5))
                    PointCloudSceneView(
                        topDownPoints: bilateralResult.left.topDownPoints,
                        medialPoints: bilateralResult.left.medialPoints,
                        floorY: bilateralResult.left.floorY
                    )
                    .frame(height: 240)
                    .cornerRadius(12)
                }
                .frame(maxWidth: .infinity)

                // Right foot
                VStack(spacing: 6) {
                    Text("Right")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(AppColor.text.opacity(0.5))
                    PointCloudSceneView(
                        topDownPoints: bilateralResult.right.topDownPoints,
                        medialPoints: bilateralResult.right.medialPoints,
                        floorY: bilateralResult.right.floorY
                    )
                    .frame(height: 240)
                    .cornerRadius(12)
                }
                .frame(maxWidth: .infinity)
            }

            // Color legend
            HStack(spacing: 16) {
                HStack(spacing: 4) {
                    Circle().fill(.red).frame(width: 8, height: 8)
                    Text("Floor contact")
                }
                HStack(spacing: 4) {
                    Circle().fill(.blue).frame(width: 8, height: 8)
                    Text("Arch (elevated)")
                }
            }
            .font(.system(size: 12, design: .rounded))
            .foregroundColor(AppColor.text.opacity(0.6))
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
