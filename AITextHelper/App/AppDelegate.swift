import AppKit
import SwiftUI
import Carbon.HIToolbox

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    let appState = AppState.shared
    private var hotkeyService: HotkeyService?
    private var popupController: PopupWindowController?
    private var mouseDownMonitor: Any?
    private var mouseUpMonitor: Any?
    private var selectionDebounce: DispatchWorkItem?
    private var mouseDownLocation: NSPoint?
    private var textCaptureService: TextCaptureService?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSLog("[AITextHelper] App launched. Accessibility: \(AXIsProcessTrusted()), API key set: \(!appState.apiKey.isEmpty)")
        setupStatusBar()
        setupHotkey()
        setupAutoDetection()

        if !AXIsProcessTrusted() {
            promptForAccessibility()
        } else if !appState.hasCompletedOnboarding {
            if !appState.apiKey.isEmpty {
                appState.hasCompletedOnboarding = true
            } else {
                showOnboarding()
            }
        }
    }

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "text.cursor", accessibilityDescription: "AI Text Helper")
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "About AI Text Helper", action: #selector(showAbout), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Settings...", action: #selector(openSettingsFromMenu), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func setupHotkey() {
        hotkeyService = HotkeyService(
            keyCode: appState.hotkeyKeyCode,
            modifiers: appState.hotkeyModifiers
        ) { [weak self] in
            self?.triggerPopup()
        }
        hotkeyService?.register()
    }

    func updateHotkey() {
        hotkeyService?.unregister()
        hotkeyService = HotkeyService(
            keyCode: appState.hotkeyKeyCode,
            modifiers: appState.hotkeyModifiers
        ) { [weak self] in
            self?.triggerPopup()
        }
        hotkeyService?.register()
    }

    private func setupAutoDetection() {
        // Track mouse-down position to detect drag-to-select
        mouseDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            self?.mouseDownLocation = NSEvent.mouseLocation
        }

        mouseUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
            guard let self = self else { return }
            guard self.appState.autoTriggerEnabled else { return }
            guard !self.appState.apiKey.isEmpty else { return }

            // Only trigger if the mouse moved at least 10pt (drag-select, not just a click)
            let upLocation = NSEvent.mouseLocation
            if let downLocation = self.mouseDownLocation {
                let dx = upLocation.x - downLocation.x
                let dy = upLocation.y - downLocation.y
                let distance = sqrt(dx * dx + dy * dy)
                guard distance > 10 else { return }
                NSLog("[AITextHelper] Mouse drag distance: \(distance)")
            } else {
                return
            }

            // Don't trigger if popup is already open
            guard self.popupController == nil else {
                NSLog("[AITextHelper] Popup already open, skipping auto-trigger")
                return
            }

            // Debounce — wait a brief moment for selection to settle
            self.selectionDebounce?.cancel()
            let work = DispatchWorkItem { [weak self] in
                self?.checkForSelection()
            }
            self.selectionDebounce = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
        }
    }

    private func checkForSelection() {
        textCaptureService = TextCaptureService()
        let text = textCaptureService?.getSelectedTextViaAccessibility()

        guard let text = text,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              text.count > 1 else {
            return
        }

        let finalText: String
        if text.count > 10_000 {
            finalText = String(text.prefix(10_000))
            appState.textWasTruncated = true
        } else {
            finalText = text
            appState.textWasTruncated = false
        }

        appState.selectedText = finalText
        showPopup(with: finalText)
    }

    private func triggerPopup() {
        guard !appState.apiKey.isEmpty else {
            showNoAPIKeyPopup()
            return
        }

        NSLog("[AITextHelper] triggerPopup called")
        textCaptureService = TextCaptureService()
        let text = textCaptureService?.getSelectedTextViaAccessibility()

        NSLog("[AITextHelper] Captured text: \(text?.prefix(50) ?? "nil")")

        guard let text = text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showPopup(with: nil)
            return
        }

        let finalText: String
        if text.count > 10_000 {
            finalText = String(text.prefix(10_000))
            appState.textWasTruncated = true
        } else {
            finalText = text
            appState.textWasTruncated = false
        }

        appState.selectedText = finalText
        showPopup(with: finalText)
    }

    private func showPopup(with text: String?) {
        popupController?.close()

        let mouseLocation = NSEvent.mouseLocation
        let controller = PopupWindowController(appState: appState, originApp: NSWorkspace.shared.frontmostApplication)
        controller.onClose = { [weak self] in
            self?.popupController = nil
        }
        popupController = controller
        controller.showNear(point: mouseLocation)
    }

    private func showNoAPIKeyPopup() {
        appState.selectedText = nil
        appState.showAPIKeyPrompt = true
        let mouseLocation = NSEvent.mouseLocation
        popupController?.close()
        let controller = PopupWindowController(appState: appState, originApp: nil)
        controller.onClose = { [weak self] in
            self?.popupController = nil
        }
        popupController = controller
        controller.showNear(point: mouseLocation)
    }

    private func showOnboarding() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 480),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Welcome to AI Text Helper"
        window.center()
        window.contentView = NSHostingView(rootView: OnboardingView(appState: appState, window: window))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func promptForAccessibility() {
        let alert = NSAlert()
        alert.messageText = "Accessibility Permission Required"
        alert.informativeText = "AI Text Helper needs Accessibility access to read selected text.\n\nIf you've already granted it, toggle it OFF and ON again in System Settings (this is needed after each rebuild in Xcode)."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Later")

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            AccessibilityHelper.openAccessibilitySettings()
        }
    }

    @objc private func showAbout() {
        NSApp.orderFrontStandardAboutPanel(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private var settingsWindow: NSWindow?

    @objc private func openSettingsFromMenu() {
        openSettingsWindow()
    }

    func openSettingsWindow() {
        if let existing = settingsWindow, existing.isVisible {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let settingsView = SettingsView()
            .environmentObject(appState)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 400),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "AI Text Helper Settings"
        window.center()
        window.contentView = NSHostingView(rootView: settingsView)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
