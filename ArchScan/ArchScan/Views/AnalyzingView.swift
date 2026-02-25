import SwiftUI
import Combine

struct AnalyzingView: View {
    let bilateralResult: BilateralResult
    var onComplete: () -> Void

    // Left foot animated values
    @State private var animLeftArchHeight: Double = 0
    @State private var animLeftAHI: Double = 0
    @State private var animLeftCSI: Double = 0

    // Right foot animated values
    @State private var animRightArchHeight: Double = 0
    @State private var animRightAHI: Double = 0
    @State private var animRightCSI: Double = 0

    @State private var dotCount = 1
    @State private var rotationAngle: Double = 0
    @State private var particleOpacity: Double = 0

    private let animationDuration: Double = 2.5
    private let dotTimer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color(hex: "#F8F9FB").ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // 3D foot visualization (SwiftUI animated)
                BilateralFootRotationView(rotation: rotationAngle, particleOpacity: particleOpacity)
                    .frame(width: 400, height: 220)
                    .padding(.bottom, 32)

                // Bilateral metric counting animations
                HStack(alignment: .top, spacing: 20) {
                    // Left foot
                    VStack(spacing: 12) {
                        FootSideBadge(side: .left)
                        MetricCounterRow(label: "arch_height", value: animLeftArchHeight, unit: "mm", format: "%.1f")
                        MetricCounterRow(label: "AHI", value: animLeftAHI, unit: "", format: "%.2f")
                        MetricCounterRow(label: "CSI", value: animLeftCSI, unit: "%", format: "%.0f")
                    }

                    // Right foot
                    VStack(spacing: 12) {
                        FootSideBadge(side: .right)
                        MetricCounterRow(label: "arch_height", value: animRightArchHeight, unit: "mm", format: "%.1f")
                        MetricCounterRow(label: "AHI", value: animRightAHI, unit: "", format: "%.2f")
                        MetricCounterRow(label: "CSI", value: animRightCSI, unit: "%", format: "%.0f")
                    }
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 36)

                // Analyzing text
                HStack(spacing: 2) {
                    Text("Core ML 분석 중")
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundColor(Color(hex: "#1C2B3A").opacity(0.65))
                    Text(String(repeating: ".", count: dotCount))
                        .font(.system(size: 16, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(hex: "#4A90D9"))
                        .frame(width: 24, alignment: .leading)
                        .animation(nil, value: dotCount)
                }

                Spacer()
            }
            .padding(.horizontal, 16)
        }
        .onAppear { startAnimations() }
        .onReceive(dotTimer) { _ in
            dotCount = (dotCount % 3) + 1
        }
    }

    // MARK: - Animation

    private func startAnimations() {
        // Particle fade-in
        withAnimation(.easeIn(duration: 0.6)) {
            particleOpacity = 1
        }

        // Continuous rotation
        withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) {
            rotationAngle = 360
        }

        let left = bilateralResult.left
        let right = bilateralResult.right

        // Left foot counting animations
        withAnimation(.easeOut(duration: animationDuration)) {
            animLeftArchHeight = Double(left.archHeight)
        }
        withAnimation(.easeOut(duration: animationDuration).delay(0.1)) {
            animLeftAHI = Double(left.archHeightIndex)
        }
        withAnimation(.easeOut(duration: animationDuration).delay(0.2)) {
            animLeftCSI = Double(left.chippauxIndex)
        }

        // Right foot counting animations
        withAnimation(.easeOut(duration: animationDuration)) {
            animRightArchHeight = Double(right.archHeight)
        }
        withAnimation(.easeOut(duration: animationDuration).delay(0.1)) {
            animRightAHI = Double(right.archHeightIndex)
        }
        withAnimation(.easeOut(duration: animationDuration).delay(0.2)) {
            animRightCSI = Double(right.chippauxIndex)
        }

        // Auto-transition after analysis completes
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
            onComplete()
        }
    }
}

// MARK: - Foot Side Badge

private struct FootSideBadge: View {
    let side: FootSide

    var body: some View {
        Text(side.rawValue)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(Color(hex: "#4A90D9"))
            .cornerRadius(12)
    }
}

// MARK: - Bilateral Foot Rotation View

private struct BilateralFootRotationView: View {
    var rotation: Double
    var particleOpacity: Double

    var body: some View {
        HStack(spacing: 24) {
            SingleFootRotation(rotation: rotation, particleOpacity: particleOpacity, mirrored: false)
                .frame(width: 160, height: 200)
            SingleFootRotation(rotation: rotation, particleOpacity: particleOpacity, mirrored: true)
                .frame(width: 160, height: 200)
        }
    }
}

private struct SingleFootRotation: View {
    var rotation: Double
    var particleOpacity: Double
    var mirrored: Bool

