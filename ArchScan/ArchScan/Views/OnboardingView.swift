import SwiftUI

struct OnboardingView: View {
    var onStart: () -> Void

    @State private var archTrim: CGFloat = 0
    @State private var showSubtitle = false
    @State private var showStat = false
    @State private var showButton = false

    var body: some View {
        ZStack {
            Color(hex: "#F8F9FB")
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // Foot arch drawing animation
                ArchLineAnimation(trim: archTrim)
                    .frame(width: 280, height: 160)
                    .padding(.bottom, 40)

                // App title
                Text("ArchScan")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: "#1C2B3A"))
                    .padding(.bottom, 8)

                // Subtitle
                Text("Scan. Understand. Walk Better.")
                    .font(.system(size: 18, weight: .medium, design: .rounded))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.65))
                    .opacity(showSubtitle ? 1 : 0)
                    .offset(y: showSubtitle ? 0 : 8)
                    .animation(.easeOut(duration: 0.5), value: showSubtitle)
                    .padding(.bottom, 32)

                // Stat text
                Text("전 세계 인구의 20~30%는 평발이지만,\n대부분 자신이 평발인지 모릅니다.")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.55))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .opacity(showStat ? 1 : 0)
                    .offset(y: showStat ? 0 : 8)
                    .animation(.easeOut(duration: 0.5), value: showStat)
                    .padding(.horizontal, 48)
                    .padding(.bottom, 48)

                // CTA button
                Button(action: onStart) {
                    HStack(spacing: 6) {
                        Text("내 발 검사하기")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                        Text("→")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 40)
                    .padding(.vertical, 16)
                    .background(Color(hex: "#4A90D9"))
                    .cornerRadius(12)
                    .shadow(color: Color(hex: "#4A90D9").opacity(0.35), radius: 10, x: 0, y: 4)
                }
                .scaleEffect(showButton ? 1 : 0.88)
                .opacity(showButton ? 1 : 0)
                .animation(.spring(response: 0.45, dampingFraction: 0.7), value: showButton)

                Spacer()
            }
            .padding(.horizontal, 32)
        }
        .onAppear {
            // Trigger arch draw animation
            withAnimation(.easeInOut(duration: 1.5)) {
                archTrim = 1
            }
            // Stagger subsequent elements
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                showSubtitle = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                showStat = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                showButton = true
            }
        }
    }
}

// MARK: - Arch Line Animation

private struct ArchLineAnimation: View {
    var trim: CGFloat

    var body: some View {
        ZStack {
            // Background foot silhouette
            FootSilhouettePath()
                .stroke(Color(hex: "#1C2B3A").opacity(0.08), lineWidth: 2)

            // Animated arch highlight line
            ArchCurvePath()
                .trim(from: 0, to: trim)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: "#4A90D9"), Color(hex: "#5EC98A")],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                )

            // Dot markers
            FootDotMarkers(visible: trim > 0.9)
        }
    }
}

private struct FootSilhouettePath: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        // Simplified foot outline (top view, heel at left, toes at right)
        path.move(to: CGPoint(x: w * 0.05, y: h * 0.5))
        path.addCurve(
            to: CGPoint(x: w * 0.95, y: h * 0.42),
            control1: CGPoint(x: w * 0.15, y: h * 0.22),
            control2: CGPoint(x: w * 0.7, y: h * 0.18)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.05, y: h * 0.5),
            control1: CGPoint(x: w * 0.72, y: h * 0.65),
            control2: CGPoint(x: w * 0.18, y: h * 0.78)
        )
        path.closeSubpath()
        return path
    }
}

private struct ArchCurvePath: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        // Arch curve line from heel to ball of foot (lateral view projection)
        path.move(to: CGPoint(x: w * 0.08, y: h * 0.72))
        path.addCurve(
            to: CGPoint(x: w * 0.52, y: h * 0.32),
            control1: CGPoint(x: w * 0.22, y: h * 0.72),
            control2: CGPoint(x: w * 0.38, y: h * 0.32)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.88, y: h * 0.65),
            control1: CGPoint(x: w * 0.68, y: h * 0.32),
            control2: CGPoint(x: w * 0.82, y: h * 0.52)
        )
        return path
    }
}

private struct FootDotMarkers: View {
    var visible: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let positions: [(CGFloat, CGFloat)] = [
                (0.08, 0.72),
                (0.52, 0.32),
                (0.88, 0.65)
            ]
            ForEach(positions.indices, id: \.self) { i in
                Circle()
                    .fill(Color(hex: "#4A90D9"))
                    .frame(width: 8, height: 8)
                    .position(x: w * positions[i].0, y: h * positions[i].1)
                    .scaleEffect(visible ? 1 : 0)
                    .animation(
                        .spring(response: 0.35, dampingFraction: 0.6)
                            .delay(Double(i) * 0.08),
                        value: visible
                    )
            }
        }
    }
}

// MARK: - Preview

#Preview {
    OnboardingView(onStart: {})
        .frame(width: 1024, height: 1366)
}
