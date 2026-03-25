import SwiftUI

struct PopupView: View {
    @ObservedObject var appState: AppState
    @State private var customInput: String = ""
    @State private var isHoveringPreset: UUID?
    let originApp: NSRunningApplication?
    let onDismiss: () -> Void

    private var hasResult: Bool {
        !appState.resultText.isEmpty || appState.isStreaming || appState.errorMessage != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()

            if appState.showAPIKeyPrompt {
                apiKeyPromptView
            } else if appState.selectedText == nil {
                noTextView
            } else {
                mainContent
            }
        }
        .frame(width: hasResult ? 600 : 420)
        .animation(.easeOut(duration: 0.2), value: hasResult)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            Spacer()

            Button(action: openSettings) {
                Image(systemName: "gear")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 4)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .frame(height: 28)
    }

    // MARK: - No Text

    private var noTextView: some View {
        VStack(spacing: 8) {
            Image(systemName: "text.badge.xmark")
                .font(.system(size: 24))
                .foregroundStyle(.secondary)
            Text("Highlight some text first, then try again.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
    }

    // MARK: - API Key Prompt

    private var apiKeyPromptView: some View {
        VStack(spacing: 12) {
            Image(systemName: "key")
                .font(.system(size: 24))
                .foregroundStyle(.orange)
            Text("API Key Required")
                .font(.system(size: 13, weight: .semibold))
            Text("Set your OpenAI API key in Settings to get started.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Open Settings", action: openSettings)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(24)
    }

    // MARK: - Main Content

    private var mainContent: some View {
        VStack(spacing: 0) {
            if !hasResult {
                actionSection
            }

            if hasResult {
                resultSection
            }
        }
    }

    // MARK: - Actions

    private var writePresets: [Preset] {
        appState.presets.filter { $0.category == .write }
    }

    private var thinkPresets: [Preset] {
        appState.presets.filter { $0.category == .think }
    }

    private var actionSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if appState.textWasTruncated {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.orange)
                    Text("Text was truncated to 10,000 characters.")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }

            HStack(alignment: .top, spacing: 0) {
                // WRITE column
                VStack(alignment: .leading, spacing: 0) {
                    Text("WRITE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .padding(.bottom, 6)

                    ForEach(writePresets) { preset in
                        presetRow(preset)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()
                    .padding(.vertical, 8)

                // THINK column
                VStack(alignment: .leading, spacing: 0) {
                    Text("THINK")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .padding(.bottom, 6)

                    ForEach(thinkPresets) { preset in
                        presetRow(preset)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            customInputField
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
        }
    }

    private func presetRow(_ preset: Preset) -> some View {
        Button(action: { executePreset(preset) }) {
            HStack(spacing: 6) {
                Text(preset.emoji)
                    .font(.system(size: 12))
                Text(preset.label)
                    .font(.system(size: 11))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(isHoveringPreset == preset.id ? Color.primary.opacity(0.06) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHoveringPreset = hovering ? preset.id : nil
        }
    }

    private var customInputField: some View {
        HStack(spacing: 8) {
            TextField("Tell us to...", text: $customInput)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .onSubmit {
                    guard !customInput.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    executeCustom(customInput)
                }

            if !customInput.isEmpty {
                Button(action: {
                    executeCustom(customInput)
                }) {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Result

    private var resultSection: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let error = appState.errorMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            Text(error)
                                .font(.system(size: 12))
                                .foregroundStyle(.red)
                        }
                        .padding(12)
                    } else {
                        Text(markdownAttributedString(appState.resultText))
                            .font(.system(size: 12))
                            .lineSpacing(3)
                            .textSelection(.enabled)
                            .padding(12)

                        if appState.isStreaming {
                            HStack(spacing: 4) {
                                ProgressView()
                                    .controlSize(.mini)
                                Text("Generating...")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.bottom, 8)
                        }
                    }
                }
            }
            .frame(minHeight: 400, maxHeight: 700)
            .background(Color.primary.opacity(0.02))

            Divider()
            actionBar
        }
    }

    private var actionBar: some View {
        HStack(spacing: 8) {
            Button("Copy") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(appState.resultText, forType: .string)
                onDismiss()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(appState.resultText.isEmpty)

            Button("Replace") {
                let textService = TextCaptureService()
                textService.pasteText(appState.resultText, to: originApp)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    onDismiss()
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(appState.resultText.isEmpty || originApp == nil)

            Spacer()

            Button(action: {
                appState.clearResult()
                customInput = ""
            }) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11))
            }
            .buttonStyle(.plain)
            .help("Start over")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - Actions

    private func executePreset(_ preset: Preset) {
        guard let text = appState.selectedText else { return }
        appState.clearResult()
        appState.isStreaming = true

        let service = OpenAIAPIService(
            apiKey: appState.apiKey,
            model: appState.selectedModel,
            maxTokens: appState.maxTokens
        )
        appState.activeService = service

        service.onToken = { token in
            appState.resultText += token
        }
        service.onComplete = {
            appState.isStreaming = false
            appState.activeService = nil
        }
        service.onError = { error in
            appState.isStreaming = false
            appState.errorMessage = error.localizedDescription
            appState.activeService = nil
        }

        service.sendRequest(
            systemPrompt: preset.systemPrompt,
            userMessage: text,
            temperature: preset.temperature
        )
    }

    private func executeCustom(_ instruction: String) {
        guard let text = appState.selectedText else { return }
        appState.clearResult()
        appState.isStreaming = true

        let service = OpenAIAPIService(
            apiKey: appState.apiKey,
            model: appState.selectedModel,
            maxTokens: appState.maxTokens
        )
        appState.activeService = service

        service.onToken = { token in
            appState.resultText += token
        }
        service.onComplete = {
            appState.isStreaming = false
            appState.activeService = nil
        }
        service.onError = { error in
            appState.isStreaming = false
            appState.errorMessage = error.localizedDescription
            appState.activeService = nil
        }

        let userMessage = "Text: \(text)\n\nInstruction: \(instruction)"
        service.sendRequest(
            systemPrompt: Preset.customSystemPrompt,
            userMessage: userMessage,
            temperature: 0.4
        )
    }

    private func openSettings() {
        guard let appDelegate = NSApp.delegate as? AppDelegate else { return }
        appDelegate.openSettingsWindow()
    }

    private func markdownAttributedString(_ text: String) -> AttributedString {
        if let attributed = try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            return attributed
        }
        return AttributedString(text)
    }
}
