import SwiftUI

struct AnalyzingView: View {
    let bilateralResult: BilateralResult
    var onComplete: () -> Void

    @State private var rotationAngle: Double = 0
    @State private var progress: Double = 0
    @State private var dotCount = 1

    private let dotTimer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(spacing: 36) {
                Spacer()

                // Spinning ring
                ZStack {
                    Circle()
                        .stroke(AppColor.primary.opacity(0.15), lineWidth: 6)
                        .frame(width: 100, height: 100)

                    Circle()
                        .trim(from: 0, to: 0.3)
                        .stroke(
                            AppColor.primary,
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .frame(width: 100, height: 100)
                        .rotationEffect(.degrees(rotationAngle))

                    Image(systemName: "foot.2")
                        .font(.system(size: 32))
                        .foregroundColor(AppColor.primary)
                }

                VStack(spacing: 8) {
                    HStack(spacing: 2) {
                        Text("Analyzing")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(AppColor.text)
                        Text(String(repeating: ".", count: dotCount))
                            .font(.system(size: 20, weight: .semibold, design: .monospaced))
                            .foregroundColor(AppColor.primary)
                            .frame(width: 30, alignment: .leading)
                            .animation(nil, value: dotCount)
                    }

                    Text("Processing scan data for both feet")
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .foregroundColor(AppColor.text.opacity(0.5))
                }

                // Progress bar
                VStack(spacing: 8) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(AppColor.primary.opacity(0.12))

                            RoundedRectangle(cornerRadius: 4)
                                .fill(AppColor.primary)
                                .frame(width: geo.size.width * CGFloat(progress))
                        }
                    }
                    .frame(height: 6)
                    .padding(.horizontal, 60)

                    Text("\(Int(progress * 100))%")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundColor(AppColor.text.opacity(0.4))
                }

                Spacer()
            }
        }
        .onAppear { startAnimations() }
        .onReceive(dotTimer) { _ in
            dotCount = (dotCount % 3) + 1
        }
    }

    private func startAnimations() {
        // Spinning ring
        withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
            rotationAngle = 360
        }

        // Progress bar
        withAnimation(.easeInOut(duration: 2.8)) {
            progress = 1.0
        }

        // Complete after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            onComplete()
        }
    }
}

#Preview {
    AnalyzingView(bilateralResult: .sample, onComplete: {})
}
