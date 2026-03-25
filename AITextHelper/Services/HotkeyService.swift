import AppKit
import Carbon.HIToolbox

class HotkeyService {
    private let handler: () -> Void
    private var monitor: Any?
    private var lastControlPressTime: Date?
    private var controlWasDown: Bool = false
    private let doubleTapInterval: TimeInterval = 0.4

    init(keyCode: UInt32, modifiers: UInt32, handler: @escaping () -> Void) {
        self.handler = handler
    }

    func register() {
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handleFlagsChanged(event)
        }

        if monitor != nil {
            NSLog("[AITextHelper] Double-tap Control hotkey registered")
        } else {
            NSLog("[AITextHelper] ERROR: Failed to register hotkey monitor")
        }
    }

    private func handleFlagsChanged(_ event: NSEvent) {
        let controlDown = event.modifierFlags.contains(.control)

        // Detect control key press (transition from up to down)
        if controlDown && !controlWasDown {
            let now = Date()

            if let lastPress = lastControlPressTime,
               now.timeIntervalSince(lastPress) < doubleTapInterval {
                // Double tap detected — only fire if no other modifiers held
                let otherModifiers = event.modifierFlags.intersection([.command, .shift, .option])
                if otherModifiers.isEmpty {
                    lastControlPressTime = nil
                    handler()
                }
            } else {
                lastControlPressTime = now
            }
        }

        controlWasDown = controlDown
    }

    func unregister() {
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
            NSLog("[AITextHelper] Hotkey unregistered")
        }
    }

    deinit {
        unregister()
    }
}
