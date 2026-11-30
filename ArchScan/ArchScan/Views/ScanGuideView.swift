import SwiftUI

/// 스캔 시작 전 측정 방법을 안내하는 가이드 뷰
struct ScanGuideView: View {

    var onStart: () -> Void

    @State private var currentStep: Int = 0
    @State private var appeared = false

    private let steps: [GuideStep] = [
        GuideStep(
            icon: "figure.stand",
            title: "평평한 바닥에 서세요",
            description: "맨발로 딱딱하고 평평한 바닥 위에 서 주세요.\n카펫이나 매트 위는 피해 주세요.",
            tip: "체중을 양발에 고르게 분배해 주세요"
        ),
        GuideStep(
            icon: "ipad.landscape",
            title: "아이패드를 발 위에 위치",
            description: "아이패드를 발에서 약 30cm 높이에\n수평으로 들고 아래를 향하게 해 주세요.",
            tip: "LiDAR 센서가 후면 카메라 옆에 있습니다"
        ),
        GuideStep(
            icon: "viewfinder",
            title: "가이드라인에 발 맞추기",
            description: "화면의 발 모양 가이드라인 안에\n발이 들어오도록 위치를 조절하세요.",
            tip: "왼발 → 오른발 순서로 측정합니다"
        ),
        GuideStep(
            icon: "hand.raised.slash",
            title: "움직이지 마세요",
            description: "스캔 중에는 발과 아이패드를 고정해 주세요.\n약 3초면 자동으로 완료됩니다.",
            tip: "신뢰도 게이지가 90% 이상이면 완료!"
        )
    ]

    var body: some View {
        ZStack {
            // Background
            Color(hex: "#F8F9FB").ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                headerSection
                    .padding(.top, 60)

                Spacer()

                // Step content
                stepContent
                    .padding(.horizontal, 32)

                Spacer()

                // Step indicators
                stepIndicators
                    .padding(.bottom, 24)

                // Navigation buttons
                navigationButtons
                    .padding(.horizontal, 40)
                    .padding(.bottom, 50)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                appeared = true
            }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 40))
                .foregroundColor(Color(hex: "#4A90D9"))
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : -10)

            Text("측정 가이드")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(Color(hex: "#1C2B3A"))

            Text("정확한 결과를 위해 아래 안내를 따라 주세요")
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.55))
        }
    }

    // MARK: - Step Content

    private var stepContent: some View {
        let step = steps[currentStep]

        return VStack(spacing: 24) {
            // Icon circle
            ZStack {
                Circle()
                    .fill(Color(hex: "#4A90D9").opacity(0.1))
                    .frame(width: 120, height: 120)

                Circle()
                    .fill(Color(hex: "#4A90D9").opacity(0.05))
                    .frame(width: 160, height: 160)

                Image(systemName: step.icon)
                    .font(.system(size: 48))
                    .foregroundColor(Color(hex: "#4A90D9"))
            }
            .scaleEffect(appeared ? 1 : 0.8)

            // Title
            Text(step.title)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(Color(hex: "#1C2B3A"))
                .multilineTextAlignment(.center)

            // Description
            Text(step.description)
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(Color(hex: "#1C2B3A").opacity(0.7))
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            // Tip box
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: "#F5A623"))
                Text(step.tip)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color(hex: "#1C2B3A").opacity(0.6))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: "#FFF8EC"))
            .cornerRadius(10)
        }
        .id(currentStep) // Force view identity change for animation
        .transition(.asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        ))
        .animation(.easeInOut(duration: 0.3), value: currentStep)
    }

    // MARK: - Step Indicators

    private var stepIndicators: some View {
        HStack(spacing: 8) {
            ForEach(0..<steps.count, id: \.self) { index in
                Capsule()
                    .fill(index == currentStep
                          ? Color(hex: "#4A90D9")
                          : Color(hex: "#4A90D9").opacity(0.2))
                    .frame(width: index == currentStep ? 24 : 8, height: 8)
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: currentStep)
            }
        }
    }

    // MARK: - Navigation Buttons

    private var navigationButtons: some View {
        HStack(spacing: 16) {
            // Back button (hidden on first step)
            if currentStep > 0 {
                Button(action: {
                    withAnimation {
                        currentStep -= 1
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .semibold))
                        Text("이전")
                            .font(.system(size: 16, weight: .medium, design: .rounded))
                    }
                    .foregroundColor(Color(hex: "#4A90D9"))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color(hex: "#4A90D9").opacity(0.1))
                    .cornerRadius(12)
                }
            }

            // Next / Start button
            Button(action: {
                if currentStep < steps.count - 1 {
                    withAnimation {
                        currentStep += 1
                    }
                } else {
                    onStart()
                }
            }) {
                HStack(spacing: 6) {
                    Text(currentStep < steps.count - 1 ? "다음" : "측정 시작")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                    Image(systemName: currentStep < steps.count - 1 ? "chevron.right" : "arrow.right")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color(hex: "#4A90D9"))
                .cornerRadius(12)
                .shadow(color: Color(hex: "#4A90D9").opacity(0.3), radius: 8, x: 0, y: 4)
            }
        }
    }
}

// MARK: - Guide Step Model

private struct GuideStep {
    let icon: String
    let title: String
    let description: String
    let tip: String
}

// MARK: - Preview

#Preview {
    ScanGuideView(onStart: {})
}
