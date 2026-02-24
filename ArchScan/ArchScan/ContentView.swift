import SwiftUI

// MARK: - App Scene Enum

enum AppScene: Equatable {
    case onboarding
    case scanning
    case analyzing
    case result
    case report
}

// MARK: - Content View (Scene Router)

struct ContentView: View {

    @State private var currentScene: AppScene = .onboarding
    @State private var measurement: FootMeasurement?
    @State private var flatFootLevel: FlatFootLevel = .normal

    var body: some View {
        ZStack {
            switch currentScene {
            case .onboarding:
                OnboardingView(onStart: {
                    navigate(to: .scanning)
                })
                .transition(.asymmetric(
                    insertion: .opacity,
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))

            case .scanning:
                ScanView(
                    onScanComplete: { scanned in
                        self.measurement = scanned
                        self.flatFootLevel = FlatFootClassifier.classify(scanned)
                        navigate(to: .analyzing)
                    },
                    onCancel: {
                        navigate(to: .onboarding)
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .opacity
                ))

            case .analyzing:
                if let m = measurement {
                    AnalyzingView(measurement: m, onComplete: {
                        navigate(to: .result)
                    })
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                }

            case .result:
                if let m = measurement {
                    ResultView(
                        measurement: m,
                        level: flatFootLevel,
                        onShowReport: {
                            navigate(to: .report)
                        },
                        onRescan: {
                            resetAndNavigate(to: .onboarding)
                        }
                    )
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                }

            case .report:
                if let m = measurement {
                    ReportView(
                        measurement: m,
                        level: flatFootLevel,
                        onRescan: {
                            resetAndNavigate(to: .onboarding)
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
            measurement = nil
            flatFootLevel = .normal
            currentScene = scene
        }
    }
}

// MARK: - Preview

#Preview {
    ContentView()
        .frame(width: 1024, height: 1366)
}
