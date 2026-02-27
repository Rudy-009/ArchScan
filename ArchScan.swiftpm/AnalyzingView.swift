import SwiftUI

struct AnalyzingView: View {
    let bilateralResult: BilateralResult
    var onComplete: () -> Void

    @State private var dotCount = 1
    private let dotTimer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(spacing: 20) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: AppColor.primary))
                    .scaleEffect(2.0)

                HStack(spacing: 2) {
                    Text("Analyzing")
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundColor(AppColor.text.opacity(0.65))
                    Text(String(repeating: ".", count: dotCount))
                        .font(.system(size: 16, weight: .medium, design: .monospaced))
                        .foregroundColor(AppColor.primary)
                        .frame(width: 24, alignment: .leading)
                        .animation(nil, value: dotCount)
                }
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                onComplete()
            }
        }
        .onReceive(dotTimer) { _ in
            dotCount = (dotCount % 3) + 1
        }
    }
}
