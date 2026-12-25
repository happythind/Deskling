import AppKit
import ApplicationServices
import DesklingCore

/// Deep macOS Accessibility (AXUIElement) scanner that senses:
/// 1. Buttons, switches, pills (`.uiBox`)
/// 2. Search bars, toolbars, nav bars (`.bar`)
/// 3. Desktop icons, Dock icons, app/web logos & images (`.iconOrLogo`)
/// 4. Headings, letters, links & text lines (`.textLine`)
/// Uses BOTH fast screen-grid hit-probing (`AXUIElementCopyElementAtPosition`) AND deep BFS tree scanning
/// + Chrome/Electron `AXManualAccessibility` activation so even deeply nested web pages & Desktop icons work!
@MainActor
final class AccessibilityBoxScanner {
    private let ownPID = ProcessInfo.processInfo.processIdentifier
    private let systemWide = AXUIElementCreateSystemWide()
    private var enhancedPIDs: Set<pid_t> = []
    private var pinnedDropSurfaces: [(surface: Surface, expiresAt: TimeInterval)] = []
    private var gridPhase: Int = 0

    private let interactiveRoles: Set<String> = [
        kAXButtonRole,
        kAXPopUpButtonRole,
        kAXCheckBoxRole,
        kAXMenuButtonRole,
        kAXRadioButtonRole,
        "AXTabButton",
        "AXSegmentedControl",
        "AXDisclosureTriangle"
    ]

    private let barRoles: Set<String> = [
        kAXTextFieldRole,
        kAXToolbarRole,
        kAXComboBoxRole,
        "AXSearchField",
        "AXTabGroup",
        "AXNavigationBar"
    ]

    private let iconRoles: Set<String> = [
        kAXImageRole,
        "AXIcon",
        "AXDockItem"
    ]

    private let textRoles: Set<String> = [
        kAXStaticTextRole,
        "AXHeading",
        "AXLink"
    ]

    /// True if the user has granted macOS Accessibility permission to Deskling.
    static var isAccessibilityAuthorized: Bool {
        AXIsProcessTrusted()
    }

    /// Prompts macOS System Settings Accessibility permission dialog AND opens Privacy → Accessibility.
    static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Immediately probes the exact UI element (Desktop icon, logo, button, bar, or text letter!)
    /// underneath an AppKit screen point when the user drags and drops a Deskling!
    func probeDropSurface(atAppKitPoint point: Vec2, screenFrame: NSRect) -> Surface? {
        guard Self.isAccessibilityAuthorized else { return nil }
        let primaryHeight = Double(NSScreen.screens.first?.frame.height ?? screenFrame.height)

        // Probe exact point and slightly below (where the Deskling's feet land!)
        let offsets: [(Double, Double)] = [(0, 0), (0, -18), (0, -36), (-14, -18), (14, -18)]
        for (dx, dy) in offsets {
            let quartzX = Float(point.x + dx)
            let quartzY = Float(primaryHeight - (point.y + dy))
            if let surf = probeSinglePoint(quartzX: quartzX, quartzY: quartzY, primaryHeight: primaryHeight, screenFrame: screenFrame) {
                // Keep freshly dropped surface pinned for 14 seconds so the Deskling stays perched on it!
                let now = ProcessInfo.processInfo.systemUptime
                pinnedDropSurfaces.removeAll { $0.surface.id == surf.id || $0.expiresAt < now }
                pinnedDropSurfaces.append((surf, now + 14.0))
                return surf
            }
        }
        return nil
    }

