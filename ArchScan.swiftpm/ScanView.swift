import SwiftUI
import ARKit
import RealityKit

// MARK: - ARView Representable

#if !targetEnvironment(simulator)
struct ARScanView: UIViewRepresentable {
    let session: ARSession

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        arView.session = session
        arView.renderOptions = [.disableDepthOfField, .disableMotionBlur]
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}
#endif

// MARK: - ScanView

struct ScanView: View {

    // MARK: - Dependencies

    let footSide: FootSide

    @StateObject private var scanner = LiDARScanner()

    var onScanComplete: (FootMeasurement) -> Void
    var onCancel: (() -> Void)?

    // MARK: - Private State

    @State private var showParticles    = false
    @State private var particleOpacity  = 0.0
    @State private var pulseScale: CGFloat = 1.0

    // MARK: - Body

    var body: some View {
        ZStack {
            #if targetEnvironment(simulator)
            // Show a placeholder background in simulator
            Color.black.ignoresSafeArea()
            VStack {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 80))
                    .foregroundColor(.white.opacity(0.3))
                Text("Simulator Mode")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.5))
            }
            #else
            if LiDARScanner.isSupported {
                ARScanView(session: scanner.session)
                    .ignoresSafeArea()
            } else {
                unsupportedView
            }
            #endif

            if case .scanning = scanner.scanState {
                scanOverlay
            }

            if case .completed = scanner.scanState {
                completionFlash
            }

            if case .failed(let msg) = scanner.scanState {
                failureBanner(message: msg)
            }
        }
        .onAppear {
            scanner.startSession()
        }
        .onDisappear {
            scanner.pauseSession()
        }
        .onChange(of: scanner.scanState) { _, newState in
            if case .completed(let measurement) = newState {
                var result = measurement
                result.side = footSide
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    onScanComplete(result)
                }
            }
        }
    }

    // MARK: - Scan Overlay

    private var scanOverlay: some View {
        ZStack {
            // Top-down foot guide
            TopDownFootGuideShape()
                .stroke(
                    style: StrokeStyle(lineWidth: 2.5, dash: [10, 6])
                )
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 200, height: 340)
                .shadow(color: .white.opacity(0.4), radius: 8)
                .scaleEffect(x: footSide == .right ? -1 : 1, y: 1)
                .scaleEffect(pulseScale)
                .animation(
                    .easeInOut(duration: 1.2).repeatForever(autoreverses: true),
                    value: pulseScale
                )
                .onAppear { pulseScale = 1.03 }

            if showParticles {
                PointCloudOverlay(confidence: scanner.confidence)
                    .frame(width: 200, height: 340)
                    .opacity(particleOpacity)
            }

            VStack {
                // Top bar: cancel + badge + point count
                HStack {
                    if let cancel = onCancel {
                        Button(action: cancel) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.white.opacity(0.8))
                                .padding(20)
                        }
                    }
                    Spacer()

                    Text(footSide == .left ? "Scanning Left Foot" : "Scanning Right Foot")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(AppColor.primary.opacity(0.85))
                        .cornerRadius(20)
                        .padding(.trailing, 20)
                        .padding(.top, 12)
                }

                Spacer()

                // Bottom area: progress ring, point count, instruction, complete button
                VStack(spacing: 16) {
                    // Circular progress ring
                    CircularProgressRing(
                        elapsed: scanner.elapsedTime,
                        maxTime: 45.0
                    )
                    .frame(width: 80, height: 80)

                    // Real-time point count
                    HStack(spacing: 6) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.primary)
                        Text("\(scanner.pointCount) points")
                            .font(.system(size: 14, weight: .medium, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.5))
                    .cornerRadius(12)

                    // Instruction text
                    Text(instructionText)
                        .font(.system(.body, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(0.6), radius: 4, x: 0, y: 2)
                        .padding(.horizontal, 32)

                    // Complete button (appears after 15 seconds with enough points)
                    if scanner.canComplete {
                        Button(action: {
                            scanner.completeScan()
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18))
                                Text("Complete Scan")
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 14)
                            .background(AppColor.normal)
                            .cornerRadius(24)
                            .shadow(color: AppColor.normal.opacity(0.5), radius: 8, x: 0, y: 4)
                        }
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.bottom, 48)
                .animation(.easeInOut(duration: 0.3), value: scanner.canComplete)
            }
        }
        .onChange(of: scanner.confidence) { _, newValue in
            if newValue > 0.05 && !showParticles {
                showParticles = true
                withAnimation(.easeIn(duration: 0.4)) {
                    particleOpacity = 1.0
                }
            }
        }
    }

    // MARK: - Instruction Text (time-based)

    private var instructionText: String {
        let sideText = footSide == .left ? "left foot" : "right foot"
        let elapsed = scanner.elapsedTime

        if elapsed < 5 {
            return "Hold your iPad flat, about 30cm\nabove your \(sideText)"
        } else if elapsed < 15 {
            return "Keep steady, building 3D model..."
        } else if elapsed < 30 {
            return "Looking good! Tap complete\nor keep scanning for more detail"
        } else {
            return "Almost done..."
        }
    }

    // MARK: - Completion Flash

    private var completionFlash: some View {
        ZStack {
            Color.white.opacity(0.15)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(AppColor.normal)
                Text(footSide == .left ? "Left Foot Scan Complete!" : "Right Foot Scan Complete!")
                    .font(.system(.title2, design: .rounded).bold())
                    .foregroundColor(.white)
            }
        }
    }

    // MARK: - Failure Banner

    private func failureBanner(message: String) -> some View {
        VStack {
            Spacer()
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.yellow)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Scan Failed")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text(message)
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                }
                Spacer()
                Button("Retry") {
                    scanner.resetScan()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColor.primary)
            }
            .padding()
            .background(Color.black.opacity(0.75))
            .cornerRadius(16)
            .padding()
        }
    }

    // MARK: - Unsupported View

    private var unsupportedView: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()
            VStack(spacing: 24) {
                Image(systemName: "ipad.and.iphone.slash")
                    .font(.system(size: 64))
                    .foregroundColor(AppColor.primary.opacity(0.6))
                Text("LiDAR Sensor Required")
                    .font(.system(.title2, design: .rounded).bold())
                    .foregroundColor(AppColor.text)
                Text("This feature requires an iPad Pro\n(2020 or later) with a LiDAR sensor.")
                    .font(.body)
                    .foregroundColor(AppColor.text.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
    }
}

