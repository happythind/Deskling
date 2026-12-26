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
        // v2.0 Screen Swim, Portal Warp, Cliff Peek & Cursor Chase
        case swimAcrossScreen
        case portalWarp
        case cliffPeek
        case chaseCursor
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

/// Autonomous decision-maker with full English/Punjabi phrasing, cliff-edge awareness,
/// live cursor/typing reactions, swimming, portals, and shape-aware toy exploration.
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
        let lang = settings.language

        // 1. Newly opened window or box? Immediately jump over to inspect it!
        if let fresh = newlyOpenedSurface, fresh.id != currentSurface?.id {
            let target = Vec2(x: safeLedgeX(on: fresh), y: fresh.topY)
            return DesklingQuest(
                kind: .inspectNewWindow,
                targetSurfaceID: fresh.id,
                targetPoint: target,
                thoughtText: DesklingStrings.text(.newWindow(label: shortLabel(fresh.label)), language: lang),
                duration: 5.0
            )
        }

        // 2. React to live user display activity (fast typing or playful cursor chase!)
        if settings.reactToCursorAndTyping {
            if context.isTypingFast && Double.random(in: 0...1) < 0.45 {
                return DesklingQuest(
                    kind: .appReaction,
                    targetSurfaceID: currentSurface?.id,
                    thoughtText: DesklingStrings.text(.fastTyping, language: lang),
                    duration: 4.5
                )
            }
            if context.cursorSpeed > 420 && position.distance(to: context.cursorPosition) < 340 && Double.random(in: 0...1) < 0.35 {
                return DesklingQuest(
                    kind: .chaseCursor,
                    targetSurfaceID: currentSurface?.id,
                    targetPoint: context.cursorPosition,
                    thoughtText: DesklingStrings.text(.cursorChase, language: lang),
                    duration: 3.0
                )
            }
        }

        // 3. Long idle or low battery -> cozy nap
        if context.userIdleSeconds > 75 || (context.isBatteryLow && Double.random(in: 0...1) < 0.35) {
            return DesklingQuest(
                kind: .cozyNap,
                targetSurfaceID: currentSurface?.id,
                thoughtText: DesklingStrings.text(.napTime, language: lang),
                duration: Double.random(in: 8.0...14.0)
            )
        }

        let otherToys = surfaces.filter {
            $0.id != currentSurface?.id && $0.kind != .screenFloor && $0.width >= 20
        }
        let uiTargets = otherToys.filter { $0.kind == .uiBox || $0.kind == .bar || $0.kind == .iconOrLogo || $0.kind == .textLine }
        let hangableLetters = otherToys.filter { $0.kind == .textLine && $0.isHangable }
        let bars = otherToys.filter { $0.kind == .bar }
        let iconsAndLogos = otherToys.filter { $0.kind == .iconOrLogo }
        let buttons = otherToys.filter { $0.kind == .uiBox }
        let lowerBoxes = otherToys.filter { $0.topY < position.y - 24 && $0.topY >= position.y - 540 }
        let higherBoxes = otherToys.filter { $0.topY > position.y + 20 && $0.topY <= position.y + 420 }

        // Strongly encourage hopping UP off the Dock/floor onto windows, buttons, bars & text!
        let onBottom = (currentSurface == nil || currentSurface?.kind == .dock || currentSurface?.kind == .screenFloor)
        let jumpBoost = onBottom ? 0.78 : settings.energyMode.jumpProbability
        let roll = Double.random(in: 0...1)

        if roll < jumpBoost {
            if !hangableLetters.isEmpty && Double.random(in: 0...1) < 0.32 {
                if let chosen = pickReachableSurface(from: position, candidates: hangableLetters, species: species) {
                    return DesklingQuest(
                        kind: .hangOnLetters,
                        targetSurfaceID: chosen.id,
                        targetPoint: Vec2(x: safeLedgeX(on: chosen), y: chosen.topY),
                        thoughtText: DesklingStrings.text(.hangLetters, language: lang),
                        duration: Double.random(in: 4.0...6.2)
                    )
                }
            }
            if !bars.isEmpty && Double.random(in: 0...1) < 0.36 {
                if let chosen = pickReachableSurface(from: position, candidates: bars, species: species) {
                    return DesklingQuest(
                        kind: .slideOnBar,
                        targetSurfaceID: chosen.id,
                        targetPoint: Vec2(x: chosen.leftX + min(24, chosen.width * 0.2), y: chosen.topY),
                        thoughtText: DesklingStrings.text(.barSlide, language: lang),
                        duration: Double.random(in: 3.4...4.8)
                    )
                }
            }
            if !iconsAndLogos.isEmpty && Double.random(in: 0...1) < 0.42 {
                if let chosen = pickReachableSurface(from: position, candidates: iconsAndLogos, species: species) {
                    return DesklingQuest(
                        kind: .hugIconLogo,
                        targetSurfaceID: chosen.id,
                        targetPoint: Vec2(x: chosen.midX, y: chosen.topY),
                        thoughtText: DesklingStrings.text(.hugIcon, language: lang),
                        duration: Double.random(in: 3.8...5.6)
                    )
                }
            }
            if !buttons.isEmpty && Double.random(in: 0...1) < 0.44 {
                if let chosen = pickReachableSurface(from: position, candidates: buttons, species: species) {
                    return DesklingQuest(
                        kind: .bounceOnButton,
                        targetSurfaceID: chosen.id,
                        targetPoint: Vec2(x: chosen.midX, y: chosen.topY),
                        thoughtText: DesklingStrings.text(.buttonBounce, language: lang),
                        duration: Double.random(in: 3.6...5.2)
                    )
                }
            }

            let pool: [Surface] = !uiTargets.isEmpty ? uiTargets : (onBottom ? higherBoxes : (lowerBoxes.isEmpty ? higherBoxes : lowerBoxes))
            if let chosen = pickReachableSurface(from: position, candidates: pool, species: species) {
                let goingDown = chosen.topY < position.y - 16
                return DesklingQuest(
                    kind: goingDown ? .leapToLowerSurface : .leapToHigherSurface,
                    targetSurfaceID: chosen.id,
                    targetPoint: Vec2(x: safeLedgeX(on: chosen), y: chosen.topY),
                    thoughtText: goingDown
                        ? DesklingStrings.text(.jumpingDown, language: lang)
                        : DesklingStrings.text(.hoppingUp(label: shortLabel(chosen.label)), language: lang),
                    duration: 3.5
                )
            }
        }

        // Shape-aware immediate play on CURRENT surface
        if let surf = currentSurface {
            if surf.kind == .textLine && surf.isHangable && Double.random(in: 0...1) < 0.45 {
                return DesklingQuest(kind: .hangOnLetters, targetSurfaceID: surf.id, thoughtText: DesklingStrings.text(.hangLetters, language: lang), duration: Double.random(in: 4.0...5.8))
            }
            if surf.kind == .bar && surf.width >= 110 && Double.random(in: 0...1) < 0.45 {
                let destX = position.x < surf.midX ? (surf.rightX - 18) : (surf.leftX + 18)
                return DesklingQuest(kind: .slideOnBar, targetSurfaceID: surf.id, targetPoint: Vec2(x: destX, y: surf.topY), thoughtText: DesklingStrings.text(.barSlide, language: lang), duration: 3.2)
            }
            if surf.kind == .uiBox && Double.random(in: 0...1) < 0.42 {
                return DesklingQuest(kind: .bounceOnButton, targetSurfaceID: surf.id, thoughtText: DesklingStrings.text(.buttonBounce, language: lang), duration: Double.random(in: 3.2...4.8))
            }
            if surf.kind == .iconOrLogo && Double.random(in: 0...1) < 0.45 {
                return DesklingQuest(kind: .hugIconLogo, targetSurfaceID: surf.id, thoughtText: DesklingStrings.text(.hugIcon, language: lang), duration: Double.random(in: 3.8...5.5))
            }
        }

        // Creative & Hilarious Antics Rotation (with Swimming, Portals, Cliff Peek, Deep Fishing, Chai, Disco, Art, Push-ups!)
        let funRoll = Double.random(in: 0...1)

        if settings.storiesEnabled && funRoll < 0.10 {
            return DesklingQuest(kind: .swimAcrossScreen, thoughtText: DesklingStrings.text(.swimStart, language: lang), duration: 5.5)
        }
        if settings.storiesEnabled && funRoll < 0.19 && otherToys.count >= 1 {
            return DesklingQuest(kind: .portalWarp, thoughtText: DesklingStrings.text(.portalDive, language: lang), duration: 2.2)
        }
        if funRoll < 0.29 {
            return DesklingQuest(kind: .chaiBreak, targetSurfaceID: currentSurface?.id, thoughtText: DesklingStrings.text(.chaiTime, language: lang), duration: Double.random(in: 4.5...6.2))
        }
        if funRoll < 0.39 {
            return DesklingQuest(kind: .discoParty, targetSurfaceID: currentSurface?.id, thoughtText: DesklingStrings.text(.discoParty, language: lang), duration: Double.random(in: 4.8...6.6))
        }
        if let surf = currentSurface, surf.kind != .screenFloor, surf.width >= 54, surf.topY > 110, funRoll < 0.52 {
            // Pick the TRUE open cliff edge with deeper drop space!
            let leftDepth = dropDepth(atX: surf.leftX - 18, fromY: surf.topY, surfaces: surfaces)
            let rightDepth = dropDepth(atX: surf.rightX + 18, fromY: surf.topY, surfaces: surfaces)
            let useRight = rightDepth >= leftDepth
            let edgeX = useRight ? (surf.rightX - 10) : (surf.leftX + 10)
            if Double.random(in: 0...1) < 0.72 {
                return DesklingQuest(kind: .ledgeFishing, targetSurfaceID: surf.id, targetPoint: Vec2(x: edgeX, y: surf.topY), thoughtText: DesklingStrings.text(.fishingHeading, language: lang), duration: Double.random(in: 6.0...8.2))
            } else {
                return DesklingQuest(kind: .cliffPeek, targetSurfaceID: surf.id, targetPoint: Vec2(x: edgeX, y: surf.topY), thoughtText: DesklingStrings.text(.cliffPeek, language: lang), duration: 3.4)
            }
        }
        if funRoll < 0.61 {
            let label = currentSurface.map { shortLabel($0.label) } ?? "pixels"
            return DesklingQuest(kind: .detectiveScan, targetSurfaceID: currentSurface?.id, thoughtText: DesklingStrings.text(.detectiveScan(label: label), language: lang), duration: Double.random(in: 4.0...5.6))
        }
        if funRoll < 0.69 {
            return DesklingQuest(kind: .miniWorkout, targetSurfaceID: currentSurface?.id, thoughtText: DesklingStrings.text(.pushups, language: lang), duration: Double.random(in: 4.2...5.8))
        }
        if funRoll < 0.77 {
            return DesklingQuest(kind: .paintDoodle, targetSurfaceID: currentSurface?.id, thoughtText: DesklingStrings.text(.paintingArt, language: lang), duration: Double.random(in: 4.4...6.0))
        }
        if funRoll < 0.85 {
            return DesklingQuest(kind: .snackBreak, targetSurfaceID: currentSurface?.id, thoughtText: DesklingStrings.text(.snackBreak(snack: species.favoriteSnackName), language: lang), duration: Double.random(in: 4.4...6.4))
        }
        if settings.bathroomAnticsEnabled, let surf = currentSurface, surf.kind != .screenFloor, surf.width >= 44, funRoll < 0.91 {
            let edgeX = Bool.random() ? (surf.rightX - 10) : (surf.leftX + 10)
            return DesklingQuest(kind: .sneakyBathroom, targetSurfaceID: surf.id, targetPoint: Vec2(x: edgeX, y: surf.topY), thoughtText: DesklingStrings.text(.bathroomSneak, language: lang), duration: Double.random(in: 3.4...4.6))
        }
        if settings.appReactionsEnabled && context.activeAppCategory != .general && funRoll < 0.96 {
            let key: DesklingStrings.Key
            switch context.activeAppCategory {
            case .coding:  key = .appCoding
            case .music:   key = .appMusic
            case .video:   key = .appVideo
            case .writing: key = .appWriting
            case .browser: key = .appBrowser
            case .general: key = .strolling
            }
            return DesklingQuest(kind: .appReaction, targetSurfaceID: currentSurface?.id, thoughtText: DesklingStrings.text(key, language: lang), duration: Double.random(in: 4.6...6.8))
        }
        if species.canBellySlide, let surf = currentSurface, surf.width >= 175 {
            let targetX = position.x < surf.midX ? (surf.rightX - 24) : (surf.leftX + 24)
            return DesklingQuest(kind: .bellySlideRun, targetSurfaceID: surf.id, targetPoint: Vec2(x: targetX, y: surf.topY), thoughtText: DesklingStrings.text(.barSlide, language: lang), duration: 3.2)
        }
        if let surf = currentSurface {
            return DesklingQuest(kind: .patrolSurface, targetSurfaceID: surf.id, targetPoint: Vec2(x: safeLedgeX(on: surf), y: surf.topY), thoughtText: DesklingStrings.text(.strolling, language: lang), duration: Double.random(in: 2.8...4.6))
        }
        return DesklingQuest(kind: .cozyNap, thoughtText: DesklingStrings.text(.napTime, language: lang), duration: 5.0)
    }

    /// Computes how much open vertical drop exists just outside an edge (so Desklings know where the real cliff/water is!).
    public func dropDepth(atX x: Double, fromY y: Double, surfaces: [Surface]) -> Double {
        if let below = physics.surfaceDirectlyBelow(x: x, y: y, surfaces: surfaces) {
            return max(40.0, y - below.topY)
        }
        return max(80.0, y)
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
