import SwiftUI
import Charts

struct ReportView: View {
    let measurement: FootMeasurement
    let level: FlatFootLevel
    var onRescan: () -> Void

    var body: some View {
        ZStack {
            Color(hex: "#F8F9FB").ignoresSafeArea()

            ScrollView {
                VStack(spacing: 28) {
                    // Title
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("상세 리포트")
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .foregroundColor(Color(hex: "#1C2B3A"))
                            Text("발 아치 분석 결과 상세")
                                .font(.system(size: 14, weight: .regular))
                                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 24)

                    // Section 1: Metric charts
                    SectionHeader(title: "지표별 상세 분석", number: "01")
                        .padding(.horizontal, 28)

                    MetricChartCard(
                        title: "아치 높이 (Arch Height)",
                        subtitle: "발의 굴곡 높이를 직접 측정한 값",
                        measured: Double(measurement.archHeight),
                        normal: Double(FootMeasurement.normalArchHeight),
                        unit: "mm",
                        comparison: .atLeast,
                        format: "%.1f",
                        accentColor: level.color
                    )
                    .padding(.horizontal, 24)

                    MetricChartCard(
                        title: "AHI (Arch Height Index)",
                        subtitle: "아치 높이를 발 길이로 나눈 표준화 지수",
                        measured: Double(measurement.archHeightIndex),
                        normal: Double(FootMeasurement.normalAHI),
                        unit: "",
                        comparison: .atLeast,
                        format: "%.2f",
                        accentColor: level.color
                    )
                    .padding(.horizontal, 24)

                    MetricChartCard(
                        title: "CSI (Chippaux-Smirak Index)",
                        subtitle: "발 중간부 폭과 최대 폭의 비율",
                        measured: Double(measurement.chippauxIndex),
                        normal: Double(FootMeasurement.normalCSI),
                        unit: "%",
                        comparison: .atMost,
                        format: "%.0f",
                        accentColor: level.color
                    )
                    .padding(.horizontal, 24)

                    // Section 2: Foot cross-section
                    SectionHeader(title: "발 아치 단면 비교", number: "02")
                        .padding(.horizontal, 28)

                    FootCrossSectionView(
                        archHeight: Double(measurement.archHeight),
                        level: level
                    )
                    .frame(height: 240)
                    .padding(.horizontal, 24)

                    // Section 3: Summary
                    SectionHeader(title: "진단 요약", number: "03")
                        .padding(.horizontal, 28)

                    SummaryCard(measurement: measurement, level: level)
                        .padding(.horizontal, 24)

                    DisclaimerView()
                        .padding(.horizontal, 24)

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
                    .padding(.bottom, 40)
                }
            }
        }
    }
}

// MARK: - Section Header

private struct SectionHeader: View {
    let title: String
    let number: String

    var body: some View {
        HStack(spacing: 10) {
            Text(number)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(Color(hex: "#4A90D9"))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color(hex: "#4A90D9").opacity(0.12))
                .cornerRadius(5)
            Text(title)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(Color(hex: "#1C2B3A"))
            Spacer()
        }
    }
}

// MARK: - Metric Chart Card

private enum MetricComparison { case atLeast, atMost }

private struct MetricChartCard: View {
    let title: String
    let subtitle: String
    let measured: Double
    let normal: Double
    let unit: String
    let comparison: MetricComparison
    let format: String
    let accentColor: Color

    private var isNormal: Bool {
        comparison == .atLeast ? measured >= normal : measured <= normal
    }

    private var statusColor: Color {
        isNormal ? Color(hex: "#5EC98A") : accentColor
    }

    private var barData: [BarDatum] {
        [
            BarDatum(label: "내 수치", value: measured, color: statusColor),
            BarDatum(label: "정상 기준", value: normal, color: Color(hex: "#B0BCCC"))
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(hex: "#1C2B3A"))
                Text(subtitle)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
            }

            Chart(barData) { datum in
                BarMark(
                    x: .value("값", datum.value),
                    y: .value("구분", datum.label)
                )
                .foregroundStyle(datum.color)
                .cornerRadius(5)
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .frame(height: 70)

            HStack {
                Text("내 값: " + String(format: format, measured) + (unit.isEmpty ? "" : " " + unit))
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(statusColor)
                Text("/")
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.3))
                let dirLabel = comparison == .atLeast ? "이상" : "이하"
                Text("정상: " + String(format: format, normal) + (unit.isEmpty ? "" : " " + unit) + " " + dirLabel)
                    .font(.system(size: 13, weight: .regular, design: .monospaced))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
            }
        }
        .padding(18)
        .background(Color.white)
        .cornerRadius(14)
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 2)
    }
}

private struct BarDatum: Identifiable {
    let id = UUID()
    let label: String
    let value: Double
    let color: Color
}

// MARK: - Foot Cross-Section View

struct FootCrossSectionView: View {
    let archHeight: Double
    let level: FlatFootLevel

    @State private var selectedRegion: FootRegion? = nil

    enum FootRegion: String, CaseIterable {
        case heel = "발뒤꿈치"
        case arch = "아치"
        case ball = "발볼"
        case toes = "발가락"

