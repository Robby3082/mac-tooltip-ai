import SwiftUI

struct OnboardingView: View {
    @ObservedObject var appState: AppState
    weak var window: NSWindow?

    @State private var currentStep = 0
    @State private var apiKeyInput = ""
    @State private var accessibilityGranted = false
    @State private var checkTimer: Timer?

    var body: some View {
        VStack(spacing: 0) {
            // Progress dots
            HStack(spacing: 8) {
                ForEach(0..<4) { step in
                    Circle()
                        .fill(step <= currentStep ? Color.accentColor : Color.primary.opacity(0.15))
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.top, 20)

            Spacer()

            Group {
                switch currentStep {
                case 0: welcomeStep
                case 1: apiKeyStep
                case 2: accessibilityStep
                case 3: doneStep
                default: EmptyView()
                }
            }
            .frame(maxWidth: .infinity)

            Spacer()
        }
        .padding(32)
        .frame(width: 520, height: 480)
    }

    // MARK: - Step 1: Welcome

    private var welcomeStep: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.cursor")
                .font(.system(size: 48))
                .foregroundStyle(.blue)

            Text("AI Text Helper")
                .font(.system(size: 24, weight: .bold))

            Text("Highlight any text on your Mac, press a shortcut,\nand get instant AI-powered actions.")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            Button("Get Started") {
                withAnimation { currentStep = 1 }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 8)
        }
    }

    // MARK: - Step 2: API Key

    private var apiKeyStep: some View {
        VStack(spacing: 16) {
            Image(systemName: "key.fill")
                .font(.system(size: 36))
                .foregroundStyle(.orange)

            Text("Enter Your API Key")
                .font(.system(size: 20, weight: .bold))

            Text("You need an OpenAI API key to use AI Text Helper.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 8) {
                SecureField("sk-...", text: $apiKeyInput)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 360)

                Link("Get an API key from platform.openai.com",
                     destination: URL(string: "https://platform.openai.com/api-keys")!)
                    .font(.caption)
            }

            HStack(spacing: 12) {
                Button("Skip for Now") {
                    withAnimation { currentStep = 2 }
                }
                .buttonStyle(.bordered)

                Button("Continue") {
                    if !apiKeyInput.isEmpty {
                        appState.apiKey = apiKeyInput
                    }
                    withAnimation { currentStep = 2 }
                }
                .buttonStyle(.borderedProminent)
                .disabled(apiKeyInput.isEmpty)
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Step 3: Accessibility

    private var accessibilityStep: some View {
        VStack(spacing: 16) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 36))
                .foregroundStyle(.green)

            Text("Accessibility Permission")
                .font(.system(size: 20, weight: .bold))

            Text("AI Text Helper needs Accessibility access to read your\nselected text and paste results back.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            if accessibilityGranted {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Permission granted!")
                        .foregroundStyle(.green)
                        .font(.system(size: 13, weight: .medium))
                }
                .padding(.top, 4)
            }

            HStack(spacing: 12) {
                if !accessibilityGranted {
                    Button("Open System Settings") {
                        AccessibilityHelper.openAccessibilitySettings()
                        startPollingAccessibility()
                    }
                    .buttonStyle(.borderedProminent)
                }

                if accessibilityGranted {
                    Button("Continue") {
                        checkTimer?.invalidate()
                        withAnimation { currentStep = 3 }
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button("Skip for Now") {
                        checkTimer?.invalidate()
                        withAnimation { currentStep = 3 }
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(.top, 4)
        }
        .onAppear {
            accessibilityGranted = AccessibilityHelper.checkAccessibility()
        }
        .onDisappear {
            checkTimer?.invalidate()
        }
    }

    // MARK: - Step 4: Done

    private var doneStep: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)

            Text("You're All Set!")
                .font(.system(size: 24, weight: .bold))

            VStack(spacing: 8) {
                Text("Highlight any text and press")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)

                Text("\u{2318}\u{21E7}E")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                Text("to get started.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }

            Button("Done") {
                appState.hasCompletedOnboarding = true
                window?.close()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 8)
        }
    }

    // MARK: - Helpers

    private func startPollingAccessibility() {
        checkTimer?.invalidate()
        checkTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if AccessibilityHelper.checkAccessibility() {
                accessibilityGranted = true
                checkTimer?.invalidate()
            }
        }
    }
}
