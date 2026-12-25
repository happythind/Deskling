import AppKit
import DesklingCore
import SwiftUI

/// Entry point for Deskling macOS menu bar application.
@main
struct DesklingMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = DesklingAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class DesklingAppDelegate: NSObject, NSApplicationDelegate {
    private var appState: DesklingAppState!
    private var overlayController: OverlayWindowController!
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var preferencesWindow: NSWindow?
    private var globalKeyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        appState = DesklingAppState()

        overlayController = OverlayWindowController(
            world: appState.world,
            onOpenSettings: { [weak self] in
                self?.openPreferences()
            }
        )

        setupMenuBar()
        setupGlobalHotkey()
        overlayController.start()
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
            button.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: "Deskling")
            button.image?.isTemplate = true
            button.action = #selector(togglePopover(_:))
            button.target = self
            button.toolTip = "Deskling — Screen-Aware Desktop Companions"
        }

        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(
                appState: appState,
                onOpenPreferences: { [weak self] in
                    self?.popover.performClose(nil)
                    self?.openPreferences()
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        )
    }

    private func setupGlobalHotkey() {
        // ⌘⇧D quickly toggles Pause/Hide during presentations or screen sharing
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

    func openPreferences() {
        if let existing = preferencesWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hosting = NSHostingController(rootView: PreferencesWindowView(appState: appState))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Deskling Preferences"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.center()
        window.isReleasedWhenClosed = false
        preferencesWindow = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
