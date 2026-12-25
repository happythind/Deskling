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
        // v1.1 Creative & Hilarious Quests
        case chaiBreak
        case detectiveScan
        case paintDoodle
        case discoParty
        case miniWorkout
        case ledgeFishing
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

/// Autonomous decision-maker that observes live surfaces and crafts cute, funny mini-journeys.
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
                thoughtText: "Zzz…",
                duration: Double.random(in: 8.0...14.0)
            )
        }

        let otherSurfaces = surfaces.filter { $0.id != currentSurface?.id && $0.width >= 36 }
        let lowerBoxes = otherSurfaces.filter { $0.topY < position.y - 28 && $0.topY >= position.y - 460 }
        let higherBoxes = otherSurfaces.filter { $0.topY > position.y + 24 && $0.topY <= position.y + species.maxJumpHeight }
        let uiBoxes = otherSurfaces.filter { $0.kind == .uiBox }

        let roll = Double.random(in: 0...1)

        // 3. Jump from a higher box down to a lower box!
        if !lowerBoxes.isEmpty && roll < settings.energyMode.jumpProbability * 0.65 {
            if let chosen = pickReachableSurface(from: position, candidates: lowerBoxes, species: species) {
                let landingX = safeLedgeX(on: chosen)
                return DesklingQuest(
                    kind: .leapToLowerSurface,
                    targetSurfaceID: chosen.id,
                    targetPoint: Vec2(x: landingX, y: chosen.topY),
                    thoughtText: "Wheee! Jumping down",
                    duration: 3.5
                )
            }
        }

        // 4. Jump up to a higher box / button!
        if !higherBoxes.isEmpty && roll < settings.energyMode.jumpProbability * 1.05 {
            let preferred = uiBoxes.filter { higherBoxes.contains($0) }
            let pool = preferred.isEmpty ? higherBoxes : preferred
            if let chosen = pickReachableSurface(from: position, candidates: pool, species: species) {
                let landingX = safeLedgeX(on: chosen)
                return DesklingQuest(
                    kind: .leapToHigherSurface,
                    targetSurfaceID: chosen.id,
                    targetPoint: Vec2(x: landingX, y: chosen.topY),
                    thoughtText: "Hopping up! ✨",
                    duration: 3.5
                )
            }
        }

        // 5. Creative & Hilarious Antics Rotation!
        let funRoll = Double.random(in: 0...1)

        // 5a. Steaming Chai Break ☕
        if funRoll < 0.14 {
            return DesklingQuest(
                kind: .chaiBreak,
                targetSurfaceID: currentSurface?.id,
                thoughtText: "Chai time! ☕",
                duration: Double.random(in: 4.5...6.5)
            )
        }

        // 5b. Sudden Mini Disco / Bhangra Dance Party 🪩
        if funRoll < 0.27 {
            return DesklingQuest(
                kind: .discoParty,
                targetSurfaceID: currentSurface?.id,
                thoughtText: "Balle balle! 🪩",
                duration: Double.random(in: 4.8...7.0)
            )
        }

        // 5c. Fishing off the window edge 🎣
        if let surf = currentSurface, surf.kind != .screenFloor, surf.width >= 60, funRoll < 0.40 {
            let rightEdge = Bool.random()
            let edgeX = rightEdge ? (surf.rightX - 12) : (surf.leftX + 12)
            return DesklingQuest(
                kind: .ledgeFishing,
                targetSurfaceID: surf.id,
                targetPoint: Vec2(x: edgeX, y: surf.topY),
                thoughtText: "Gone fishing! 🎣",
                duration: Double.random(in: 5.5...7.5)
            )
        }

        // 5d. Detective magnifying glass inspection 🔍
        if funRoll < 0.52 {
            let label = currentSurface.map { shortLabel($0.label) } ?? "pixels"
            return DesklingQuest(
                kind: .detectiveScan,
                targetSurfaceID: currentSurface?.id,
                thoughtText: "Inspecting \(label) 🔍",
                duration: Double.random(in: 4.2...6.0)
            )
        }

        // 5e. Mini Gym Workout (Push-ups!) 💪
        if funRoll < 0.62 {
            return DesklingQuest(
                kind: .miniWorkout,
                targetSurfaceID: currentSurface?.id,
                thoughtText: "1… 2… 3… 💪",
                duration: Double.random(in: 4.4...6.0)
            )
        }

        // 5f. Mini Ledge Art / Painting 🎨
        if funRoll < 0.72 {
            return DesklingQuest(
                kind: .paintDoodle,
                targetSurfaceID: currentSurface?.id,
                thoughtText: "Masterpiece! 🎨",
                duration: Double.random(in: 4.5...6.2)
            )
        }

        // 5g. Eat food / roti on a box or window ledge 🍽️
        if funRoll < 0.82 {
            let snackSpot = (currentSurface?.kind == .uiBox || currentSurface?.kind == .windowTop)
                ? currentSurface
                : (uiBoxes.randomElement() ?? currentSurface)
            return DesklingQuest(
                kind: .snackBreak,
                targetSurfaceID: snackSpot?.id,
                targetPoint: snackSpot.map { Vec2(x: safeLedgeX(on: $0), y: $0.topY) },
                thoughtText: "Nom \(species.favoriteSnackName) 🍽️",
                duration: Double.random(in: 4.5...6.8)
            )
        }

        // 5h. Cheeky sneaky bathroom off a box/window edge 🫣
        if settings.bathroomAnticsEnabled,
           let surf = currentSurface,
           surf.kind != .screenFloor,
           surf.width >= 48,
           funRoll < 0.89 {
            let useRightEdge = Bool.random()
            let edgeX = useRightEdge ? (surf.rightX - 10) : (surf.leftX + 10)
            return DesklingQuest(
                kind: .sneakyBathroom,
                targetSurfaceID: surf.id,
                targetPoint: Vec2(x: edgeX, y: surf.topY),
                thoughtText: "Don't look! 🫣",
                duration: Double.random(in: 3.4...4.6)
            )
        }

        // 6. App-aware reaction (coding laptop/glasses, music headphones, video popcorn)
        if settings.appReactionsEnabled && context.activeAppCategory != .general && funRoll < 0.94 {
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
                duration: Double.random(in: 4.8...7.2)
            )
        }

        // 7. Species signature belly-slide on wide ledges
        if species.canBellySlide, let surf = currentSurface, surf.width >= 190 {
            let targetX = position.x < surf.midX ? (surf.rightX - 24) : (surf.leftX + 24)
            return DesklingQuest(
                kind: .bellySlideRun,
                targetSurfaceID: surf.id,
                targetPoint: Vec2(x: targetX, y: surf.topY),
                thoughtText: "Weee slide! 🧊",
                duration: 3.2
            )
        }

        // 8. Patrol current ledge
        if let surf = currentSurface {
            let destX = safeLedgeX(on: surf)
            return DesklingQuest(
                kind: .patrolSurface,
                targetSurfaceID: surf.id,
                targetPoint: Vec2(x: destX, y: surf.topY),
                thoughtText: "Strolling~",
                duration: Double.random(in: 3.0...5.0)
            )
        }

        return DesklingQuest(
            kind: .cozyNap,
            thoughtText: "Quick nap~ 💤",
            duration: 5.5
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
