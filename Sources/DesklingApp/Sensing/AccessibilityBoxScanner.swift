import AppKit
import ApplicationServices
import DesklingCore

/// Uses macOS Accessibility API (AXUIElement) to sense buttons, search bars, toolbars, and UI boxes
/// inside the frontmost window so Desklings can sit on buttons and leap between boxes!
@MainActor
final class AccessibilityBoxScanner {
    private let interestingRoles: Set<String> = [
        kAXButtonRole as String,
        kAXTextFieldRole as String,
        kAXToolbarRole as String,
        kAXPopUpButtonRole as String,
        kAXCheckBoxRole as String,
        kAXRadioGroupRole as String,
        kAXGroupRole as String,
        "AXSearchField",
        "AXTabGroup"
    ]

    /// True if the user has granted macOS Accessibility permission to Deskling.
    static var isAccessibilityAuthorized: Bool {
        AXIsProcessTrusted()
    }

    /// Prompts macOS System Settings Accessibility permission dialog when requested by the user.
    static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Scans up to `maxBoxes` interactive UI elements inside the active app's focused window.
    func scanFrontmostAppBoxes(screenFrame: NSRect, maxBoxes: Int = 14) -> [Surface] {
        guard Self.isAccessibilityAuthorized else { return [] }
        guard let frontApp = NSWorkspace.shared.frontmostApplication,
              frontApp.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            return []
        }

        let appElement = AXUIElementCreateApplication(frontApp.processIdentifier)
        var focusedWindowRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindowRef) == .success,
              let focusedWindowRef,
              CFGetTypeID(focusedWindowRef) == AXUIElementGetTypeID() else {
            return []
        }

        let windowElement = focusedWindowRef as! AXUIElement
        let primaryHeight = Double(NSScreen.screens.first?.frame.height ?? screenFrame.height)

        var collected: [Surface] = []
        var visitedNodes = 0
        let maxNodesToVisit = 160

        func traverse(_ element: AXUIElement, depth: Int) {
            guard depth <= 5, collected.count < maxBoxes, visitedNodes < maxNodesToVisit else { return }
            visitedNodes += 1

            let role = stringAttribute(element, kAXRoleAttribute as CFString) ?? ""
            if interestingRoles.contains(role), let rect = frameAttribute(element, primaryHeight: primaryHeight) {
                // Keep nicely sized interactive buttons/search bars/cards (neither microscopic nor whole window)
                if rect.width >= 38 && rect.width <= 460 && rect.height >= 18 && rect.height <= 140 {
                    let title = stringAttribute(element, kAXTitleAttribute as CFString)
                        ?? stringAttribute(element, kAXDescriptionAttribute as CFString)
                        ?? friendlyRoleName(role)
                    let boxID = "ax-\(frontApp.processIdentifier)-\(Int(rect.x))-\(Int(rect.y))-\(Int(rect.width))"
                    if !collected.contains(where: { $0.id == boxID }) {
                        collected.append(Surface(
                            id: boxID,
                            kind: .uiBox,
                            frame: rect,
                            label: title,
                            isFrontmost: true
                        ))
                    }
                }
            }

            var childrenRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenRef) == .success,
                  let children = childrenRef as? [AXUIElement] else {
                return
            }

            for child in children.prefix(24) {
                if collected.count >= maxBoxes || visitedNodes >= maxNodesToVisit { break }
                traverse(child, depth: depth + 1)
            }
        }

        traverse(windowElement, depth: 0)
        return collected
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

    private func friendlyRoleName(_ role: String) -> String {
        switch role {
        case kAXButtonRole as String:    return "Button"
        case kAXTextFieldRole as String: return "Search Box"
        case kAXToolbarRole as String:   return "Toolbar"
        default:                         return "Box"
        }
    }
}
