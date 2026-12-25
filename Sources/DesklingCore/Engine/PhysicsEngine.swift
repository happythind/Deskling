import Foundation

/// Pure Swift 2D physics solver operating in AppKit coordinates (+Y points UP).
public struct PhysicsEngine: Sendable {
    public static let gravity: Double = -1100.0
    public static let parachuteTerminalVelocity: Double = -135.0
    public static let naturalGlideTerminalVelocity: Double = -165.0
    public static let maxFallVelocity: Double = -920.0
    public static let parachuteTriggerHeight: Double = 165.0

    public init() {}

    /// Solves a smooth ballistic jump velocity from `start` (feet) to `target` (feet).
    /// Returns `nil` if the target is completely unreachable for the given species.
    public func computeJumpVelocity(
        from start: Vec2,
        to target: Vec2,
        species: CharacterSpecies
    ) -> Vec2? {
        let dx = target.x - start.x
        let dy = target.y - start.y
        let g = abs(Self.gravity)

        // Generous vertical jump reach so Desklings easily hop from Dock up to desktop icons, bars & windows!
        let verticalCap = max(species.maxJumpHeight * 2.1, 360.0)
        if dy > verticalCap {
            return nil
        }

        // Desired apex height above the higher of start/target
        let clearance = min(max(34.0, abs(dx) * 0.14), 105.0)
        let apexY = max(start.y, target.y) + clearance
        let riseHeight = max(apexY - start.y, 24.0)
        let fallHeight = max(apexY - target.y, 12.0)

        let vy = sqrt(2.0 * g * riseHeight)
        let timeUp = vy / g
        let timeDown = sqrt(2.0 * fallHeight / g)
        let totalTime = max(timeUp + timeDown, 0.24)

        let vx = dx / totalTime

        // Reject unrealistically fast horizontal launches
        let maxHorizontalSpeed = max(species.walkSpeed * 8.5, 560.0)
        if abs(vx) > maxHorizontalSpeed {
            return nil
        }

        return Vec2(x: vx, y: vy)
    }

    /// Finds the highest valid surface top ledge that the actor's feet crossed while moving downward
    /// from `previousY` to `nextY` at horizontal coordinate `x`.
    public func findLandingSurface(
        x: Double,
        previousY: Double,
        nextY: Double,
        surfaces: [Surface],
        ignoredSurfaceID: String? = nil,
        footHalfWidth: Double = 12.0
    ) -> Surface? {
        guard nextY <= previousY else { return nil }

        var bestSurface: Surface?
        var bestY = -Double.infinity

        for surface in surfaces {
            if surface.id == ignoredSurfaceID { continue }
            guard surface.width >= 16 else { continue }

            let withinX = (x + footHalfWidth) >= surface.leftX && (x - footHalfWidth) <= surface.rightX
            guard withinX else { continue }

            let ledgeY = surface.topY
            // Crossed from above (with tiny 4pt tolerance for snapping)
            if previousY >= ledgeY - 4.0 && nextY <= ledgeY + 2.0 {
                if ledgeY > bestY {
                    bestY = ledgeY
                    bestSurface = surface
                }
            }
        }
        return bestSurface
    }

    /// Checks whether a point is still supported by the given surface.
    public func isSupported(
        x: Double,
        y: Double,
        by surface: Surface,
        toleranceY: Double = 8.0,
        footMargin: Double = 6.0
    ) -> Bool {
        let onX = x >= (surface.leftX - footMargin) && x <= (surface.rightX + footMargin)
        let onY = abs(y - surface.topY) <= toleranceY
        return onX && onY
    }

    /// Finds the nearest surface underneath a given X coordinate (for judging drop height).
    public func surfaceDirectlyBelow(
        x: Double,
        y: Double,
        surfaces: [Surface]
    ) -> Surface? {
        var best: Surface?
        var bestY = -Double.infinity
        for surface in surfaces {
            guard x >= surface.leftX && x <= surface.rightX else { continue }
            if surface.topY < y - 6.0 && surface.topY > bestY {
                bestY = surface.topY
                best = surface
            }
        }
        return best
    }
}
