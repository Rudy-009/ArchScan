import SwiftUI

// MARK: - App Scene Enum

enum AppScene: Equatable {
    case guide             // 측정 가이드
    case scanningLeft      // 왼발 스캔
    case scanningRight     // 오른발 스캔
    case analyzing
    case result
}

// MARK: - Content View (Scene Router)

struct ContentView: View {

    @State private var currentScene: AppScene = .guide
    @State private var leftMeasurement: FootMeasurement?
    @State private var rightMeasurement: FootMeasurement?
    @State private var bilateralResult: BilateralResult?

    var body: some View {
        ZStack {
            switch currentScene {
            case .guide:
                ScanGuideView(onStart: {
                    navigate(to: .scanningLeft)
                })
                .transition(.asymmetric(
                    insertion: .opacity,
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))

            case .scanningLeft:
                ScanView(
                    footSide: .left,
                    onScanComplete: { scanned in
                        self.leftMeasurement = scanned
                        navigate(to: .scanningRight)
                    },
                    onCancel: nil
                )
                .transition(.asymmetric(
                    insertion: .opacity,
                    removal: .opacity
                ))

            case .scanningRight:
                ScanView(
                    footSide: .right,
                    onScanComplete: { scanned in
                        self.rightMeasurement = scanned
                        if let left = leftMeasurement {
                            self.bilateralResult = FlatFootClassifier.classifyBilateral(
                                left: left,
                                right: scanned
                            )
                        }
                        navigate(to: .analyzing)
                    },
                    onCancel: {
                        navigate(to: .scanningLeft)
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .opacity
                ))

            case .analyzing:
                if let result = bilateralResult {
                    AnalyzingView(bilateralResult: result, onComplete: {
                        navigate(to: .result)
                    })
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                }

            case .result:
                if let result = bilateralResult {
                    ResultView(
                        bilateralResult: result,
                        onRescan: {
                            resetAndNavigate(to: .guide)
                        }
                    )
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .opacity
                    ))
                }
            }
        }
        .animation(.easeInOut(duration: 0.35), value: currentScene)
    }

    // MARK: - Navigation Helpers

    private func navigate(to scene: AppScene) {
        withAnimation(.easeInOut(duration: 0.35)) {
            currentScene = scene
        }
    }

    private func resetAndNavigate(to scene: AppScene) {
        withAnimation(.easeInOut(duration: 0.35)) {
            leftMeasurement = nil
            rightMeasurement = nil
            bilateralResult = nil
            currentScene = scene
        }
    }
}

// MARK: - Preview

#Preview {
    ContentView()
}