    var body: some View {
        ZStack {
            // Background glow
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#4A90D9").opacity(0.12), .clear],
                        center: .center,
                        startRadius: 5,
                        endRadius: 60
                    )
                )
                .frame(width: 140, height: 70)
                .offset(y: 50)

            // Rotating foot mesh silhouette
            FootMeshShape()
                .fill(Color(hex: "#4A90D9").opacity(0.15))
                .overlay(
                    FootMeshShape()
                        .stroke(Color(hex: "#4A90D9").opacity(0.5), lineWidth: 1.5)
                )
                .frame(width: 120, height: 100)
                .scaleEffect(x: mirrored ? -1 : 1, y: 1)
                .rotation3DEffect(.degrees(rotation * 0.3), axis: (x: 0, y: 1, z: 0))
                .rotation3DEffect(.degrees(-18), axis: (x: 1, y: 0, z: 0))

            // Point cloud particles
            ParticleCloud(opacity: particleOpacity)
                .frame(width: 130, height: 110)
        }
    }
}

private struct FootMeshShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        path.move(to: CGPoint(x: w * 0.1, y: h * 0.65))
        path.addCurve(
            to: CGPoint(x: w * 0.9, y: h * 0.55),
            control1: CGPoint(x: w * 0.2, y: h * 0.28),
            control2: CGPoint(x: w * 0.72, y: h * 0.22)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.1, y: h * 0.65),
            control1: CGPoint(x: w * 0.75, y: h * 0.82),
            control2: CGPoint(x: w * 0.22, y: h * 0.88)
        )
        path.closeSubpath()

        // Interior mesh lines (horizontal)
        for i in 1...4 {
            let y = h * (0.3 + Double(i) * 0.08)
            path.move(to: CGPoint(x: w * 0.15, y: y))
            path.addLine(to: CGPoint(x: w * 0.85, y: y * 0.95))
        }
        return path
    }
}

private struct Particle: Identifiable {
    let id: Int
    let x: CGFloat
    let y: CGFloat
    let size: CGFloat
}

private let cloudParticles: [Particle] = [
    Particle(id: 0,  x: 0.25, y: 0.35, size: 4),
    Particle(id: 1,  x: 0.45, y: 0.28, size: 5),
    Particle(id: 2,  x: 0.65, y: 0.33, size: 4),
    Particle(id: 3,  x: 0.80, y: 0.42, size: 3),
    Particle(id: 4,  x: 0.18, y: 0.55, size: 3),
    Particle(id: 5,  x: 0.38, y: 0.48, size: 5),
    Particle(id: 6,  x: 0.58, y: 0.52, size: 4),
    Particle(id: 7,  x: 0.72, y: 0.58, size: 4),
    Particle(id: 8,  x: 0.30, y: 0.68, size: 3),
    Particle(id: 9,  x: 0.52, y: 0.65, size: 5),
    Particle(id: 10, x: 0.70, y: 0.70, size: 3),
    Particle(id: 11, x: 0.42, y: 0.78, size: 4),
]

private struct ParticleDot: View {
    let particle: Particle
    let opacity: Double
    let geoWidth: CGFloat
    let geoHeight: CGFloat

    var body: some View {
        let dotOpacity = opacity * (0.6 + Double(particle.id % 3) * 0.13)
        let duration = 1.2 + Double(particle.id % 4) * 0.2
        let anim = Animation.easeInOut(duration: duration)
            .repeatForever(autoreverses: true)
            .delay(Double(particle.id) * 0.1)
        return Circle()
            .fill(Color(hex: "#4A90D9"))
            .frame(width: particle.size, height: particle.size)
            .position(x: geoWidth * particle.x, y: geoHeight * particle.y)
            .opacity(dotOpacity)
            .animation(anim, value: opacity)
    }
}

private struct ParticleCloud: View {
    var opacity: Double

    var body: some View {
        GeometryReader { geo in
            ForEach(cloudParticles) { p in
                ParticleDot(
                    particle: p,
                    opacity: opacity,
                    geoWidth: geo.size.width,
                    geoHeight: geo.size.height
                )
            }
        }
    }
}

// MARK: - Metric Counter Row

private struct MetricCounterRow: View {
    let label: String
    let value: Double
    let unit: String
    let format: String

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            Text(label + ":")
                .font(.system(size: 13, weight: .regular, design: .monospaced))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.55))
                .frame(width: 110, alignment: .leading)

            Text(String(format: format, value) + (unit.isEmpty ? "" : " " + unit))
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(Color(hex: "#4A90D9"))
                .frame(width: 80, alignment: .trailing)
                .contentTransition(.numericText(value: value))
                .animation(.easeOut(duration: 0.1), value: value)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.white)
        .cornerRadius(8)
        .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
}
