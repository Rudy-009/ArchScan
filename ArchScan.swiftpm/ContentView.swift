import SwiftUI

// MARK: - App Scene Enum

enum AppScene: Equatable {
    case scanningLeft
    case previewLeft
    case scanningRight
    case previewRight
    case analyzing
    case result
}

// MARK: - Content View (Scene Router)

struct ContentView: View {

    @State private var currentScene: AppScene = .scanningLeft
    @State private var leftMeasurement: FootMeasurement?
    @State private var rightMeasurement: FootMeasurement?
    @State private var bilateralResult: BilateralResult?

    var body: some View {
        ZStack {
            switch currentScene {
            case .scanningLeft:
                ScanView(
                    footSide: .left,
                    onScanComplete: { scanned in
                        self.leftMeasurement = scanned
                        navigate(to: .previewLeft)
                    },
                    onCancel: nil
                )
                .transition(.asymmetric(
                    insertion: .opacity,
                    removal: .opacity
                ))

            case .previewLeft:
                if let left = leftMeasurement {
                    ScanResultView(
                        measurement: left,
                        footSide: .left,
                        onRescan: {
                            self.leftMeasurement = nil
                            navigate(to: .scanningLeft)
                        },
                        onContinue: {
                            navigate(to: .scanningRight)
                        }
                    )
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .opacity
                    ))
                }

            case .scanningRight:
                ScanView(
                    footSide: .right,
                    onScanComplete: { scanned in
                        self.rightMeasurement = scanned
                        navigate(to: .previewRight)
                    },
                    onCancel: {
                        navigate(to: .scanningLeft)
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .opacity
                ))

            case .previewRight:
                if let right = rightMeasurement {
                    ScanResultView(
                        measurement: right,
                        footSide: .right,
                        onRescan: {
                            self.rightMeasurement = nil
                            navigate(to: .scanningRight)
                        },
                        onContinue: {
                            if let left = leftMeasurement {
                                self.bilateralResult = FlatFootClassifier.classifyBilateral(
                                    left: left,
                                    right: right
                                )
                            }
                            navigate(to: .analyzing)
                        }
                    )
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .opacity
                    ))
                }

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
                            resetAndNavigate(to: .scanningLeft)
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

#Preview {
    ContentView()
}
