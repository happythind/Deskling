import AppKit
import DesklingCore
import SwiftUI

/// Entry point for Deskling v2.0 macOS application (Dock App + Menu Bar + Transparent 2D/3D Overlay).
@main
struct DesklingMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = DesklingAppDelegate()
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class DesklingAppDelegate: NSObject, NSApplicationDelegate {
    private var appState: DesklingAppState!
    private var overlayController: OverlayWindowController!
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var studioWindow: NSWindow?
    private var globalKeyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        appState = DesklingAppState()
        appState.applyDockVisibility()

        overlayController = OverlayWindowController(
            world: appState.world,
            onOpenStudio: { [weak self] in
                self?.openStudioWindow()
            }
        )
        overlayController.onSensedCountUpdate = { [weak self] count in
            self?.appState.sensedElementCount = count
        }

        setupMenuBar()
        setupGlobalHotkey()
        overlayController.start()

        // Open the clean Deskling Studio window right on launch so the user sees the full app immediately!
        openStudioWindow()
    }

    /// Clicking the Bloop icon in the macOS Dock ALWAYS brings up the full Deskling Studio app window!
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openStudioWindow()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        overlayController.stop()
        if let monitor = globalKeyMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = makeBloopMenuBarIcon()
            button.action = #selector(togglePopover(_:))
            button.target = self
            button.toolTip = "Deskling v2.0 — 2D & 3D Screen-Aware Companions"
        }

        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(
                appState: appState,
                onOpenStudio: { [weak self] in
                    self?.popover.performClose(nil)
                    self?.openStudioWindow()
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        )
    }

    private func makeBloopMenuBarIcon() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()

            let stem = NSBezierPath()
            stem.lineWidth = 1.4
            stem.move(to: NSPoint(x: 9, y: 12.5))
            stem.line(to: NSPoint(x: 9, y: 14.8))
            stem.stroke()
            NSBezierPath(ovalIn: NSRect(x: 7.3, y: 14.4, width: 3.4, height: 3.4)).fill()

            let body = NSBezierPath(roundedRect: NSRect(x: 2.2, y: 2.0, width: 13.6, height: 10.8), xRadius: 5.2, yRadius: 5.0)
            body.lineWidth = 1.5
            body.stroke()

            NSBezierPath(ovalIn: NSRect(x: 5.5, y: 6.4, width: 2.0, height: 2.2)).fill()
            NSBezierPath(ovalIn: NSRect(x: 10.5, y: 6.4, width: 2.0, height: 2.2)).fill()
            return true
        }
        img.isTemplate = true
        return img
    }

    private func setupGlobalHotkey() {
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags == [.command, .shift], event.charactersIgnoringModifiers?.lowercased() == "d" {
                Task { @MainActor in
                    self?.appState.togglePause()
                }
            }
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            appState.refreshAccessibilityStatus()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func openStudioWindow() {
        if let existing = studioWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hosting = NSHostingController(
            rootView: DesklingStudioWindowView(
                appState: appState,
                onQuit: { NSApp.terminate(nil) }
            )
        )
        let window = NSWindow(contentViewController: hosting)
        window.title = "Deskling Studio"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 740, height: 570))
        window.center()
        window.isReleasedWhenClosed = false
        studioWindow = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