// MARK: - TopDownFootGuideShape (plantar view from above)

private struct TopDownFootGuideShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        // Heel (bottom)
        path.move(to: CGPoint(x: w * 0.35, y: h * 0.98))
        path.addQuadCurve(
            to: CGPoint(x: w * 0.65, y: h * 0.98),
            control: CGPoint(x: w * 0.50, y: h * 1.04)
        )

        // Right side up to ball
        path.addCurve(
            to: CGPoint(x: w * 0.78, y: h * 0.35),
            control1: CGPoint(x: w * 0.75, y: h * 0.78),
            control2: CGPoint(x: w * 0.80, y: h * 0.55)
        )

        // Toes: 5 toes across top
        let toeBases: [CGFloat] = [0.78, 0.68, 0.56, 0.44, 0.32]
        let toeTips:  [CGFloat] = [0.12, 0.06, 0.03, 0.05, 0.10]
        let toeWidths: [CGFloat] = [0.09, 0.09, 0.10, 0.09, 0.09]

        for i in 0..<5 {
            let baseX = w * toeBases[i]
            let baseY = h * 0.35
            let tipY  = h * toeTips[i]
            let tw    = w * toeWidths[i] * 0.5

            path.addCurve(
                to: CGPoint(x: baseX - toeWidths[i] * w, y: baseY),
                control1: CGPoint(x: baseX + tw, y: tipY),
                control2: CGPoint(x: baseX - toeWidths[i] * w + tw, y: tipY)
            )
        }

        // Left side - arch indentation
        path.addCurve(
            to: CGPoint(x: w * 0.35, y: h * 0.98),
            control1: CGPoint(x: w * 0.18, y: h * 0.55),
            control2: CGPoint(x: w * 0.25, y: h * 0.80)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Circular Progress Ring

private struct CircularProgressRing: View {
    let elapsed: TimeInterval
    let maxTime: TimeInterval

    private var progress: Double {
        min(elapsed / maxTime, 1.0)
    }

    private var timeText: String {
        let remaining = max(Int(maxTime - elapsed), 0)
        return "\(remaining)s"
    }

    var body: some View {
        ZStack {
            // Background ring
            Circle()
                .stroke(Color.white.opacity(0.2), lineWidth: 6)

            // Progress ring
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [AppColor.primary, AppColor.normal],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.5), value: progress)

            // Time text
            Text(timeText)
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
        }
    }
}

// MARK: - ConfidenceGaugeView

private struct ConfidenceGaugeView: View {
    let confidence: Float

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.3))

                RoundedRectangle(cornerRadius: 4)
                    .fill(gaugeColor)
                    .frame(width: geo.size.width * CGFloat(confidence))
                    .animation(.easeInOut(duration: 0.3), value: confidence)
            }
        }
    }

    private var gaugeColor: Color {
        if confidence < 0.4 { return AppColor.severe }
        if confidence < 0.7 { return AppColor.mild }
        return AppColor.normal
    }
}

// MARK: - PointCloudOverlay

private struct PointCloudOverlay: View {
    let confidence: Float
    @State private var phase: CGFloat = 0

    var body: some View {
        Canvas { context, size in
            let dotCount = Int(Float(120) * confidence)
            let seed: UInt64 = 42
            var rng = SeededRNG(seed: seed)

            for _ in 0..<dotCount {
                let x = CGFloat(rng.nextFloat()) * size.width
                let y = CGFloat(rng.nextFloat()) * size.height
                let r = CGFloat.random(in: 1.5...3.5)
                let alpha = CGFloat.random(in: 0.4...0.9)
                context.fill(
                    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                    with: .color(AppColor.primary.opacity(alpha))
                )
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                phase = 1
            }
        }
    }
}

// MARK: - SeededRNG

private struct SeededRNG {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func nextFloat() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Float(state >> 33) / Float(1 << 31)
    }
}
