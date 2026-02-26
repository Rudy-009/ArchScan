import SwiftUI
import ARKit
import RealityKit

// MARK: - ARView Representable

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
            if LiDARScanner.isSupported {
                ARScanView(session: scanner.session)
                    .ignoresSafeArea()
            } else {
                unsupportedView
            }
            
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
            FootGuideShape()
                .stroke(
                    style: StrokeStyle(lineWidth: 2.5, dash: [10, 6])
                )
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 220, height: 380)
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
                    .frame(width: 220, height: 380)
                    .opacity(particleOpacity)
            }
            
            VStack {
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
                
                VStack(spacing: 16) {
                    ConfidenceGaugeView(confidence: scanner.confidence)
                        .frame(width: 280, height: 8)
                    
                    Text(instructionText)
                        .font(.system(.body, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(0.6), radius: 4, x: 0, y: 2)
                        .padding(.horizontal, 32)
                        .padding(.bottom, 48)
                }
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
    
    // MARK: - Instruction Text
    
    private var instructionText: String {
        let sideText = footSide == .left ? "left foot" : "right foot"
        let conf = scanner.confidence
        if conf < 0.1 {
            return "Hold your iPad about 30cm above\nyour \(sideText), facing straight down"
        } else if conf < 0.5 {
            return "Align your \(sideText) within the guide"
        } else if conf < 0.9 {
            return "Hold still for a moment"
        } else {
            return "Completing scan..."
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

// MARK: - FootGuideShape

private struct FootGuideShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        
        path.move(to: CGPoint(x: w * 0.25, y: h))
        path.addQuadCurve(
            to: CGPoint(x: w * 0.75, y: h),
            control: CGPoint(x: w * 0.5, y: h * 1.08)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.85, y: h * 0.30),
            control1: CGPoint(x: w * 0.92, y: h * 0.78),
            control2: CGPoint(x: w * 0.90, y: h * 0.52)
        )
        let toeBases: [CGFloat] = [0.85, 0.73, 0.60, 0.48, 0.32]
        let toeTips:  [CGFloat] = [0.10, 0.05, 0.02, 0.04, 0.08]
        let toeWidths: [CGFloat] = [0.10, 0.11, 0.12, 0.12, 0.11]
        for i in 0..<5 {
            let baseX = w * toeBases[i]
            let baseY = h * 0.30
            let tipY  = h * toeTips[i]
            let tw    = w * toeWidths[i] * 0.5
            path.addCurve(
                to: CGPoint(x: baseX - toeWidths[i] * w, y: baseY),
                control1: CGPoint(x: baseX + tw, y: tipY),
                control2: CGPoint(x: baseX - toeWidths[i] * w + tw, y: tipY)
            )
        }
        path.addCurve(
            to: CGPoint(x: w * 0.25, y: h),
            control1: CGPoint(x: w * 0.15, y: h * 0.55),
            control2: CGPoint(x: w * 0.18, y: h * 0.78)
        )
        path.closeSubpath()
        return path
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
                    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r*2, height: r*2)),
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
