import AppKit
import SwiftUI

class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

class PopupWindowController: NSObject {
    private var panel: NSPanel?
    private var monitor: Any?
    private let appState: AppState
    private let originApp: NSRunningApplication?
    var onClose: (() -> Void)?

    init(appState: AppState, originApp: NSRunningApplication?) {
        self.appState = appState
        self.originApp = originApp
        super.init()
    }

    func showNear(point: NSPoint) {
        let panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 10),
            styleMask: [.nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )

        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.becomesKeyOnlyIfNeeded = true

        let popupView = PopupView(
            appState: appState,
            originApp: originApp,
            onDismiss: { [weak self] in self?.close() }
        )

        let hostingView = NSHostingView(rootView: popupView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView = hostingView

        // Position near mouse cursor, clamped to screen
        let position = clampedPosition(for: point, panelSize: NSSize(width: 340, height: 300))
        panel.setFrameOrigin(position)

        panel.orderFront(nil)

        // Animate in
        panel.alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        self.panel = panel

        // Dismiss on outside click
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self, let panel = self.panel else { return }
            let windowFrame = panel.frame
            if !windowFrame.contains(event.locationInWindow) {
                // Check if click is actually in screen coordinates
                let screenPoint = NSEvent.mouseLocation
                if !windowFrame.contains(screenPoint) {
                    self.close()
                }
            }
        }

        // Dismiss on Escape
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.close()
                return nil
            }
            return event
        }
    }

    func close() {
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }

        if let panel = panel {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.1
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                panel.orderOut(nil)
                self?.panel = nil
            })
        }

        appState.clearResult()
        onClose?()
    }

    private func clampedPosition(for point: NSPoint, panelSize: NSSize) -> NSPoint {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main else {
            return point
        }

        let padding: CGFloat = 16
        let visibleFrame = screen.visibleFrame

        var x = point.x - panelSize.width / 2
        var y = point.y - panelSize.height - 20 // Below cursor

        // Clamp horizontal
        x = max(visibleFrame.minX + padding, min(x, visibleFrame.maxX - panelSize.width - padding))

        // If below screen, show above cursor
        if y < visibleFrame.minY + padding {
            y = point.y + 20
        }

        // Clamp vertical
        y = max(visibleFrame.minY + padding, min(y, visibleFrame.maxY - panelSize.height - padding))

        return NSPoint(x: x, y: y)
    }

    deinit {
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
        }
    }
}
