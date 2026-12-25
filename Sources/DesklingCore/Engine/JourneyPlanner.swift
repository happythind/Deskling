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
        // v1.2 Shape-Aware UI Toy Quests
        case hangOnLetters
        case slideOnBar
        case bounceOnButton
        case hugIconLogo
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

/// Autonomous decision-maker that actively seeks out buttons, icons, logos, bars, letters, and windows
/// and treats every UI shape like a playful toy!
public struct JourneyPlanner: Sendable {
    private let physics = PhysicsEngine()

    public init() {}

    public func planNextQuest(
        for position: Vec2,
        currentSurface: Surface?,
        species: CharacterSpecies,
        surfaces: [Surface],
        newlyOpenedSurface: Surface?,
        context: DesktopContext,
        settings: DesklingSettings
    ) -> DesklingQuest {
        // 1. Newly opened window or box? Immediately jump over to inspect it!
        if let fresh = newlyOpenedSurface, fresh.id != currentSurface?.id {
            let target = Vec2(x: safeLedgeX(on: fresh), y: fresh.topY)
            return DesklingQuest(
                kind: .inspectNewWindow,
                targetSurfaceID: fresh.id,
                targetPoint: target,
                thoughtText: "Ooh! \(shortLabel(fresh.label)) ✨",
                duration: 5.0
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

        // Categorize available desktop toys around us
        let otherToys = surfaces.filter {
            $0.id != currentSurface?.id && $0.kind != .screenFloor && $0.width >= 20
        }
        let uiTargets = otherToys.filter { $0.kind == .uiBox || $0.kind == .bar || $0.kind == .iconOrLogo || $0.kind == .textLine }
        let hangableLetters = otherToys.filter { $0.kind == .textLine && $0.isHangable }
        let bars = otherToys.filter { $0.kind == .bar }
        let iconsAndLogos = otherToys.filter { $0.kind == .iconOrLogo }
        let buttons = otherToys.filter { $0.kind == .uiBox }
        let lowerBoxes = otherToys.filter { $0.topY < position.y - 24 && $0.topY >= position.y - 520 }
        let higherBoxes = otherToys.filter { $0.topY > position.y + 20 && $0.topY <= position.y + 400 }

        // If currently stuck on the Dock or screen floor and there are elevated icons/buttons/bars/windows,
        // STRONGLY prefer jumping UP onto them so Desklings actively explore the whole desktop!
        let onBottom = (currentSurface == nil || currentSurface?.kind == .dock || currentSurface?.kind == .screenFloor)
        let jumpBoost = onBottom ? 0.72 : settings.energyMode.jumpProbability
        let roll = Double.random(in: 0...1)

        // 3. Play with shape-specific targets directly (hang from letters, slide on bars, hug logos, bounce buttons!)
        if roll < jumpBoost {
            // 3a. Hang & swing from letters / headings!
            if !hangableLetters.isEmpty && Double.random(in: 0...1) < 0.32 {
                if let chosen = pickReachableSurface(from: position, candidates: hangableLetters, species: species) {
                    return DesklingQuest(
                        kind: .hangOnLetters,
                        targetSurfaceID: chosen.id,
                        targetPoint: Vec2(x: safeLedgeX(on: chosen), y: chosen.topY),
                        thoughtText: "Hanging on letters! 🐒",
                        duration: Double.random(in: 4.0...6.2)
                    )
                }
            }

            // 3b. Slide across a wide search bar / toolbar!
            if !bars.isEmpty && Double.random(in: 0...1) < 0.35 {
                if let chosen = pickReachableSurface(from: position, candidates: bars, species: species) {
                    return DesklingQuest(
                        kind: .slideOnBar,
                        targetSurfaceID: chosen.id,
                        targetPoint: Vec2(x: chosen.leftX + min(24, chosen.width * 0.2), y: chosen.topY),
                        thoughtText: "Bar slide! 🛹",
                        duration: Double.random(in: 3.4...4.8)
                    )
                }
            }

            // 3c. Hop onto an icon or logo and hug/perch on it!
            if !iconsAndLogos.isEmpty && Double.random(in: 0...1) < 0.42 {
                if let chosen = pickReachableSurface(from: position, candidates: iconsAndLogos, species: species) {
                    return DesklingQuest(
                        kind: .hugIconLogo,
                        targetSurfaceID: chosen.id,
                        targetPoint: Vec2(x: chosen.midX, y: chosen.topY),
                        thoughtText: "Ooh \(shortLabel(chosen.label))! ⭐",
                        duration: Double.random(in: 3.8...5.6)
                    )
                }
            }

            // 3d. Trampoline bounce on a button!
            if !buttons.isEmpty && Double.random(in: 0...1) < 0.45 {
                if let chosen = pickReachableSurface(from: position, candidates: buttons, species: species) {
                    return DesklingQuest(
                        kind: .bounceOnButton,
                        targetSurfaceID: chosen.id,
                        targetPoint: Vec2(x: chosen.midX, y: chosen.topY),
                        thoughtText: "Boing on \(shortLabel(chosen.label))! 🟢",
                        duration: Double.random(in: 3.6...5.2)
                    )
                }
            }

            // 3e. Jump from higher box down to lower box OR up to any reachable UI element/window!
            let pool: [Surface] = !uiTargets.isEmpty ? uiTargets : (onBottom ? higherBoxes : (lowerBoxes.isEmpty ? higherBoxes : lowerBoxes))
            if let chosen = pickReachableSurface(from: position, candidates: pool, species: species) {
                let goingDown = chosen.topY < position.y - 16
                return DesklingQuest(
                    kind: goingDown ? .leapToLowerSurface : .leapToHigherSurface,
                    targetSurfaceID: chosen.id,
                    targetPoint: Vec2(x: safeLedgeX(on: chosen), y: chosen.topY),
                    thoughtText: goingDown ? "Wheee! Jumping down" : "Hopping to \(shortLabel(chosen.label))!",
                    duration: 3.5
                )
            }
        }

        // 4. Shape-aware immediate play on the CURRENT surface!
        if let surf = currentSurface {
            if surf.kind == .textLine && surf.isHangable && Double.random(in: 0...1) < 0.45 {
                return DesklingQuest(
                    kind: .hangOnLetters,
                    targetSurfaceID: surf.id,
                    thoughtText: "Swinging on words! 🐒",
                    duration: Double.random(in: 4.0...6.0)
                )
            }
            if surf.kind == .bar && surf.width >= 120 && Double.random(in: 0...1) < 0.45 {
                let destX = position.x < surf.midX ? (surf.rightX - 18) : (surf.leftX + 18)
                return DesklingQuest(
                    kind: .slideOnBar,
                    targetSurfaceID: surf.id,
                    targetPoint: Vec2(x: destX, y: surf.topY),
                    thoughtText: "Bar surf! 🛹",
                    duration: 3.2
                )
            }
            if surf.kind == .uiBox && Double.random(in: 0...1) < 0.40 {
                return DesklingQuest(
                    kind: .bounceOnButton,
                    targetSurfaceID: surf.id,
                    thoughtText: "Button trampoline! 🟢",
                    duration: Double.random(in: 3.2...4.8)
                )
            }
            if surf.kind == .iconOrLogo && Double.random(in: 0...1) < 0.45 {
                return DesklingQuest(
                    kind: .hugIconLogo,
                    targetSurfaceID: surf.id,
                    thoughtText: "My shiny icon! ⭐",
                    duration: Double.random(in: 3.8...5.5)
                )
            }
        }

        // 5. Creative & Hilarious Antics Rotation!
        let funRoll = Double.random(in: 0...1)

        if funRoll < 0.14 {
            return DesklingQuest(kind: .chaiBreak, targetSurfaceID: currentSurface?.id, thoughtText: "Chai time! ☕", duration: Double.random(in: 4.5...6.2))
        }
        if funRoll < 0.27 {
            return DesklingQuest(kind: .discoParty, targetSurfaceID: currentSurface?.id, thoughtText: "Balle balle! 🪩", duration: Double.random(in: 4.8...6.8))
        }
        if let surf = currentSurface, surf.kind != .screenFloor, surf.width >= 56, funRoll < 0.40 {
            let edgeX = Bool.random() ? (surf.rightX - 12) : (surf.leftX + 12)
            return DesklingQuest(kind: .ledgeFishing, targetSurfaceID: surf.id, targetPoint: Vec2(x: edgeX, y: surf.topY), thoughtText: "Gone fishing! 🎣", duration: Double.random(in: 5.4...7.2))
        }
        if funRoll < 0.52 {
            let label = currentSurface.map { shortLabel($0.label) } ?? "pixels"
            return DesklingQuest(kind: .detectiveScan, targetSurfaceID: currentSurface?.id, thoughtText: "Inspecting \(label) 🔍", duration: Double.random(in: 4.0...5.8))
        }
        if funRoll < 0.62 {
            return DesklingQuest(kind: .miniWorkout, targetSurfaceID: currentSurface?.id, thoughtText: "1… 2… 3… 💪", duration: Double.random(in: 4.2...5.8))
        }
        if funRoll < 0.72 {
            return DesklingQuest(kind: .paintDoodle, targetSurfaceID: currentSurface?.id, thoughtText: "Masterpiece! 🎨", duration: Double.random(in: 4.4...6.0))
        }
        if funRoll < 0.82 {
            return DesklingQuest(kind: .snackBreak, targetSurfaceID: currentSurface?.id, thoughtText: "Nom \(species.favoriteSnackName) 🍽️", duration: Double.random(in: 4.4...6.4))
        }
        if settings.bathroomAnticsEnabled, let surf = currentSurface, surf.kind != .screenFloor, surf.width >= 44, funRoll < 0.89 {
            let edgeX = Bool.random() ? (surf.rightX - 10) : (surf.leftX + 10)
            return DesklingQuest(kind: .sneakyBathroom, targetSurfaceID: surf.id, targetPoint: Vec2(x: edgeX, y: surf.topY), thoughtText: "Don't look! 🫣", duration: Double.random(in: 3.4...4.6))
        }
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
            return DesklingQuest(kind: .appReaction, targetSurfaceID: currentSurface?.id, thoughtText: thought, duration: Double.random(in: 4.6...6.8))
        }
        if species.canBellySlide, let surf = currentSurface, surf.width >= 180 {
            let targetX = position.x < surf.midX ? (surf.rightX - 24) : (surf.leftX + 24)
            return DesklingQuest(kind: .bellySlideRun, targetSurfaceID: surf.id, targetPoint: Vec2(x: targetX, y: surf.topY), thoughtText: "Weee slide! 🧊", duration: 3.2)
        }
        if let surf = currentSurface {
            return DesklingQuest(kind: .patrolSurface, targetSurfaceID: surf.id, targetPoint: Vec2(x: safeLedgeX(on: surf), y: surf.topY), thoughtText: "Strolling~", duration: Double.random(in: 2.8...4.6))
        }
        return DesklingQuest(kind: .cozyNap, thoughtText: "Quick nap~ 💤", duration: 5.0)
    }

    private func pickReachableSurface(
        from origin: Vec2,
        candidates: [Surface],
        species: CharacterSpecies
    ) -> Surface? {
        for candidate in candidates.shuffled() {
            let target = Vec2(x: safeLedgeX(on: candidate), y: candidate.topY)
            if physics.computeJumpVelocity(from: origin, to: target, species: species) != nil {
                return candidate
            }
        }
        return nil
    }

    private func safeLedgeX(on surface: Surface) -> Double {
        let pad = min(18.0, surface.width * 0.22)
        let low = surface.leftX + pad
        let high = max(low, surface.rightX - pad)
        return Double.random(in: low...high)
    }

    private func shortLabel(_ label: String) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "box" }
        if trimmed.count <= 14 { return trimmed }
        return String(trimmed.prefix(13)) + "…"
    }
}
