import Foundation
import SwiftUI
import Carbon.HIToolbox

class AppState: ObservableObject {
    static let shared = AppState()
    @Published var selectedText: String?
    @Published var resultText: String = ""
    @Published var isStreaming: Bool = false
    @Published var errorMessage: String?
    @Published var textWasTruncated: Bool = false
    @Published var showAPIKeyPrompt: Bool = false
    var activeService: OpenAIAPIService?

    @Published var presets: [Preset] {
        didSet { savePresets() }
    }

    @Published var maxTokens: Int {
        didSet { UserDefaults.standard.set(maxTokens, forKey: "maxTokens") }
    }

    @Published var selectedModel: String {
        didSet { UserDefaults.standard.set(selectedModel, forKey: "selectedModel") }
    }

    @Published var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding") }
    }

    @Published var hotkeyKeyCode: UInt32 {
        didSet { UserDefaults.standard.set(hotkeyKeyCode, forKey: "hotkeyKeyCode") }
    }

    @Published var hotkeyModifiers: UInt32 {
        didSet { UserDefaults.standard.set(hotkeyModifiers, forKey: "hotkeyModifiers") }
    }

    @Published var autoTriggerEnabled: Bool {
        didSet { UserDefaults.standard.set(autoTriggerEnabled, forKey: "autoTriggerEnabled") }
    }

    @Published var themeMode: ThemeMode {
        didSet { UserDefaults.standard.set(themeMode.rawValue, forKey: "themeMode") }
    }

    var apiKey: String {
        get { KeychainHelper.load(key: "openai_api_key") ?? "" }
        set {
            KeychainHelper.save(key: "openai_api_key", value: newValue)
            objectWillChange.send()
        }
    }

    enum ThemeMode: String, CaseIterable {
        case auto = "Auto"
        case light = "Light"
        case dark = "Dark"
    }

    static let availableModels = [
        "gpt-5.4",
        "gpt-4o",
        "gpt-4o-mini"
    ]

    init() {
        self.maxTokens = UserDefaults.standard.object(forKey: "maxTokens") as? Int ?? 1024
        let savedModel = UserDefaults.standard.string(forKey: "selectedModel") ?? "gpt-5.4"
        self.selectedModel = AppState.availableModels.contains(savedModel) ? savedModel : "gpt-5.4"
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        // Default: Cmd+Shift+E -> keyCode 14 (E), modifiers: cmdKey | shiftKey
        self.autoTriggerEnabled = UserDefaults.standard.object(forKey: "autoTriggerEnabled") as? Bool ?? true
        self.hotkeyKeyCode = UInt32(UserDefaults.standard.object(forKey: "hotkeyKeyCode") as? Int ?? 14)
        self.hotkeyModifiers = UInt32(UserDefaults.standard.object(forKey: "hotkeyModifiers") as? Int ?? (cmdKey | shiftKey))
        self.themeMode = ThemeMode(rawValue: UserDefaults.standard.string(forKey: "themeMode") ?? "Auto") ?? .auto

        if let data = UserDefaults.standard.data(forKey: "presets"),
           let decoded = try? JSONDecoder().decode([Preset].self, from: data) {
            self.presets = decoded
        } else {
            self.presets = Preset.defaults
        }
    }

    private func savePresets() {
        if let data = try? JSONEncoder().encode(presets) {
            UserDefaults.standard.set(data, forKey: "presets")
        }
    }

    func resetPresets() {
        presets = Preset.defaults
    }

    func clearResult() {
        activeService?.cancel()
        activeService = nil
        resultText = ""
        isStreaming = false
        errorMessage = nil
        textWasTruncated = false
        showAPIKeyPrompt = false
    }
}
