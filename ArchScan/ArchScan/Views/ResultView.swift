import SwiftUI

struct ResultView: View {
    let measurement: FootMeasurement
    let level: FlatFootLevel
    var onShowReport: () -> Void
    var onRescan: () -> Void

    private let score: Double

    init(measurement: FootMeasurement, level: FlatFootLevel,
         onShowReport: @escaping () -> Void,
         onRescan: @escaping () -> Void) {
        self.measurement = measurement
        self.level = level
        self.onShowReport = onShowReport
        self.onRescan = onRescan
        self.score = FlatFootClassifier.totalScore(for: measurement)
    }

    var body: some View {
        ZStack {
            Color(hex: "#F8F9FB").ignoresSafeArea()

            ScrollView {
                VStack(spacing: 28) {
                    // Header
                    ResultHeaderView()

                    // Stage indicator
                    StageIndicatorView(level: level)
                        .padding(.horizontal, 32)

                    // Level badge
                    LevelBadgeView(level: level, score: score)

                    // Metric cards
                    MetricComparisonSection(measurement: measurement)
                        .padding(.horizontal, 24)

                    // Disclaimer
                    DisclaimerView()
                        .padding(.horizontal, 24)

                    // Action buttons
                    VStack(spacing: 12) {
                        Button(action: onShowReport) {
                            HStack(spacing: 6) {
                                Text("상세 리포트 보기")
                                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                                Text("→")
                                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color(hex: "#4A90D9"))
                            .cornerRadius(12)
                            .shadow(color: Color(hex: "#4A90D9").opacity(0.3), radius: 8, x: 0, y: 4)
                        }

                        Button(action: onRescan) {
                            Text("다시 검사하기")
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundColor(Color(hex: "#4A90D9"))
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

// MARK: - Header

private struct ResultHeaderView: View {
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(Color(hex: "#5EC98A"))
                Text("측정 완료")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: "#1C2B3A"))
            }
            Text("발 아치 분석이 완료되었습니다")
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

// MARK: - Level Badge

private struct LevelBadgeView: View {
    let level: FlatFootLevel
    let score: Double

    var body: some View {
        VStack(spacing: 8) {
            Text(level.rawValue)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 28)
                .padding(.vertical, 10)
                .background(level.color)
                .cornerRadius(20)

            Text(String(format: "종합 점수: %.0f점", score))
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.55))

            Text(level.description)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 48)
        }
    }
}

// MARK: - Metric Comparison Section

private struct MetricComparisonSection: View {
    let measurement: FootMeasurement

    var body: some View {
        VStack(spacing: 12) {
            ResultMetricCard(
                title: "아치 높이",
                measured: Double(measurement.archHeight),
                normal: Double(FootMeasurement.normalArchHeight),
                unit: "mm",
                comparison: .atLeast,
                format: "%.1f"
            )
            ResultMetricCard(
                title: "AHI (아치 높이 지수)",
                measured: Double(measurement.archHeightIndex),
                normal: Double(FootMeasurement.normalAHI),
                unit: "",
                comparison: .atLeast,
                format: "%.2f"
            )
            ResultMetricCard(
                title: "CSI (샤포 지수)",
                measured: Double(measurement.chippauxIndex),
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

private struct ResultMetricCard: View {
    let title: String
    let measured: Double
    let normal: Double
    let unit: String
    let comparison: ComparisonDirection
    let format: String

    private var isNormal: Bool {
        switch comparison {
        case .atLeast: return measured >= normal
        case .atMost:  return measured <= normal
        }
    }

    private var statusColor: Color {
        isNormal ? Color(hex: "#5EC98A") : Color(hex: "#E05C5C")
    }

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.6))

                Text(String(format: format, measured) + (unit.isEmpty ? "" : " " + unit))
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .foregroundColor(statusColor)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("기준")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.45))
                let dirSymbol = comparison == .atLeast ? "↑" : "↓"
                Text(String(format: format, normal) + (unit.isEmpty ? "" : " " + unit) + dirSymbol)
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.55))
            }

            // Status indicator
            Image(systemName: isNormal ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 22))
                .foregroundColor(statusColor)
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
        measurement: .sample,
        level: .mild,
        onShowReport: {},
        onRescan: {}
    )
    .frame(width: 1024, height: 1366)
}