    /// Full hybrid desktop scan combining:
    /// - Pinned user-dropped targets
    /// - Staggered screen-grid `AXUIElementCopyElementAtPosition` probing (catches Desktop icons, web logos, links & text at ANY depth!)
    /// - Finder Desktop icons scan
    /// - Deep BFS scan of the frontmost app window
    func scanInteractiveSurfaces(screenFrame: NSRect, maxTotal: Int = 36) -> [Surface] {
        guard Self.isAccessibilityAuthorized else { return [] }
        let primaryHeight = Double(NSScreen.screens.first?.frame.height ?? screenFrame.height)
        let now = ProcessInfo.processInfo.systemUptime

        // 1. Keep still-valid pinned drop surfaces
        pinnedDropSurfaces.removeAll { $0.expiresAt < now }
        var collected: [Surface] = pinnedDropSurfaces.map(\.surface)
        var seenKeys = Set(collected.map(\.id))

        func appendIfNovel(_ surf: Surface) {
            guard collected.count < maxTotal, !seenKeys.contains(surf.id) else { return }
            // Avoid near-duplicate overlapping boxes
            let duplicate = collected.contains { existing in
                abs(existing.leftX - surf.leftX) < 10
                    && abs(existing.topY - surf.topY) < 10
                    && abs(existing.width - surf.width) < 14
            }
            guard !duplicate else { return }
            seenKeys.insert(surf.id)
            collected.append(surf)
        }

        // Enable Chromium/Electron accessibility tree on the frontmost app so Chrome/VS Code/Slack expose buttons & text!
        if let frontApp = NSWorkspace.shared.frontmostApplication, frontApp.processIdentifier != ownPID {
            enableEnhancedAccessibilityIfNeeded(pid: frontApp.processIdentifier)
        }

        // 2. Smart staggered screen-grid probe using AXUIElementCopyElementAtPosition (works at ANY depth + Desktop icons!)
        gridPhase = (gridPhase + 1) % 2
        let cols = 6
        let rows = 5
        let insetX = Double(screenFrame.width) * 0.06
        let usableW = Double(screenFrame.width) - insetX * 2
        let usableH = Double(screenFrame.height) - 120.0
        for row in 0..<rows {
            for col in 0..<cols {
                if collected.count >= maxTotal { break }
                let jitterX = (gridPhase == 0 ? 0.25 : 0.72)
                let jitterY = (row % 2 == 0 ? 0.30 : 0.68)
                let appKitX = Double(screenFrame.minX) + insetX + (Double(col) + jitterX) * (usableW / Double(cols))
                let appKitY = Double(screenFrame.minY) + 84.0 + (Double(row) + jitterY) * (usableH / Double(rows))
                let qx = Float(appKitX)
                let qy = Float(primaryHeight - appKitY)
                if let surf = probeSinglePoint(quartzX: qx, quartzY: qy, primaryHeight: primaryHeight, screenFrame: screenFrame) {
                    appendIfNovel(surf)
                }
            }
        }

        // 3. Scan Finder Desktop icons directly (so Desktop icons are ALWAYS perchable!)
        if collected.count < maxTotal {
            for surf in scanFinderDesktopIcons(primaryHeight: primaryHeight, screenFrame: screenFrame, limit: 10) {
                appendIfNovel(surf)
            }
        }

        // 4. Deep BFS traversal on the frontmost app's focused window (up to depth 11, 260 nodes)
        if collected.count < maxTotal,
           let frontApp = NSWorkspace.shared.frontmostApplication,
           frontApp.processIdentifier != ownPID {
            for surf in scanFrontmostWindowBFS(pid: frontApp.processIdentifier, primaryHeight: primaryHeight, screenFrame: screenFrame, limit: maxTotal - collected.count) {
                appendIfNovel(surf)
            }
        }

        return collected
    }

    // MARK: - Private Probing & Classification

