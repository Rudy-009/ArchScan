import SwiftUI

struct ResultView: View {
    let bilateralResult: BilateralResult
    var onRescan: () -> Void

    var body: some View {
        ZStack {
            Color(hex: "#F8F9FB").ignoresSafeArea()

            ScrollView {
                VStack(spacing: 28) {
                    // Header
                    ResultHeaderView()

                    // Overall level badge
                    OverallLevelSection(bilateralResult: bilateralResult)

                    // Stage indicator
                    StageIndicatorView(level: bilateralResult.overallLevel)
                        .padding(.horizontal, 32)

                    // Asymmetry warning
                    if bilateralResult.isAsymmetric {
                        AsymmetryWarningView(
                            leftScore: bilateralResult.leftScore,
                            rightScore: bilateralResult.rightScore
                        )
                        .padding(.horizontal, 24)
                    }

                    // Bilateral comparison cards
                    BilateralComparisonSection(bilateralResult: bilateralResult)
                        .padding(.horizontal, 24)

                    // 3D 스캔 결과 시각화
                    ScanResult3DCard(
                        leftMeasurement: bilateralResult.left,
                        rightMeasurement: bilateralResult.right
                    )
                    .padding(.horizontal, 24)

                    // Disclaimer
                    DisclaimerView()
                        .padding(.horizontal, 24)

                    // Action button
                    Button(action: onRescan) {
                        Text("다시 검사하기")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color(hex: "#4A90D9"))
                            .cornerRadius(12)
                            .shadow(color: Color(hex: "#4A90D9").opacity(0.3), radius: 8, x: 0, y: 4)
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
                    .foregroundColor(Color(hex: "#5EC98A"))
                Text("양발 측정 완료")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: "#1C2B3A"))
            }
            Text("양발 아치 분석이 완료되었습니다")
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.55))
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
            // Overall badge
            Text(bilateralResult.overallLevel.rawValue)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 28)
                .padding(.vertical, 10)
                .background(bilateralResult.overallLevel.color)
                .cornerRadius(20)

            Text(String(format: "종합 점수: %.0f점", bilateralResult.overallScore))
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.55))

            Text(bilateralResult.overallLevel.description)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 48)

            // Per-foot badges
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
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
            Text(level.rawValue)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(level.color)
                .cornerRadius(12)
            Text(String(format: "%.0f점", score))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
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
                .foregroundColor(Color(hex: "#E07B23"))
            VStack(alignment: .leading, spacing: 2) {
                Text("좌우 비대칭 주의")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(hex: "#E07B23"))
                Text(String(format: "양발 점수 차이: %.0f점 (왼발 %.0f점 / 오른발 %.0f점)", abs(leftScore - rightScore), leftScore, rightScore))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.6))
            }
            Spacer()
        }
        .padding(14)
        .background(Color(hex: "#FFF0E0"))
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
            // Track
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // Background track
                    Capsule()
                        .fill(Color(hex: "#E5E9EF"))
                        .frame(height: 8)

                    // Colored progress
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#5EC98A"), Color(hex: "#F5A623"),
                                         Color(hex: "#E07B23"), Color(hex: "#E05C5C")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(
                            width: geo.size.width * (CGFloat(levelIndex) / 3.0 + 1.0 / 6.0),
                            height: 8
                        )
                        .animation(.spring(response: 0.6, dampingFraction: 0.75), value: levelIndex)

                    // Position dot
                    Circle()
                        .fill(.white)
                        .overlay(Circle().stroke(level.color, lineWidth: 3))
                        .frame(width: 20, height: 20)
                        .offset(x: geo.size.width * (CGFloat(levelIndex) / 3.0) - 10)
                        .animation(.spring(response: 0.6, dampingFraction: 0.75), value: levelIndex)
                }
            }
            .frame(height: 20)

            // Labels
            HStack {
                Text("정상")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
                Spacer()
                Text("심각")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
            }
        }
    }
}

// MARK: - Bilateral Comparison Section

private struct BilateralComparisonSection: View {
    let bilateralResult: BilateralResult

