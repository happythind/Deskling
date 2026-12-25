import Foundation

/// Lightweight 2D geometry types independent of AppKit/CoreGraphics so DesklingCore stays pure Swift.
public struct Vec2: Equatable, Codable, Sendable {
    public var x: Double
    public var y: Double

    public static let zero = Vec2(x: 0, y: 0)

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distance(to other: Vec2) -> Double {
        hypot(other.x - x, other.y - y)
    }
}

public struct Rect2D: Equatable, Codable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var minX: Double { x }
    public var maxX: Double { x + width }
    public var minY: Double { y }
    public var maxY: Double { y + height }
    public var midX: Double { x + width * 0.5 }
    public var midY: Double { y + height * 0.5 }

    public func contains(_ point: Vec2) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }

    public func intersects(_ other: Rect2D) -> Bool {
        minX < other.maxX && maxX > other.minX && minY < other.maxY && maxY > other.minY
    }
}

/// Shape-aware category of a live macOS desktop surface so Desklings interact differently
/// with buttons, wide bars, logos/icons, text/letters, windows, and the Dock!
/// Coordinate space inside DesklingCore is **AppKit screen space** (origin at bottom-left, +Y pointing UP).
public enum SurfaceKind: String, Codable, Sendable {
    case screenFloor
    case dock
    case windowTop
    case uiBox       // Buttons, switches, pills — Desklings bounce & sit on them!
    case bar         // Search bars, toolbars, wide nav bars — Desklings slide/skate across them!
    case iconOrLogo  // Desktop icons, app/web logos, thumbnails — Desklings perch & hug them!
    case textLine    // Headings, words, links — Desklings grab & hang/swing from the letters!
}

/// A climbable / walkable / hangable platform derived from live macOS windows, icons, bars, logos, and text.
public struct Surface: Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: SurfaceKind
    /// Full bounding box of the window or UI element in AppKit coordinates (+Y up).
    public let frame: Rect2D
    /// Human-readable label (e.g., "Safari", "Submit Button", "Logo", "Heading").
    public let label: String
    /// Window identifier if backed by a macOS window.
    public let windowID: Int?
    /// True if this surface belongs to the currently active/focused application.
    public let isFrontmost: Bool

    public init(
        id: String,
        kind: SurfaceKind,
        frame: Rect2D,
        label: String,
        windowID: Int? = nil,
        isFrontmost: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.frame = frame
        self.label = label
        self.windowID = windowID
        self.isFrontmost = isFrontmost
    }

    /// Y coordinate of the walkable top ledge (+Y points up).
    public var topY: Double { frame.maxY }
    /// Y coordinate of the underside edge (used when Desklings grab & hang from letters or bars!).
    public var bottomY: Double { frame.minY }
    public var leftX: Double { frame.minX }
    public var rightX: Double { frame.maxX }
    public var midX: Double { frame.midX }
    public var width: Double { frame.width }
    public var height: Double { frame.height }

    /// Whether a Deskling can playfully grab & hang underneath this surface (text lines, bars, windows).
    public var isHangable: Bool {
        switch kind {
        case .textLine, .bar, .windowTop: return width >= 36 && bottomY > 70
        default: return false
        }
    }

    /// Converts a macOS Quartz/CGWindowList rectangle (origin top-left, +Y down) into AppKit space (+Y up).
    public static func convertQuartzToAppKit(
        quartzRect: Rect2D,
        primaryScreenHeight: Double
    ) -> Rect2D {
        let appKitY = primaryScreenHeight - quartzRect.y - quartzRect.height
        return Rect2D(
            x: quartzRect.x,
            y: appKitY,
            width: quartzRect.width,
            height: quartzRect.height
        )
    }
}
