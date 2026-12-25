import Foundation

/// A short autonomous task / mini-journey a Deskling sets for itself on the live desktop.
public struct DesklingQuest: Equatable, Sendable {
    public enum Kind: String, Sendable {
        case patrolSurface
        case leapToLowerSurface
        case leapToHigherSurface
        case climbToSurface
        case snackBreak
        case sneakyBathroom
        case bellySlideRun
        case cozyNap
        case inspectNewWindow
        case appReaction
        case greetBuddy
    }

    public let kind: Kind
    public let targetSurfaceID: String?
    public let targetPoint: Vec2?
    public let thoughtText: String
    public let duration: Double

    public init(
        kind: Kind,
        targetSurfaceID: String? = nil,
        targetPoint: Vec2? = nil,
        thoughtText: String,
        duration: Double = 4.0
    ) {
        self.kind = kind
        self.targetSurfaceID = targetSurfaceID
        self.targetPoint = targetPoint
        self.thoughtText = thoughtText
        self.duration = duration
    }
}

/// Autonomous decision-maker that observes live surfaces and crafts cute mini-journeys.
public struct JourneyPlanner: Sendable {
    private let physics = PhysicsEngine()

    public init() {}

    /// Picks the next journey for a Deskling given available windows, UI boxes, and desktop context.
    public func planNextQuest(
        for position: Vec2,
        currentSurface: Surface?,
        species: CharacterSpecies,
        surfaces: [Surface],
        newlyOpenedSurface: Surface?,
        context: DesktopContext,
        settings: DesklingSettings
    ) -> DesklingQuest {
        // 1. Newly opened window or box? Immediately start an exciting journey toward it!
        if let fresh = newlyOpenedSurface, fresh.id != currentSurface?.id {
            let targetX = clamp(
                fresh.midX + Double.random(in: -fresh.width * 0.28 ... fresh.width * 0.28),
                min: fresh.leftX + 16,
                max: max(fresh.leftX + 16, fresh.rightX - 16)
            )
            let target = Vec2(x: targetX, y: fresh.topY)
            return DesklingQuest(
                kind: .inspectNewWindow,
                targetSurfaceID: fresh.id,
                targetPoint: target,
                thoughtText: "Ooh! \(shortLabel(fresh.label)) ✨",
                duration: 5.5
            )
        }

        // 2. If user is idle for a long time or battery is low, take a cozy nap.
        if context.userIdleSeconds > 75 || (context.isBatteryLow && Double.random(in: 0...1) < 0.35) {
            return DesklingQuest(
                kind: .cozyNap,
                targetSurfaceID: currentSurface?.id,
                thoughtText: "Zzz...",
                duration: Double.random(in: 8.0...14.0)
            )
        }

        // Build weighted candidate journeys based on surroundings
        let otherSurfaces = surfaces.filter { $0.id != currentSurface?.id && $0.width >= 36 }
        let lowerBoxes = otherSurfaces.filter { $0.topY < position.y - 28 && $0.topY >= position.y - 460 }
        let higherBoxes = otherSurfaces.filter { $0.topY > position.y + 24 && $0.topY <= position.y + species.maxJumpHeight }
        let uiBoxes = otherSurfaces.filter { $0.kind == .uiBox }

        let roll = Double.random(in: 0...1)

        // 3. Jump from a higher box down to a lower box! (Signature fun move)
        if !lowerBoxes.isEmpty && roll < settings.energyMode.jumpProbability * 0.72 {
            if let chosen = pickReachableSurface(from: position, candidates: lowerBoxes, species: species) {
                let landingX = safeLedgeX(on: chosen)
                return DesklingQuest(
                    kind: .leapToLowerSurface,
                    targetSurfaceID: chosen.id,
                    targetPoint: Vec2(x: landingX, y: chosen.topY),
                    thoughtText: "Wheee! ↓",
                    duration: 3.5
                )
            }
        }

        // 4. Jump up to a higher box / button!
        if !higherBoxes.isEmpty && roll < settings.energyMode.jumpProbability * 1.15 {
            let preferred = uiBoxes.filter { higherBoxes.contains($0) }
            let pool = preferred.isEmpty ? higherBoxes : preferred
            if let chosen = pickReachableSurface(from: position, candidates: pool, species: species) {
                let landingX = safeLedgeX(on: chosen)
                return DesklingQuest(
                    kind: .leapToHigherSurface,
                    targetSurfaceID: chosen.id,
                    targetPoint: Vec2(x: landingX, y: chosen.topY),
                    thoughtText: "Up I go! ↑",
                    duration: 3.5
                )
            }
        }

        // 5. Eat food / roti on a box or window ledge!
        if roll < 0.56 {
            let snackSpot = (currentSurface?.kind == .uiBox || currentSurface?.kind == .windowTop)
                ? currentSurface
                : (uiBoxes.randomElement() ?? currentSurface)
            return DesklingQuest(
                kind: .snackBreak,
                targetSurfaceID: snackSpot?.id,
                targetPoint: snackSpot.map { Vec2(x: safeLedgeX(on: $0), y: $0.topY) },
                thoughtText: "Nom nom \(species.favoriteSnackName) 🍽️",
                duration: Double.random(in: 4.5...7.0)
            )
        }

        // 6. Cheeky sneaky bathroom off a box/window edge! (If enabled & elevated above floor)
        if settings.bathroomAnticsEnabled,
           let surf = currentSurface,
           surf.kind != .screenFloor,
           surf.width >= 48,
           roll < 0.67 {
            let useRightEdge = Bool.random()
            let edgeX = useRightEdge ? (surf.rightX - 10) : (surf.leftX + 10)
            return DesklingQuest(
                kind: .sneakyBathroom,
                targetSurfaceID: surf.id,
                targetPoint: Vec2(x: edgeX, y: surf.topY),
                thoughtText: "Don't look! 🫣",
                duration: Double.random(in: 3.4...4.8)
            )
        }

        // 7. App-aware reaction (coding laptop/glasses, music headphones, video popcorn)
        if settings.appReactionsEnabled && context.activeAppCategory != .general && roll < 0.78 {
            let thought: String
            switch context.activeAppCategory {
            case .coding:  thought = "Fixing bugs! 💻"
            case .music:   thought = "Vibing~ 🎵"
            case .video:   thought = "Popcorn time 🍿"
            case .writing: thought = "Nice notes ✍️"
            case .browser: thought = "Exploring! 🌐"
            case .general: thought = "Chilling ✨"
            }
            return DesklingQuest(
                kind: .appReaction,
                targetSurfaceID: currentSurface?.id,
                thoughtText: thought,
                duration: Double.random(in: 4.8...7.5)
            )
        }

        // 8. Species signature belly-slide on wide ledges
        if species.canBellySlide, let surf = currentSurface, surf.width >= 200, roll < 0.88 {
            let targetX = position.x < surf.midX ? (surf.rightX - 24) : (surf.leftX + 24)
            return DesklingQuest(
                kind: .bellySlideRun,
                targetSurfaceID: surf.id,
                targetPoint: Vec2(x: targetX, y: surf.topY),
                thoughtText: "Weee slide! 🧊",
                duration: 3.2
            )
        }

        // 9. Cozy nap or patrol current ledge
        if roll < 0.93 {
            return DesklingQuest(
                kind: .cozyNap,
                targetSurfaceID: currentSurface?.id,
                thoughtText: "Quick nap~ 💤",
                duration: Double.random(in: 5.5...9.5)
            )
        }

        if let surf = currentSurface {
            let destX = safeLedgeX(on: surf)
            return DesklingQuest(
                kind: .patrolSurface,
                targetSurfaceID: surf.id,
                targetPoint: Vec2(x: destX, y: surf.topY),
                thoughtText: "Strolling~",
                duration: Double.random(in: 3.0...5.5)
            )
        }

        return DesklingQuest(
            kind: .patrolSurface,
            thoughtText: "Exploring!",
            duration: 3.5
        )
    }

    private func pickReachableSurface(
        from origin: Vec2,
        candidates: [Surface],
        species: CharacterSpecies
    ) -> Surface? {
        let shuffled = candidates.shuffled()
        for candidate in shuffled {
            let target = Vec2(x: safeLedgeX(on: candidate), y: candidate.topY)
            if physics.computeJumpVelocity(from: origin, to: target, species: species) != nil {
                return candidate
            }
        }
        return nil
    }

    private func safeLedgeX(on surface: Surface) -> Double {
        let pad = min(22.0, surface.width * 0.22)
        let low = surface.leftX + pad
        let high = max(low, surface.rightX - pad)
        return Double.random(in: low...high)
    }

    private func shortLabel(_ label: String) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= 14 { return trimmed }
        return String(trimmed.prefix(13)) + "…"
    }

    private func clamp(_ value: Double, min low: Double, max high: Double) -> Double {
        Swift.min(Swift.max(value, low), high)
    }
}
