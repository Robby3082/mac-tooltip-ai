import SwiftUI
import Carbon.HIToolbox

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var apiKeyInput: String = ""
    @State private var showAPIKey: Bool = false
    @State private var isValidatingKey: Bool = false
    @State private var keyValidationResult: String?

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gear") }

            apiKeyTab
                .tabItem { Label("API Key", systemImage: "key") }

            presetsTab
                .tabItem { Label("Presets", systemImage: "list.bullet") }
        }
        .frame(width: 480, height: 400)
        .onAppear {
            apiKeyInput = appState.apiKey
        }
    }

    // MARK: - General Tab

    private var generalTab: some View {
        Form {
            Section("Model") {
                Picker("AI Model", selection: $appState.selectedModel) {
                    ForEach(AppState.availableModels, id: \.self) { model in
                        Text(modelDisplayName(model)).tag(model)
                    }
                }

                Picker("Max Response Length", selection: $appState.maxTokens) {
                    Text("Short (256)").tag(256)
                    Text("Medium (512)").tag(512)
                    Text("Standard (1024)").tag(1024)
                    Text("Long (2048)").tag(2048)
                }
            }

            Section("Trigger") {
                Toggle("Auto-trigger on text selection", isOn: $appState.autoTriggerEnabled)
                Text("Automatically show the popup when you highlight text by dragging. The shortcut still works either way.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Section("Shortcut") {
                HStack {
                    Text("Global Shortcut")
                    Spacer()
                    Text(shortcutDisplayString)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .foregroundStyle(.secondary)
                }
                Text("Default: \u{2318}\u{21E7}E. Restart the app after changing.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Section("Appearance") {
                Picker("Theme", selection: $appState.themeMode) {
                    ForEach(AppState.ThemeMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
            }

            Section("Startup") {
                Toggle("Launch at Login", isOn: .constant(false))
                    .disabled(true)
                Text("Coming in a future update.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    // MARK: - API Key Tab

    private var apiKeyTab: some View {
        Form {
            Section("OpenAI API Key") {
                HStack {
                    if showAPIKey {
                        TextField("sk-...", text: $apiKeyInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    } else {
                        SecureField("sk-...", text: $apiKeyInput)
                            .textFieldStyle(.roundedBorder)
                    }

                    Button(action: { showAPIKey.toggle() }) {
                        Image(systemName: showAPIKey ? "eye.slash" : "eye")
                    }
                }

                HStack {
                    Button("Save") {
                        appState.apiKey = apiKeyInput
                        keyValidationResult = "Saved!"
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(apiKeyInput.isEmpty)

                    Button("Validate") {
                        validateAPIKey()
                    }
                    .disabled(apiKeyInput.isEmpty || isValidatingKey)

                    if isValidatingKey {
                        ProgressView()
                            .controlSize(.small)
                    }

                    if let result = keyValidationResult {
                        Text(result)
                            .font(.caption)
                            .foregroundStyle(result.contains("Valid") || result == "Saved!" ? .green : .red)
                    }
                }
            }

            Section {
                Link("Get an API key from OpenAI Platform",
                     destination: URL(string: "https://platform.openai.com/api-keys")!)
                    .font(.caption)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    // MARK: - Presets Tab

    private var presetsTab: some View {
        VStack {
            List {
                ForEach(Array(appState.presets.enumerated()), id: \.element.id) { index, preset in
                    HStack {
                        Text(preset.emoji)
                        VStack(alignment: .leading) {
                            Text(preset.label)
                                .font(.system(size: 12, weight: .medium))
                            Text(preset.systemPrompt)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 2)
                }
                .onMove { indices, newOffset in
                    appState.presets.move(fromOffsets: indices, toOffset: newOffset)
                }
            }

            HStack {
                Button("Restore Defaults") {
                    appState.resetPresets()
                }
                Spacer()
                Text("Drag to reorder. Max 6 presets.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding()
        }
    }

    // MARK: - Helpers

    private var shortcutDisplayString: String {
        var parts: [String] = []
        if appState.hotkeyModifiers & UInt32(cmdKey) != 0 { parts.append("\u{2318}") }
        if appState.hotkeyModifiers & UInt32(shiftKey) != 0 { parts.append("\u{21E7}") }
        if appState.hotkeyModifiers & UInt32(optionKey) != 0 { parts.append("\u{2325}") }
        if appState.hotkeyModifiers & UInt32(controlKey) != 0 { parts.append("\u{2303}") }

        let keyCodeMap: [UInt32: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X",
            8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
            16: "Y", 17: "T", 31: "O", 32: "U", 34: "I", 35: "P", 37: "L",
            38: "J", 40: "K", 45: "N", 46: "M"
        ]

        parts.append(keyCodeMap[appState.hotkeyKeyCode] ?? "?")
        return parts.joined()
    }

    private func modelDisplayName(_ model: String) -> String {
        switch model {
        case "gpt-5.4": return "GPT-5.4 (Recommended)"
        case "gpt-4o": return "GPT-4o"
        case "gpt-4o-mini": return "GPT-4o Mini (Faster)"
        default: return model
        }
    }

    private func validateAPIKey() {
        isValidatingKey = true
        keyValidationResult = nil

        let url = URL(string: "https://api.openai.com/v1/responses")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKeyInput)", forHTTPHeaderField: "Authorization")

        let body: [String: Any] = [
            "model": "gpt-4o-mini",
            "max_output_tokens": 1,
            "input": "hi"
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        URLSession.shared.dataTask(with: request) { _, response, error in
            DispatchQueue.main.async {
                isValidatingKey = false
                if let error = error {
                    keyValidationResult = "Error: \(error.localizedDescription)"
                } else if let http = response as? HTTPURLResponse {
                    if http.statusCode == 200 {
                        keyValidationResult = "Valid! Key works."
                        appState.apiKey = apiKeyInput
                    } else if http.statusCode == 401 {
                        keyValidationResult = "Invalid key."
                    } else {
                        keyValidationResult = "HTTP \(http.statusCode)"
                    }
                }
            }
        }.resume()
    }
}
