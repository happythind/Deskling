import AppKit
import CoreGraphics
import DesklingCore
import IOKit.ps

/// Scans live macOS windows, the Dock, Menu Bar underside, active app context, idle time, and battery status.
@MainActor
final class WindowScanner {
    private let ownPID = ProcessInfo.processInfo.processIdentifier

    /// Returns all walkable/hangable window surfaces in AppKit coordinates (+Y UP).
    func scanWindowSurfaces(screenFrame: NSRect) -> [Surface] {
        var results: [Surface] = []

        // 1. Screen floor safety net
        results.append(Surface(
            id: "screen-floor",
            kind: .screenFloor,
            frame: Rect2D(x: screenFrame.minX, y: screenFrame.minY, width: screenFrame.width, height: 1),
            label: "Desktop"
        ))

        let screen = NSScreen.screens.first(where: { $0.frame.intersects(screenFrame) }) ?? NSScreen.main
        if let screen {
            let visible = screen.visibleFrame

            // 2. macOS Dock top ledge
            let dockHeight = visible.minY - screen.frame.minY
            if dockHeight > 12 {
                let dockWidth = min(screen.frame.width * 0.72, max(360, screen.frame.width - 240))
                let dockX = screen.frame.midX - dockWidth * 0.5
                results.append(Surface(
                    id: "macos-dock",
                    kind: .dock,
                    frame: Rect2D(x: dockX, y: screen.frame.minY, width: dockWidth, height: dockHeight),
                    label: "Dock"
                ))
            }

            // 3. macOS Menu Bar (hangable bar right at the top of the screen!)
            let menuBarH = screen.frame.maxY - visible.maxY
            if menuBarH >= 20 {
                results.append(Surface(
                    id: "macos-menubar",
                    kind: .bar,
                    frame: Rect2D(x: screen.frame.minX + 40, y: visible.maxY, width: screen.frame.width - 80, height: menuBarH),
                    label: "Menu Bar"
                ))
            }
        }

        // Primary display height converts Quartz top-left coordinates to AppKit bottom-left coordinates.
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screenFrame.height
        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier

        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windowInfoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return results
        }

        var acceptedWindowCount = 0
        for info in windowInfoList {
            guard acceptedWindowCount < 28 else { break }

            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let pid = info[kCGWindowOwnerPID as String] as? Int32, pid != ownPID else { continue }
            guard let alpha = info[kCGWindowAlpha as String] as? Double, alpha > 0.1 else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? NSDictionary else { continue }

            var cgRect = CGRect.zero
            guard CGRectMakeWithDictionaryRepresentation(boundsDict as CFDictionary, &cgRect) else { continue }

            guard cgRect.width >= 90, cgRect.height >= 45 else { continue }

            let appKitRect = Surface.convertQuartzToAppKit(
                quartzRect: Rect2D(
                    x: Double(cgRect.origin.x),
                    y: Double(cgRect.origin.y),
                    width: Double(cgRect.size.width),
                    height: Double(cgRect.size.height)
                ),
                primaryScreenHeight: Double(primaryHeight)
            )

            let screenRect2D = Rect2D(
                x: Double(screenFrame.minX),
                y: Double(screenFrame.minY),
                width: Double(screenFrame.width),
                height: Double(screenFrame.height)
            )
            guard appKitRect.intersects(screenRect2D) else { continue }

            let winID = info[kCGWindowNumber as String] as? Int ?? acceptedWindowCount
            let ownerName = (info[kCGWindowOwnerName as String] as? String) ?? "Window"
            let isFront = (pid == frontmostPID)

            // If window is maximized / tucked right under the Menu Bar, expose its toolbar ledge (~54pt down)
            // so Desklings ALWAYS have a playable upper bar even on maximized MacBook apps!
            let isMaximized = cgRect.width >= screenFrame.width * 0.94 && cgRect.height >= screenFrame.height * 0.84
            if isMaximized {
                if isFront {
                    let toolbarY = min(appKitRect.maxY - 56, Double(screenFrame.maxY) - 86)
                    results.append(Surface(
                        id: "win-toolbar-\(winID)",
                        kind: .bar,
                        frame: Rect2D(
                            x: appKitRect.minX + 24,
                            y: toolbarY - 24,
                            width: max(180, appKitRect.width - 48),
                            height: 24
                        ),
                        label: "\(ownerName) Bar",
                        windowID: winID,
                        isFrontmost: true
                    ))
                    acceptedWindowCount += 1
                }
                continue
            }

            // Regular floating window — allow ledges right up near the Menu Bar!
            guard appKitRect.maxY <= Double(screenFrame.maxY) - 4 else { continue }

            results.append(Surface(
                id: "win-\(winID)",
                kind: .windowTop,
                frame: appKitRect,
                label: ownerName,
                windowID: winID,
                isFrontmost: isFront
            ))
            acceptedWindowCount += 1
        }

        return results
    }

    private var lastCursorPoint: Vec2?
    private var lastCursorTimestamp: TimeInterval = 0

    /// Captures live desktop context (frontmost app, cursor velocity, fast typing, idle seconds, battery).
    func scanDesktopContext() -> DesktopContext {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let appName = frontApp?.localizedName ?? "Desktop"
        let category = DesktopContext.categorize(appName: appName, bundleID: frontApp?.bundleIdentifier)

        let mouseIdle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .mouseMoved)
        let keyIdle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let idle = min(mouseIdle, keyIdle)

        let mouseLoc = NSEvent.mouseLocation
        let curPt = Vec2(x: Double(mouseLoc.x), y: Double(mouseLoc.y))
        let now = ProcessInfo.processInfo.systemUptime
        var speed = 0.0
        if let prev = lastCursorPoint, now > lastCursorTimestamp {
            speed = prev.distance(to: curPt) / max(0.05, now - lastCursorTimestamp)
        }
        lastCursorPoint = curPt
        lastCursorTimestamp = now

        return DesktopContext(
            activeAppName: appName,
            activeAppCategory: category,
            userIdleSeconds: idle,
            cursorPosition: curPt,
            cursorSpeed: speed,
            isTypingFast: keyIdle < 0.75,
            isBatteryLow: checkLowBattery()
        )
    }

    private func checkLowBattery() -> Bool {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {
            return false
        }
        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            if let current = desc[kIOPSCurrentCapacityKey] as? Int,
               let maxCap = desc[kIOPSMaxCapacityKey] as? Int,
               maxCap > 0,
               let powerState = desc[kIOPSPowerSourceStateKey] as? String,
               powerState == kIOPSBatteryPowerValue {
                return Double(current) / Double(maxCap) < 0.20
            }
        }
        return false
    }
}