        var description: String {
            switch self {
            case .heel: return "발뒤꿈치는 체중의 충격을 흡수하는 역할을 합니다."
            case .arch: return "아치는 보행 시 스프링처럼 에너지를 저장·방출합니다."
            case .ball: return "발볼은 추진력을 생성하는 주요 압력점입니다."
            case .toes: return "발가락은 균형 유지와 보행 방향을 안정시킵니다."
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("회색 점선: 정상 아치  ·  실선: 내 아치 (탭하여 상세보기)")
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
                .padding(.horizontal, 18)

            Canvas { context, size in
                drawCrossSection(context: context, size: size)
            }
            .overlay(RegionTapOverlay(selectedRegion: $selectedRegion))
            .frame(height: 160)
            .background(Color.white)
            .cornerRadius(14)
            .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 2)
            .padding(.horizontal, 0)
            .popover(item: $selectedRegion) { region in
                VStack(alignment: .leading, spacing: 6) {
                    Text(region.rawValue)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(Color(hex: "#1C2B3A"))
                    Text(region.description)
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: "#1C2B3A").opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(width: 220)
                .presentationCompactAdaptation(.popover)
            }
        }
        .padding(.horizontal, 24)
    }

    private func drawCrossSection(context: GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let pad: CGFloat = 20

        // Normal arch (dashed gray)
        var normalPath = Path()
        normalPath.move(to: CGPoint(x: pad, y: h - pad))
        normalPath.addCurve(
            to: CGPoint(x: w * 0.5, y: h * 0.25),
            control1: CGPoint(x: w * 0.2, y: h - pad),
            control2: CGPoint(x: w * 0.35, y: h * 0.22)
        )
        normalPath.addCurve(
            to: CGPoint(x: w - pad, y: h - pad),
            control1: CGPoint(x: w * 0.65, y: h * 0.22),
            control2: CGPoint(x: w * 0.8, y: h - pad)
        )

        context.stroke(
            normalPath,
            with: .color(Color(hex: "#B0BCCC")),
            style: StrokeStyle(lineWidth: 2, dash: [6, 4])
        )

        // My arch (solid, colored)
        let archRatio = min(archHeight / 18.0, 1.0)
        let myArchTop = h * 0.25 + (h * 0.45) * (1.0 - archRatio)

        var myPath = Path()
        myPath.move(to: CGPoint(x: pad, y: h - pad))
        myPath.addCurve(
            to: CGPoint(x: w * 0.5, y: myArchTop),
            control1: CGPoint(x: w * 0.2, y: h - pad),
            control2: CGPoint(x: w * 0.35, y: myArchTop)
        )
        myPath.addCurve(
            to: CGPoint(x: w - pad, y: h - pad),
            control1: CGPoint(x: w * 0.65, y: myArchTop),
            control2: CGPoint(x: w * 0.8, y: h - pad)
        )

        context.stroke(
            myPath,
            with: .color(level.color),
            style: StrokeStyle(lineWidth: 3, lineCap: .round)
        )

        // Baseline
        var baseline = Path()
        baseline.move(to: CGPoint(x: pad, y: h - pad))
        baseline.addLine(to: CGPoint(x: w - pad, y: h - pad))
        context.stroke(baseline, with: .color(Color(hex: "#1C2B3A").opacity(0.15)), lineWidth: 1.5)
    }
}

private struct RegionTapOverlay: View {
    @Binding var selectedRegion: FootCrossSectionView.FootRegion?

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let regions: [(FootCrossSectionView.FootRegion, CGRect)] = [
                (.heel, CGRect(x: 0, y: 0, width: w * 0.22, height: h)),
                (.arch, CGRect(x: w * 0.22, y: 0, width: w * 0.34, height: h)),
                (.ball, CGRect(x: w * 0.56, y: 0, width: w * 0.24, height: h)),
                (.toes, CGRect(x: w * 0.80, y: 0, width: w * 0.20, height: h))
            ]
            ZStack {
                ForEach(regions, id: \.0) { region, rect in
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                        .onTapGesture {
                            selectedRegion = (selectedRegion == region) ? nil : region
                        }
                }
            }
        }
    }
}

extension FootCrossSectionView.FootRegion: Identifiable {
    var id: String { rawValue }
}

// MARK: - Summary Card

private struct SummaryCard: View {
    let measurement: FootMeasurement
    let level: FlatFootLevel

    private let score: Double

    init(measurement: FootMeasurement, level: FlatFootLevel) {
        self.measurement = measurement
        self.level = level
        self.score = FlatFootClassifier.totalScore(for: measurement)
    }

    var body: some View {
        VStack(spacing: 16) {
            // Badge row
            HStack {
                Text(level.rawValue)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(level.color)
                    .cornerRadius(14)
                Spacer()
                Text(String(format: "종합 %.0f점 / 100점", score))
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.6))
            }

            Divider()

            // Metrics grid
            HStack(spacing: 0) {
                SummaryMetric(label: "아치 높이", value: String(format: "%.1f mm", measurement.archHeight))
                Divider().frame(height: 40)
                SummaryMetric(label: "AHI", value: String(format: "%.2f", measurement.archHeightIndex))
                Divider().frame(height: 40)
                SummaryMetric(label: "CSI", value: String(format: "%.0f%%", measurement.chippauxIndex))
            }
        }
        .padding(18)
        .background(Color.white)
        .cornerRadius(14)
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 2)
    }
}

private struct SummaryMetric: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.5))
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundColor(Color(hex: "#1C2B3A"))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Preview

#Preview {
    ReportView(
        measurement: .sample,
        level: .mild,
        onRescan: {}
    )
    .frame(width: 1024, height: 1366)
}