    private func enableEnhancedAccessibilityIfNeeded(pid: pid_t) {
        guard !enhancedPIDs.contains(pid) else { return }
        enhancedPIDs.insert(pid)
        let appEl = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(appEl, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        AXUIElementSetAttributeValue(appEl, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
    }

    private func probeSinglePoint(
        quartzX: Float,
        quartzY: Float,
        primaryHeight: Double,
        screenFrame: NSRect
    ) -> Surface? {
        var elementRef: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, quartzX, quartzY, &elementRef) == .success,
              var current = elementRef else {
            return nil
        }

        var pid: pid_t = 0
        AXUIElementGetPid(current, &pid)
        if pid == ownPID { return nil }

        // Walk up to 4 ancestors if the leaf element is too tiny or unframed (e.g. text inside a button)
        for _ in 0..<4 {
            if let surface = surfaceFromElement(current, pid: pid, primaryHeight: primaryHeight, screenFrame: screenFrame) {
                return surface
            }
            var parentRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(current, kAXParentAttribute as CFString, &parentRef) == .success,
                  let parentRef,
                  CFGetTypeID(parentRef) == AXUIElementGetTypeID() else {
                break
            }
            current = (parentRef as! AXUIElement)
        }
        return nil
    }

    private func scanFinderDesktopIcons(primaryHeight: Double, screenFrame: NSRect, limit: Int) -> [Surface] {
        guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first else {
            return []
        }
        let appEl = AXUIElementCreateApplication(finder.processIdentifier)
        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appEl, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let topChildren = childrenRef as? [AXUIElement] else {
            return []
        }

        var results: [Surface] = []
        var queue: [(AXUIElement, Int)] = topChildren.prefix(6).map { ($0, 0) }
        var visited = 0

        while !queue.isEmpty && results.count < limit && visited < 90 {
            let (el, depth) = queue.removeFirst()
            visited += 1

            let role = stringAttribute(el, kAXRoleAttribute as CFString) ?? ""
            if (role == "AXGroup" || role == "AXIcon" || role == kAXImageRole),
               let rect = frameAttribute(el, primaryHeight: primaryHeight),
               rect.width >= 36 && rect.width <= 135 && rect.height >= 36 && rect.height <= 135,
               rect.minY > Double(screenFrame.minY) + 60 && rect.maxY < Double(screenFrame.maxY) - 24 {
                let title = elementLabel(el) ?? "Desktop Icon"
                let id = "desktop-\(Int(rect.x))-\(Int(rect.y))"
                results.append(Surface(id: id, kind: .iconOrLogo, frame: rect, label: title, isFrontmost: false))
                continue
            }

            if depth < 4, let kids = childrenAttribute(el) {
                for kid in kids.prefix(28) {
                    queue.append((kid, depth + 1))
                }
            }
        }
        return results
    }

    private func scanFrontmostWindowBFS(
        pid: pid_t,
        primaryHeight: Double,
        screenFrame: NSRect,
        limit: Int
    ) -> [Surface] {
        let appEl = AXUIElementCreateApplication(pid)
        var focusedWinRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &focusedWinRef) == .success,
              let focusedWinRef,
              CFGetTypeID(focusedWinRef) == AXUIElementGetTypeID() else {
            return []
        }

        let winEl = focusedWinRef as! AXUIElement
        var results: [Surface] = []
        var queue: [(AXUIElement, Int)] = [(winEl, 0)]
        var visited = 0

        while !queue.isEmpty && results.count < limit && visited < 260 {
            let (el, depth) = queue.removeFirst()
            visited += 1

            if depth > 0, let surf = surfaceFromElement(el, pid: pid, primaryHeight: primaryHeight, screenFrame: screenFrame) {
                results.append(surf)
                if results.count >= limit { break }
            }

            if depth < 11, let kids = childrenAttribute(el) {
                for kid in kids.prefix(24) {
                    queue.append((kid, depth + 1))
                }
            }
        }
        return results
    }

