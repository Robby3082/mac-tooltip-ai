import AppKit
import ApplicationServices

class TextCaptureService {

    func captureSelectedText(completion: @escaping (String?) -> Void) {
        let text = getSelectedTextViaAccessibility()
        completion(text)
    }

    func getSelectedTextViaAccessibility() -> String? {
        let systemWide = AXUIElementCreateSystemWide()

        var focusedApp: AnyObject?
        var focusResult = AXUIElementCopyAttributeValue(systemWide, kAXFocusedApplicationAttribute as CFString, &focusedApp)

        if focusResult != .success {
            NSLog("[AITextHelper] Failed to get focused application: \(focusResult.rawValue)")
        }

        var focusedElement: AnyObject?
        focusResult = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedElement)

        if focusResult != .success {
            NSLog("[AITextHelper] Failed to get focused element: \(focusResult.rawValue)")
            return nil
        }

        var selectedText: AnyObject?
        let textResult = AXUIElementCopyAttributeValue(focusedElement as! AXUIElement, kAXSelectedTextAttribute as CFString, &selectedText)

        if textResult != .success {
            NSLog("[AITextHelper] Failed to get selected text: \(textResult.rawValue)")
            return nil
        }

        let text = selectedText as? String
        NSLog("[AITextHelper] Got selected text: \(text?.prefix(50) ?? "nil")")
        return text?.isEmpty == true ? nil : text
    }

    func pasteText(_ text: String, to app: NSRunningApplication?) {
        guard let app = app else { return }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)

        app.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            self.simulatePaste()
        }
    }

    private func simulatePaste() {
        let source = CGEventSource(stateID: .hidSystemState)

        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false) else {
            return
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