    var body: some View {
        VStack(spacing: 12) {
            // 주 지표: AHI (점수 산출에 60% 반영)
            BilateralMetricCard(
                title: "AHI (아치 높이 지수)",
                leftValue: Double(bilateralResult.left.archHeightIndex),
                rightValue: Double(bilateralResult.right.archHeightIndex),
                normal: Double(FootMeasurement.normalAHI),
                unit: "",
                comparison: .atLeast,
                format: "%.2f",
                isPrimary: true
            )
            // 주 지표: CSI (점수 산출에 40% 반영)
            BilateralMetricCard(
                title: "CSI (샤포 지수)",
                leftValue: Double(bilateralResult.left.chippauxIndex),
                rightValue: Double(bilateralResult.right.chippauxIndex),
                normal: Double(FootMeasurement.normalCSI),
                unit: "%",
                comparison: .atMost,
                format: "%.0f",
                isPrimary: true
            )
            // 보조 참고: 아치 높이 (점수 미반영 — LiDAR 표면 측정값)
            BilateralMetricCard(
                title: "아치 높이 (참고)",
                leftValue: Double(bilateralResult.left.archHeight),
                rightValue: Double(bilateralResult.right.archHeight),
                normal: Double(FootMeasurement.normalArchHeight),
                unit: "mm",
                comparison: .atLeast,
                format: "%.1f",
                isPrimary: false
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
    var isPrimary: Bool = true

    private func isNormal(_ value: Double) -> Bool {
        switch comparison {
        case .atLeast: return value >= normal
        case .atMost:  return value <= normal
        }
    }

    private func statusColor(_ value: Double) -> Color {
        if !isPrimary {
            // 보조 지표는 연한 색상으로 표시
            return isNormal(value)
                ? Color(hex: "#5EC98A").opacity(0.7)
                : Color(hex: "#E05C5C").opacity(0.7)
        }
        return isNormal(value) ? Color(hex: "#5EC98A") : Color(hex: "#E05C5C")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Title row
            HStack {
                HStack(spacing: 4) {
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Color(hex: "#1C2B3A").opacity(isPrimary ? 0.6 : 0.45))
                    if !isPrimary {
                        Text("참고")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(Color(hex: "#4A90D9").opacity(0.7))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color(hex: "#4A90D9").opacity(0.1))
                            .cornerRadius(4)
                    }
                }
                Spacer()
                let dirSymbol = comparison == .atLeast ? "↑" : "↓"
                Text("기준 " + String(format: format, normal) + (unit.isEmpty ? "" : unit) + dirSymbol)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.45))
            }

            // Left/Right comparison
            HStack(spacing: 16) {
                // Left
                VStack(spacing: 4) {
                    Text("왼발")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color(hex: "#1C2B3A").opacity(0.45))
                    HStack(spacing: 4) {
                        Text(String(format: format, leftValue) + (unit.isEmpty ? "" : " " + unit))
                            .font(.system(size: isPrimary ? 20 : 17, weight: .bold, design: .monospaced))
                            .foregroundColor(statusColor(leftValue))
                        Image(systemName: isNormal(leftValue) ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.system(size: isPrimary ? 16 : 14))
                            .foregroundColor(statusColor(leftValue))
                    }
                }
                .frame(maxWidth: .infinity)

                Divider().frame(height: 40)

                // Right
                VStack(spacing: 4) {
                    Text("오른발")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color(hex: "#1C2B3A").opacity(0.45))
                    HStack(spacing: 4) {
                        Text(String(format: format, rightValue) + (unit.isEmpty ? "" : " " + unit))
                            .font(.system(size: isPrimary ? 20 : 17, weight: .bold, design: .monospaced))
                            .foregroundColor(statusColor(rightValue))
                        Image(systemName: isNormal(rightValue) ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.system(size: isPrimary ? 16 : 14))
                            .foregroundColor(statusColor(rightValue))
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .background(isPrimary ? Color.white : Color(hex: "#F8F9FB"))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(isPrimary ? 0.06 : 0.03), radius: 6, x: 0, y: 2)
    }
}

// MARK: - Disclaimer

struct DisclaimerView: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundColor(Color(hex: "#F5A623"))
                .padding(.top, 1)
            Text("이 결과는 참고용이며, 정확한 진단은 전문의와 상담하세요.")
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(Color(hex: "#FFF8EC"))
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
