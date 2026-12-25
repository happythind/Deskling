import AppKit
import CoreGraphics
import DesklingCore
import IOKit.ps

/// Scans live macOS windows, the Dock, active application context, user idle time, and battery status.
@MainActor
final class WindowScanner {
    private let ownPID = ProcessInfo.processInfo.processIdentifier

    /// Returns all walkable screen surfaces (floor, Dock, and visible desktop windows) in AppKit coordinates (+Y UP).
    func scanWindowSurfaces(screenFrame: NSRect) -> [Surface] {
        var results: [Surface] = []

        // 1. Always include screen floor so Desklings never fall into the void.
        results.append(Surface(
            id: "screen-floor",
            kind: .screenFloor,
            frame: Rect2D(x: screenFrame.minX, y: screenFrame.minY, width: screenFrame.width, height: 1),
            label: "Desktop"
        ))

        // 2. Detect Dock region from visibleFrame difference.
        if let screen = NSScreen.screens.first(where: { $0.frame.intersects(screenFrame) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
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
        }

        // Primary display height is required to flip Quartz top-left coordinates to AppKit bottom-left coordinates.
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screenFrame.height
        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier

        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windowInfoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return results
        }

        var acceptedWindowCount = 0
        for info in windowInfoList {
            guard acceptedWindowCount < 24 else { break }

            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let pid = info[kCGWindowOwnerPID as String] as? Int32, pid != ownPID else { continue }
            guard let alpha = info[kCGWindowAlpha as String] as? Double, alpha > 0.1 else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? NSDictionary else { continue }

            var cgRect = CGRect.zero
            guard CGRectMakeWithDictionaryRepresentation(boundsDict as CFDictionary, &cgRect) else { continue }

            // Filter out tiny invisible helper windows or full-screen desktop backdrops
            guard cgRect.width >= 120, cgRect.height >= 70 else { continue }
            if cgRect.width >= screenFrame.width * 0.99 && cgRect.height >= screenFrame.height * 0.96 {
                continue
            }

            let appKitRect = Surface.convertQuartzToAppKit(
                quartzRect: Rect2D(
                    x: Double(cgRect.origin.x),
                    y: Double(cgRect.origin.y),
                    width: Double(cgRect.size.width),
                    height: Double(cgRect.size.height)
                ),
                primaryScreenHeight: Double(primaryHeight)
            )

            // Ensure ledge is visible on current screen
            let screenRect2D = Rect2D(
                x: Double(screenFrame.minX),
                y: Double(screenFrame.minY),
                width: Double(screenFrame.width),
                height: Double(screenFrame.height)
            )
            guard appKitRect.intersects(screenRect2D) else { continue }
            guard appKitRect.maxY <= Double(screenFrame.maxY) - 24 else { continue }

            let winID = info[kCGWindowNumber as String] as? Int ?? acceptedWindowCount
            let ownerName = (info[kCGWindowOwnerName as String] as? String) ?? "Window"

            results.append(Surface(
                id: "win-\(winID)",
                kind: .windowTop,
                frame: appKitRect,
                label: ownerName,
                windowID: winID,
                isFrontmost: pid == frontmostPID
            ))
            acceptedWindowCount += 1
        }

        return results
    }

    /// Captures live desktop context (frontmost app category, user idle seconds, cursor, low battery).
    func scanDesktopContext() -> DesktopContext {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let appName = frontApp?.localizedName ?? "Desktop"
        let category = DesktopContext.categorize(appName: appName, bundleID: frontApp?.bundleIdentifier)

        let mouseIdle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .mouseMoved)
        let keyIdle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        let idle = min(mouseIdle, keyIdle)

        let mouseLoc = NSEvent.mouseLocation
        return DesktopContext(
            activeAppName: appName,
            activeAppCategory: category,
            userIdleSeconds: idle,
            cursorPosition: Vec2(x: Double(mouseLoc.x), y: Double(mouseLoc.y)),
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