    private func surfaceFromElement(
        _ element: AXUIElement,
        pid: pid_t,
        primaryHeight: Double,
        screenFrame: NSRect
    ) -> Surface? {
        let role = stringAttribute(element, kAXRoleAttribute as CFString) ?? ""
        guard let rect = frameAttribute(element, primaryHeight: primaryHeight) else { return nil }

        // Must be visibly inside the screen (not offscreen scrolled away and not the entire window backdrop)
        let screen2D = Rect2D(x: Double(screenFrame.minX), y: Double(screenFrame.minY), width: Double(screenFrame.width), height: Double(screenFrame.height))
        guard rect.intersects(screen2D) else { return nil }
        guard rect.width >= 22 && rect.height >= 14 else { return nil }
        guard rect.width <= Double(screenFrame.width) * 0.78 && rect.height <= 240 else { return nil }
        guard rect.maxY <= Double(screenFrame.maxY) - 6 && rect.minY >= Double(screenFrame.minY) + 12 else { return nil }

        guard let kind = classify(role: role, rect: rect) else { return nil }
        let label = elementLabel(element) ?? friendlyRoleName(kind)
        let id = "ax-\(pid)-\(kind.rawValue)-\(Int(rect.x / 4))-\(Int(rect.y / 4))-\(Int(rect.width / 4))"

        return Surface(
            id: id,
            kind: kind,
            frame: rect,
            label: label,
            isFrontmost: true
        )
    }

    /// Maps an Accessibility role + bounding box shape to a playful Deskling toy category!
    private func classify(role: String, rect: Rect2D) -> SurfaceKind? {
        if barRoles.contains(role) || (rect.width >= 165 && rect.height <= 56 && (interactiveRoles.contains(role) || role == kAXGroupRole)) {
            return .bar
        }
        if textRoles.contains(role) {
            if rect.width >= 32 && rect.height <= 78 {
                return .textLine
            }
            return nil
        }
        if iconRoles.contains(role) {
            if rect.width >= 22 && rect.width <= 150 && rect.height >= 22 && rect.height <= 150 {
                return .iconOrLogo
            }
            return nil
        }
        if interactiveRoles.contains(role) {
            // Compact square buttons act like icons; wide pills/buttons act like bouncy buttons
            if rect.width <= 54 && rect.height >= 24 && rect.height <= 56 {
                return .iconOrLogo
            }
            return .uiBox
        }
        // Compact Finder / toolbar groups that look like cards or icons
        if role == kAXGroupRole && rect.width >= 38 && rect.width <= 120 && rect.height >= 38 && rect.height <= 120 {
            return .iconOrLogo
        }
        return nil
    }

    private func childrenAttribute(_ element: AXUIElement) -> [AXUIElement]? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &ref) == .success else { return nil }
        return ref as? [AXUIElement]
    }

    private func elementLabel(_ element: AXUIElement) -> String? {
        let candidates: [CFString] = [
            kAXTitleAttribute as CFString,
            kAXDescriptionAttribute as CFString,
            kAXValueAttribute as CFString
        ]
        for attr in candidates {
            if let s = stringAttribute(element, attr)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                return s
            }
        }
        return nil
    }

    private func stringAttribute(_ element: AXUIElement, _ attribute: CFString) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value as? String
    }

    private func frameAttribute(_ element: AXUIElement, primaryHeight: Double) -> Rect2D? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posRef, let sizeRef,
              CFGetTypeID(posRef) == AXValueGetTypeID(),
              CFGetTypeID(sizeRef) == AXValueGetTypeID() else {
            return nil
        }

        var point = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(posRef as! AXValue, .cgPoint, &point),
              AXValueGetValue(sizeRef as! AXValue, .cgSize, &size) else {
            return nil
        }

        return Surface.convertQuartzToAppKit(
            quartzRect: Rect2D(x: Double(point.x), y: Double(point.y), width: Double(size.width), height: Double(size.height)),
            primaryScreenHeight: primaryHeight
        )
    }

    private func friendlyRoleName(_ kind: SurfaceKind) -> String {
        switch kind {
        case .uiBox:      return "Button"
        case .bar:        return "Bar"
        case .iconOrLogo: return "Icon"
        case .textLine:   return "Letters"
        default:          return "Box"
        }
    }
}
