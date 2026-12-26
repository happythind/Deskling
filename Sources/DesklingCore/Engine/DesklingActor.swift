import Foundation

/// A single live Deskling character entity with physics, animations, journeys, stories, and interactions.
public final class DesklingActor: Identifiable {
    public let id: UUID
    public var species: CharacterSpecies

    /// Feet position in AppKit screen coordinates (+Y points UP).
    public var position: Vec2
    public var velocity: Vec2 = .zero
    public var facingRight: Bool = true

    public var state: BehaviorState = .idle
    public var currentSurfaceID: String?
    public var ignoredSurfaceID: String?
    public var activeQuest: DesklingQuest?

    /// Thought bubble text currently displayed above the character.
    public var thoughtText: String?
    public var thoughtTimer: Double = 0

    /// Animation timers & squash/stretch feel.
    public var animTime: Double = 0
    public var stateTimer: Double = 0
    public var stateDuration: Double = 2.0
    public var blinkTimer: Double = 2.5
    public var isBlinking: Bool = false
    public var squashX: Double = 1.0
    public var squashY: Double = 1.0

    /// Dynamic props & story state parameters
    public var chaiBoostTimer: Double = 0
    public var hasCaughtFish: Bool = false
    /// Deep fishing cast depth in points (calculated from real cliff drop below the window!).
    public var fishingLineDepth: Double = 140.0
    /// Portal warp destination point while diving into a glowing magic portal.
    public var portalDestination: Vec2?
    public var portalDestinationSurfaceID: String?
    public var portalSwapped: Bool = false
    /// Aquarium swim lane base Y.
    private var swimBaseY: Double = 360.0
    private var swimDir: Double = 1.0
    /// Track last known surface origin to detect user window dragging ("Whoa! Earthquake!").
    private var lastTrackedSurfacePos: Vec2?

    /// Drag & petting tracking.
    public var isBeingDragged: Bool = false
    public var fallStartY: Double = 0
    private var stepSoundCooldown: Double = 0
    private var particleEmitCooldown: Double = 0
    private var petAccumulatedDistance: Double = 0
    private var lastPetPoint: Vec2?

    private let physics = PhysicsEngine()
    private let planner = JourneyPlanner()

    public init(species: CharacterSpecies, startPosition: Vec2) {
        self.id = UUID()
        self.species = species
        self.position = startPosition
        self.fallStartY = startPosition.y
        self.blinkTimer = Double.random(in: 1.8...4.5)
        self.stateDuration = Double.random(in: 1.5...3.0)
    }

    public func hitRect(characterSize: Double) -> Rect2D {
        let w = characterSize * 1.18
        let h = characterSize * 1.18
        return Rect2D(x: position.x - w * 0.5, y: position.y, width: w, height: h)
    }

    // MARK: - User Interactions

    public func beginDrag(at point: Vec2, language: AppLanguage = .english, emitSound: (SoundCue) -> Void) {
        isBeingDragged = true
        state = .dragged
        activeQuest = nil
        currentSurfaceID = nil
        lastTrackedSurfacePos = nil
        velocity = .zero
        squashX = 0.86
        squashY = 1.16
        showThought(DesklingStrings.text(.whoaGrabbed, language: language), for: 1.8)
        emitSound(.grab)
        position = Vec2(x: point.x, y: point.y - 16)
    }

    public func updateDrag(to point: Vec2, velocity newVelocity: Vec2) {
        guard isBeingDragged else { return }
        position = Vec2(x: point.x, y: point.y - 16)
        velocity = Vec2(
            x: max(-720, min(720, newVelocity.x)),
            y: max(-720, min(720, newVelocity.y))
        )
        if abs(newVelocity.x) > 15 {
            facingRight = newVelocity.x > 0
        }
    }

    public func endDrag(
        snappedSurface: Surface? = nil,
        characterSize: Double = 48,
        language: AppLanguage = .english,
        emitSound: ((SoundCue) -> Void)? = nil
    ) {
        guard isBeingDragged else { return }
        isBeingDragged = false
        ignoredSurfaceID = nil

        let gentleDrop = hypot(velocity.x, velocity.y) < 400
        if gentleDrop, let surf = snappedSurface {
            velocity = .zero
            currentSurfaceID = surf.id
            lastTrackedSurfacePos = Vec2(x: surf.leftX, y: surf.topY)
            activeQuest = nil
            stateTimer = 0
            squashX = 1.20
            squashY = 0.80

            switch surf.kind {
            case .textLine where surf.isHangable:
                position.x = min(max(position.x, surf.leftX + 10), max(surf.leftX + 10, surf.rightX - 10))
                position.y = surf.bottomY - characterSize * 0.72
                state = .hangingFromEdge
                stateDuration = 5.2
                showThought(DesklingStrings.text(.hangLetters, language: language), for: 2.4)
                emitSound?(.grab)
                return

            case .bar where surf.width >= 100:
                position.x = min(max(position.x, surf.leftX + 14), max(surf.leftX + 14, surf.rightX - 14))
                position.y = surf.topY
                state = .barSliding
                stateDuration = 3.2
                let destX = position.x < surf.midX ? (surf.rightX - 16) : (surf.leftX + 16)
                activeQuest = DesklingQuest(kind: .slideOnBar, targetSurfaceID: surf.id, targetPoint: Vec2(x: destX, y: surf.topY), thoughtText: DesklingStrings.text(.barSlide, language: language), duration: 3.2)
                showThought(DesklingStrings.text(.barSlide, language: language), for: 2.2)
                emitSound?(.land(species: species))
                return

            case .iconOrLogo:
                position.x = surf.midX
                position.y = surf.topY
                state = .huggingLogo
                stateDuration = 4.6
                showThought(DesklingStrings.text(.hugIcon, language: language), for: 2.4)
                emitSound?(.happyChirp(species: species))
                return

            case .uiBox:
                position.x = min(max(position.x, surf.leftX + 8), max(surf.leftX + 8, surf.rightX - 8))
                position.y = surf.topY
                state = .buttonBouncing
                stateDuration = 4.2
                showThought(DesklingStrings.text(.buttonBounce, language: language), for: 2.2)
                emitSound?(.jump(species: species))
                return

            default:
                position.x = min(max(position.x, surf.leftX + 12), max(surf.leftX + 12, surf.rightX - 12))
                position.y = surf.topY
                state = .sitting
                stateDuration = 3.0
                showThought("Comfy! ✨", for: 2.0)
                emitSound?(.land(species: species))
                return
            }
        }

        state = .falling
        fallStartY = position.y
    }

    public func registerHoverPet(
        cursor: Vec2,
        language: AppLanguage = .english,
        emitParticle: (Particle) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        guard !isBeingDragged, state != .falling, state != .jumping, state != .parachuting, state != .plummeting else {
            lastPetPoint = nil
            return
        }
        if let prev = lastPetPoint {
            petAccumulatedDistance += prev.distance(to: cursor)
        }
        lastPetPoint = cursor

        if petAccumulatedDistance > 36 {
            petAccumulatedDistance = 0
            state = .happyPet
            stateTimer = 0
            stateDuration = 1.3
            squashX = 1.18
            squashY = 0.84
            showThought(DesklingStrings.text(.happyPet, language: language), for: 1.6)
            emitSound(.happyChirp(species: species))
            for _ in 0..<3 {
                emitParticle(Particle(
                    kind: .heart,
                    position: Vec2(x: position.x + Double.random(in: -14...14), y: position.y + 38),
                    velocity: Vec2(x: Double.random(in: -22...22), y: Double.random(in: 38...68)),
                    lifetime: 1.1,
                    size: Double.random(in: 7...11)
                ))
            }
        }
    }

    public func clearHoverPet() {
        lastPetPoint = nil
        petAccumulatedDistance = 0
    }

    // MARK: - Triggered Quick Actions & v2.0 Story Stunts

    public func triggerEatNow(language: AppLanguage = .english, emitSound: (SoundCue) -> Void) {
        guard !isBeingDragged else { return }
        state = .eating
        stateTimer = 0
        stateDuration = 5.5
        activeQuest = nil
        showThought(DesklingStrings.text(.snackBreak(snack: species.favoriteSnackName), language: language), for: 3.0)
        emitSound(.munch(species: species))
    }

    public func triggerDiscoParty(language: AppLanguage = .english, emitSound: (SoundCue) -> Void) {
        guard !isBeingDragged else { return }
        state = .discoDancing
        stateTimer = 0
        stateDuration = 6.0
        activeQuest = nil
        showThought(DesklingStrings.text(.discoParty, language: language), for: 3.0)
        emitSound(.discoBeat)
    }

    public func triggerChaiBreak(language: AppLanguage = .english, emitSound: (SoundCue) -> Void) {
        guard !isBeingDragged else { return }
        state = .sippingChai
        stateTimer = 0
        stateDuration = 5.0
        activeQuest = nil
        showThought(DesklingStrings.text(.chaiTime, language: language), for: 2.8)
        emitSound(.chaiSip)
    }

    public func triggerSwimAcross(worldBounds: Rect2D, language: AppLanguage = .english, emitSound: (SoundCue) -> Void) {
        guard !isBeingDragged else { return }
        currentSurfaceID = nil
        activeQuest = nil
        state = .swimmingAcross
        stateTimer = 0
        stateDuration = 5.8
        swimDir = position.x > worldBounds.midX ? -1.0 : 1.0
        facingRight = swimDir > 0
        swimBaseY = min(max(position.y + 80, worldBounds.height * 0.30), worldBounds.height * 0.72)
        position.y = swimBaseY
        velocity = Vec2(x: swimDir * 165, y: 0)
        showThought(DesklingStrings.text(.swimStart, language: language), for: 2.8)
        emitSound(.splashSwim)
    }

    public func triggerPortalWarp(
        surfaces: [Surface],
        worldBounds: Rect2D,
        language: AppLanguage = .english,
        emitPortal: (ActivePortal) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        guard !isBeingDragged else { return }
        let candidates = surfaces.filter { $0.id != currentSurfaceID && $0.kind != .screenFloor && $0.width >= 44 }
        let chosen = candidates.randomElement()
        let destPt: Vec2
        if let surf = chosen {
            destPt = Vec2(x: surf.midX, y: surf.topY + 12)
        } else {
            destPt = Vec2(x: Double.random(in: (worldBounds.minX + 120)...max(worldBounds.minX + 140, worldBounds.maxX - 120)), y: worldBounds.height * 0.55)
        }

        portalDestination = destPt
        portalDestinationSurfaceID = chosen?.id
        portalSwapped = false
        currentSurfaceID = nil
        activeQuest = nil
        velocity = .zero
        state = .portalDive
        stateTimer = 0
        stateDuration = 1.85
        showThought(DesklingStrings.text(.portalDive, language: language), for: 1.5)
        emitPortal(ActivePortal(position: Vec2(x: position.x, y: position.y + 22), isExit: false, lifetime: 1.3))
        emitSound(.portalWhoosh)
    }

    public func triggerFishing(surfaces: [Surface], language: AppLanguage = .english) {
        guard !isBeingDragged else { return }
        hasCaughtFish = false
        if let surf = surfaces.first(where: { $0.id == currentSurfaceID }), surf.kind != .screenFloor, surf.width >= 52 {
            let leftDepth = planner.dropDepth(atX: surf.leftX - 18, fromY: surf.topY, surfaces: surfaces)
            let rightDepth = planner.dropDepth(atX: surf.rightX + 18, fromY: surf.topY, surfaces: surfaces)
            let useRight = rightDepth >= leftDepth
            fishingLineDepth = min(240, max(110, max(leftDepth, rightDepth) * 0.78))
            activeQuest = DesklingQuest(
                kind: .ledgeFishing,
                targetSurfaceID: surf.id,
                targetPoint: Vec2(x: useRight ? surf.rightX - 10 : surf.leftX + 10, y: surf.topY),
                thoughtText: DesklingStrings.text(.fishingWaiting, language: language),
                duration: 7.2
            )
            state = .walking
            stateTimer = 0
            stateDuration = 3.5
            showThought(DesklingStrings.text(.fishingHeading, language: language), for: 2.2)
        } else {
            fishingLineDepth = 150
            state = .fishing
            stateTimer = 0
            stateDuration = 6.8
            showThought(DesklingStrings.text(.fishingWaiting, language: language), for: 2.8)
        }
    }

    public func triggerPlayfulJump(surfaces: [Surface], language: AppLanguage = .english, emitSound: (SoundCue) -> Void) {
        guard !isBeingDragged else { return }
        let current = surfaces.first { $0.id == currentSurfaceID }
        let others = surfaces.filter { $0.id != currentSurfaceID && $0.kind != .screenFloor && $0.width >= 26 }.shuffled()

        for targetSurf in others {
            let targetX = targetSurf.midX + Double.random(in: -min(36, targetSurf.width * 0.25)...min(36, targetSurf.width * 0.25))
            if let v = physics.computeJumpVelocity(from: position, to: Vec2(x: targetX, y: targetSurf.topY), species: species) {
                launchJump(velocity: v, ignoreSurface: current?.id, thought: DesklingStrings.text(.hoppingUp(label: targetSurf.label), language: language), emitSound: emitSound)
                return
            }
        }
        launchJump(velocity: Vec2(x: (facingRight ? 1 : -1) * 105, y: 460), ignoreSurface: nil, thought: "Boing! ✨", emitSound: emitSound)
    }

    public func triggerBathroomGag(surfaces: [Surface], language: AppLanguage = .english) {
        guard !isBeingDragged else { return }
        state = .bathroom
        stateTimer = 0
        stateDuration = 4.2
        activeQuest = nil
        showThought(DesklingStrings.text(.bathroomSneak, language: language), for: 2.8)
        if let surf = surfaces.first(where: { $0.id == currentSurfaceID }) {
            facingRight = abs(position.x - surf.rightX) < abs(position.x - surf.leftX)
        }
    }

    public func triggerGreet(otherX: Double, emitSound: (SoundCue) -> Void) {
        guard !isBeingDragged, state == .idle || state == .walking || state == .sitting else { return }
        facingRight = otherX >= position.x
        state = .waving
        stateTimer = 0
        stateDuration = 1.8
        showThought("Hi friend! 👋", for: 1.8)
        emitSound(.wave(species: species))
    }

    public func showThought(_ text: String, for seconds: Double) {
        thoughtText = text
        thoughtTimer = seconds
    }

    // MARK: - Main Simulation Tick

    public func step(
        dt: Double,
        worldBounds: Rect2D,
        surfaces: [Surface],
        newlyOpenedSurface: Surface?,
        context: DesktopContext,
        settings: DesklingSettings,
        storyActive: Bool = false,
        emitParticle: (Particle) -> Void,
        emitPortal: (ActivePortal) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        let clampedDt = min(max(dt, 0.001), 0.05)
        let lang = settings.language
        animTime += clampedDt
        stateTimer += clampedDt
        stepSoundCooldown = max(0, stepSoundCooldown - clampedDt)
        particleEmitCooldown = max(0, particleEmitCooldown - clampedDt)
        chaiBoostTimer = max(0, chaiBoostTimer - clampedDt)

        let relax = min(1.0, clampedDt * 12.0)
        squashX += (1.0 - squashX) * relax
        squashY += (1.0 - squashY) * relax

        if thoughtTimer > 0 {
            thoughtTimer -= clampedDt
            if thoughtTimer <= 0 { thoughtText = nil }
        }

        blinkTimer -= clampedDt
        if blinkTimer <= 0 {
            if isBlinking {
                isBlinking = false
                blinkTimer = Double.random(in: 2.2...5.4)
            } else {
                isBlinking = true
                blinkTimer = 0.13
            }
        }

        if isBeingDragged { return }

        let currentSurface = surfaces.first { $0.id == currentSurfaceID }

        // Detect live window dragging under the character -> ride along & shout "Whoa! Earthquake!"
        if let surf = currentSurface, surf.kind == .windowTop {
            let curOrigin = Vec2(x: surf.leftX, y: surf.topY)
            if let prev = lastTrackedSurfacePos {
                let movedX = curOrigin.x - prev.x
                let movedY = curOrigin.y - prev.y
                if hypot(movedX, movedY) > 1.5 && hypot(movedX, movedY) < 160 {
                    position.x += movedX
                    position.y = surf.topY
                    if hypot(movedX, movedY) > 18 && thoughtTimer <= 0.2 {
                        showThought(DesklingStrings.text(.earthquakeHold, language: lang), for: 1.5)
                    }
                }
            }
            lastTrackedSurfacePos = curOrigin
        } else {
            lastTrackedSurfacePos = nil
        }

        // React eagerly when user opens a new window!
        if !storyActive,
           let fresh = newlyOpenedSurface,
           fresh.id != currentSurfaceID,
           (state == .idle || state == .walking || state == .sitting || state == .sleeping) {
            startNewQuest(
                planner.planNextQuest(for: position, currentSurface: currentSurface, species: species, surfaces: surfaces, newlyOpenedSurface: fresh, context: context, settings: settings),
                currentSurface: currentSurface,
                surfaces: surfaces,
                worldBounds: worldBounds,
                language: lang,
                emitPortal: emitPortal,
                emitSound: emitSound
            )
        }

        switch state {
        case .jumping, .falling, .parachuting, .plummeting, .bodySlammed:
            stepAirborne(dt: clampedDt, worldBounds: worldBounds, surfaces: surfaces, language: lang, emitParticle: emitParticle, emitSound: emitSound)

        case .swimmingAcross:
            position.x += swimDir * 168.0 * clampedDt
            position.y = swimBaseY + sin(animTime * 4.2) * 32.0
            facingRight = swimDir > 0
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.14
                emitParticle(Particle(
                    kind: .bubble,
                    position: Vec2(x: position.x - swimDir * 18, y: position.y + Double.random(in: 8...24)),
                    velocity: Vec2(x: -swimDir * Double.random(in: 18...38), y: Double.random(in: 24...52)),
                    lifetime: 1.35,
                    size: Double.random(in: 5...9)
                ))
            }
            // Exit swim cleanly when reaching far side or timer expires
            if stateTimer >= stateDuration || position.x < worldBounds.minX + 50 || position.x > worldBounds.maxX - 50 {
                state = .falling
                fallStartY = position.y
                velocity = Vec2(x: swimDir * 50, y: 60)
            }

        case .portalDive:
            if !portalSwapped && stateTimer >= 0.72 {
                portalSwapped = true
                let dest = portalDestination ?? Vec2(x: worldBounds.midX, y: worldBounds.midY)
                position = dest
                emitPortal(ActivePortal(position: Vec2(x: dest.x, y: dest.y + 18), isExit: true, lifetime: 1.25))
                emitSound(.portalWhoosh)
                showThought(DesklingStrings.text(.portalEmerge, language: lang), for: 2.0)
                squashX = 0.80
                squashY = 1.25
                for _ in 0..<6 {
                    emitParticle(Particle(
                        kind: .portalRing,
                        position: Vec2(x: dest.x + Double.random(in: -14...14), y: dest.y + 20),
                        velocity: Vec2(x: Double.random(in: -70...70), y: Double.random(in: -30...70)),
                        lifetime: 0.75,
                        size: 7
                    ))
                }
            }
            if stateTimer >= stateDuration {
                if let targetID = portalDestinationSurfaceID, let surf = surfaces.first(where: { $0.id == targetID }) {
                    currentSurfaceID = surf.id
                    position.y = surf.topY
                    state = .waving
                    stateTimer = 0
                    stateDuration = 1.5
                } else {
                    state = .falling
                    fallStartY = position.y
                }
            }

        case .shootingParachute, .wrestling, .liftingBuddy, .conversing:
            // Choreographed by StoryDirector; if story ends early, settle cleanly
            if !storyActive && stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .chasingCursor:
            verifySupportOrFall(currentSurface: currentSurface)
            if let surf = currentSurface {
                let targetX = min(max(context.cursorPosition.x, surf.leftX + 12), max(surf.leftX + 12, surf.rightX - 12))
                let dx = targetX - position.x
                if abs(dx) > 8 {
                    facingRight = dx > 0
                    position.x += (facingRight ? 1 : -1) * species.walkSpeed * 1.6 * clampedDt
                }
            }
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .cliffPeeking:
            verifySupportOrFall(currentSurface: currentSurface)
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .climbingLeftEdge, .climbingRightEdge:
            stepClimbing(dt: clampedDt, surfaces: surfaces, language: lang, emitSound: emitSound)

        case .walking, .bellySliding, .barSliding:
            stepGroundedMove(dt: clampedDt, worldBounds: worldBounds, currentSurface: currentSurface, surfaces: surfaces, context: context, settings: settings, emitParticle: emitParticle, emitPortal: emitPortal, emitSound: emitSound)

        case .eating:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.42
                emitParticle(Particle(
                    kind: .crumb,
                    position: Vec2(x: position.x + (facingRight ? 10 : -10), y: position.y + 18),
                    velocity: Vec2(x: Double.random(in: -35...35), y: Double.random(in: 20...55)),
                    lifetime: 1.0,
                    size: Double.random(in: 3...5)
                ))
                if Double.random(in: 0...1) < 0.45 { emitSound(.munch(species: species)) }
            }
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .sippingChai:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.34
                emitParticle(Particle(
                    kind: .steam,
                    position: Vec2(x: position.x + (facingRight ? 13 : -13), y: position.y + 18),
                    velocity: Vec2(x: Double.random(in: -6...6), y: Double.random(in: 24...38)),
                    lifetime: 1.15,
                    size: Double.random(in: 5...7)
                ))
                if stateTimer < 0.4 { emitSound(.chaiSip) }
            }
            if stateTimer >= stateDuration {
                chaiBoostTimer = 10.0
                showThought(DesklingStrings.text(.chaiBoosted, language: lang), for: 1.6)
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .discoDancing:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.24
                emitParticle(Particle(
                    kind: Bool.random() ? .rainbowStar : .musicNote,
                    position: Vec2(x: position.x + Double.random(in: -22...22), y: position.y + Double.random(in: 28...56)),
                    velocity: Vec2(x: Double.random(in: -28...28), y: Double.random(in: 24...48)),
                    lifetime: 1.05,
                    size: Double.random(in: 7...10),
                    colorIndex: Int.random(in: 0...5)
                ))
                if Int(stateTimer * 2.5) % 2 == 0 { emitSound(.discoBeat) }
            }
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .detectiveInspect:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.85
                emitParticle(Particle(
                    kind: .sparkle,
                    position: Vec2(x: position.x + (facingRight ? 18 : -18), y: position.y + 16),
                    velocity: Vec2(x: Double.random(in: -10...10), y: 20),
                    lifetime: 0.7,
                    size: 5
                ))
            }
            if stateTimer >= stateDuration {
                showThought(DesklingStrings.text(.detectiveClear, language: lang), for: 1.6)
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .paintingArt:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.28
                emitParticle(Particle(
                    kind: .paintDot,
                    position: Vec2(x: position.x + (facingRight ? 16 : -16), y: position.y + Double.random(in: 8...26)),
                    velocity: Vec2(x: (facingRight ? 1 : -1) * Double.random(in: 12...26), y: Double.random(in: 10...28)),
                    lifetime: 1.4,
                    size: Double.random(in: 4...6),
                    colorIndex: Int.random(in: 0...5)
                ))
                if Double.random(in: 0...1) < 0.45 { emitSound(.paintPop) }
            }
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .pushups:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.55
                emitParticle(Particle(
                    kind: .sweat,
                    position: Vec2(x: position.x + Double.random(in: -10...10), y: position.y + 24),
                    velocity: Vec2(x: Double.random(in: -26...26), y: Double.random(in: 24...42)),
                    lifetime: 0.75,
                    size: 5
                ))
                emitSound(.pushupPop)
            }
            if stateTimer >= stateDuration {
                showThought(DesklingStrings.text(.pushupsDone, language: lang), for: 1.8)
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .fishing:
            verifySupportOrFall(currentSurface: currentSurface)
            // Keep line depth dynamically aware of cliff height below!
            let tipX = position.x + (facingRight ? 42 : -42)
            let drop = planner.dropDepth(atX: tipX, fromY: position.y, surfaces: surfaces)
            fishingLineDepth = min(240, max(105, drop * 0.80))

            if !hasCaughtFish && stateTimer > stateDuration * 0.58 {
                hasCaughtFish = true
                showThought(DesklingStrings.text(.fishingCaught, language: lang), for: 2.4)
                emitSound(.fishCatch)
                for _ in 0..<6 {
                    emitParticle(Particle(
                        kind: .fishSplash,
                        position: Vec2(x: tipX, y: position.y - fishingLineDepth * 0.7),
                        velocity: Vec2(x: Double.random(in: -38...38), y: Double.random(in: 45...95)),
                        lifetime: 0.95,
                        size: 5.5
                    ))
                }
            }
            if stateTimer >= stateDuration {
                hasCaughtFish = false
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .tripped:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.35
                emitParticle(Particle(
                    kind: .dizzyStar,
                    position: Vec2(x: position.x + Double.random(in: -12...12), y: position.y + 30),
                    velocity: Vec2(x: Double.random(in: -14...14), y: 22),
                    lifetime: 0.8,
                    size: 8
                ))
            }
            if stateTimer >= stateDuration {
                squashX = 0.85
                squashY = 1.18
                showThought(DesklingStrings.text(.comicTripRecover, language: lang), for: 1.8)
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .bathroom:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.24
                let dir = facingRight ? 1.0 : -1.0
                emitParticle(Particle(
                    kind: .bathroomMist,
                    position: Vec2(x: position.x + dir * 13, y: position.y + 8),
                    velocity: Vec2(x: dir * Double.random(in: 24...42), y: Double.random(in: -18...12)),
                    lifetime: 0.9,
                    size: Double.random(in: 4...6)
                ))
                if stateTimer < 0.35 { emitSound(.bathroomSplash) }
            }
            if stateTimer >= stateDuration {
                showThought(DesklingStrings.text(.bathroomDone, language: lang), for: 1.8)
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .sleeping:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 1.10
                emitParticle(Particle(
                    kind: .zzz,
                    position: Vec2(x: position.x + (facingRight ? 12 : -12), y: position.y + 34),
                    velocity: Vec2(x: Double.random(in: 6...14), y: 26),
                    lifetime: 1.8,
                    size: 11
                ))
            }
            if stateTimer >= stateDuration {
                emitSound(.sleepyYawn)
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .appReacting:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.72
                let pKind: ParticleKind
                switch context.activeAppCategory {
                case .music: pKind = .musicNote
                case .video: pKind = .popcorn
                default:     pKind = (species == .zuzu ? .fireSpark : .sparkle)
                }
                emitParticle(Particle(
                    kind: pKind,
                    position: Vec2(x: position.x + Double.random(in: -12...12), y: position.y + 34),
                    velocity: Vec2(x: Double.random(in: -16...16), y: Double.random(in: 30...52)),
                    lifetime: 1.25,
                    size: 8
                ))
            }
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .hangingFromEdge:
            if let surf = currentSurface {
                position.y = surf.bottomY - settings.characterSize * 0.72
                position.x = min(max(position.x, surf.leftX + 10), max(surf.leftX + 10, surf.rightX - 10))
                if particleEmitCooldown <= 0 {
                    particleEmitCooldown = 0.85
                    emitParticle(Particle(
                        kind: .sparkle,
                        position: Vec2(x: position.x + Double.random(in: -10...10), y: surf.bottomY),
                        velocity: Vec2(x: Double.random(in: -12...12), y: 16),
                        lifetime: 0.7,
                        size: 5
                    ))
                }
                if stateTimer >= stateDuration {
                    if Bool.random() {
                        position.y = surf.topY
                        squashX = 1.18
                        squashY = 0.82
                        showThought(DesklingStrings.text(.pulledUp, language: lang), for: 1.5)
                        pickNextAutonomousAction(currentSurface: surf, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
                    } else {
                        currentSurfaceID = nil
                        ignoredSurfaceID = surf.id
                        state = .falling
                        fallStartY = position.y
                        velocity = Vec2(x: (facingRight ? 1 : -1) * 45, y: 120)
                    }
                }
            } else {
                state = .falling
                fallStartY = position.y
            }

        case .buttonBouncing:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.55
                squashX = 0.85
                squashY = 1.18
                emitSound(.jump(species: species))
                emitParticle(Particle(
                    kind: .sparkle,
                    position: Vec2(x: position.x + Double.random(in: -12...12), y: position.y + 4),
                    velocity: Vec2(x: Double.random(in: -26...26), y: Double.random(in: 24...44)),
                    lifetime: 0.65,
                    size: 5
                ))
            }
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .huggingLogo:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.72
                emitParticle(Particle(
                    kind: .heart,
                    position: Vec2(x: position.x + Double.random(in: -12...12), y: position.y + 34),
                    velocity: Vec2(x: Double.random(in: -14...14), y: Double.random(in: 28...48)),
                    lifetime: 1.0,
                    size: 8
                ))
            }
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .idle, .sitting, .happyPet, .waving, .peeking:
            verifySupportOrFall(currentSurface: currentSurface)
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            }

        case .dragged:
            break
        }
    }

    // MARK: - Private Movement Helpers

    private func verifySupportOrFall(currentSurface: Surface?) {
        guard let surf = currentSurface else {
            state = .falling
            fallStartY = position.y
            return
        }
        if physics.isSupported(x: position.x, y: position.y, by: surf, toleranceY: 28, footMargin: 10) {
            position.y = surf.topY
        } else {
            currentSurfaceID = nil
            state = .falling
            fallStartY = position.y
        }
    }

    private func stepAirborne(
        dt: Double,
        worldBounds: Rect2D,
        surfaces: [Surface],
        language: AppLanguage,
        emitParticle: (Particle) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        let prevY = position.y

        if state == .parachuting {
            let terminal = species.naturalGlider
                ? PhysicsEngine.naturalGlideTerminalVelocity
                : PhysicsEngine.parachuteTerminalVelocity
            velocity.y = max(terminal, velocity.y + PhysicsEngine.gravity * 0.25 * dt)
            velocity.x *= pow(0.35, dt)
            velocity.x += sin(animTime * 4.5) * 18.0 * dt
        } else {
            velocity.y = max(PhysicsEngine.maxFallVelocity, velocity.y + PhysicsEngine.gravity * dt)
            // Don't auto-open parachute if plummeting (chute just popped!) or body-slammed!
            if state != .plummeting && state != .bodySlammed && velocity.y < -120 && (fallStartY - position.y) > PhysicsEngine.parachuteTriggerHeight {
                state = .parachuting
                if !species.naturalGlider {
                    showThought(DesklingStrings.text(.parachuteOpen, language: language), for: 1.5)
                    emitSound(.parachuteOpen)
                }
            }
        }

        position.x += velocity.x * dt
        position.y += velocity.y * dt

        let margin = 22.0
        if position.x < worldBounds.minX + margin {
            position.x = worldBounds.minX + margin
            velocity.x = abs(velocity.x) * 0.45
            facingRight = true
        } else if position.x > worldBounds.maxX - margin {
            position.x = worldBounds.maxX - margin
            velocity.x = -abs(velocity.x) * 0.45
            facingRight = false
        }

        if velocity.y <= 0 {
            if let landed = physics.findLandingSurface(
                x: position.x,
                previousY: prevY,
                nextY: position.y,
                surfaces: surfaces,
                ignoredSurfaceID: ignoredSurfaceID
            ) {
                landOn(surface: landed, language: language, emitParticle: emitParticle, emitSound: emitSound)
                return
            }
        }

        if position.y <= worldBounds.minY {
            position.y = worldBounds.minY
            velocity = .zero
            squashX = 1.28
            squashY = 0.72
            currentSurfaceID = surfaces.first(where: { $0.kind == .screenFloor })?.id
            ignoredSurfaceID = nil
            state = (state == .plummeting || state == .bodySlammed) ? .tripped : .idle
            stateTimer = 0
            stateDuration = 1.2
            emitSound(.land(species: species))
        }
    }

    private func landOn(
        surface: Surface,
        language: AppLanguage,
        emitParticle: (Particle) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        let wasHardDrop = (state == .plummeting || state == .bodySlammed)
        position.y = surface.topY
        position.x = min(max(position.x, surface.leftX + 10), max(surface.leftX + 10, surface.rightX - 10))
        velocity = .zero
        currentSurfaceID = surface.id
        lastTrackedSurfacePos = Vec2(x: surface.leftX, y: surface.topY)
        ignoredSurfaceID = nil
        squashX = wasHardDrop ? 1.36 : 1.25
        squashY = wasHardDrop ? 0.66 : 0.76
        emitSound(wasHardDrop ? .tripBoing : .land(species: species))

        for _ in 0..<(wasHardDrop ? 6 : 3) {
            emitParticle(Particle(
                kind: wasHardDrop ? .dizzyStar : .dustPuff,
                position: Vec2(x: position.x + Double.random(in: -12...12), y: position.y + 4),
                velocity: Vec2(x: Double.random(in: -45...45), y: Double.random(in: 16...42)),
                lifetime: 0.65,
                size: wasHardDrop ? 8 : 5
            ))
        }

        if wasHardDrop {
            activeQuest = nil
            state = .tripped
            stateTimer = 0
            stateDuration = 1.3
            return
        }

        if let quest = activeQuest {
            activeQuest = nil
            switch quest.kind {
            case .snackBreak:
                state = .eating; stateTimer = 0; stateDuration = quest.duration
                showThought(quest.thoughtText, for: 2.5)
            case .sneakyBathroom:
                state = .bathroom; stateTimer = 0; stateDuration = quest.duration
                showThought(quest.thoughtText, for: 2.5)
            case .inspectNewWindow:
                state = .detectiveInspect; stateTimer = 0; stateDuration = 3.2
                showThought(DesklingStrings.text(.detectiveScan(label: surface.label), language: language), for: 2.2)
            case .hangOnLetters where surface.isHangable:
                state = .hangingFromEdge; stateTimer = 0; stateDuration = quest.duration
                position.y = surface.bottomY - 34
                showThought(DesklingStrings.text(.hangLetters, language: language), for: 2.4)
            case .slideOnBar where surface.width >= 90:
                state = .barSliding; stateTimer = 0; stateDuration = quest.duration
                let destX = position.x < surface.midX ? (surface.rightX - 16) : (surface.leftX + 16)
                activeQuest = DesklingQuest(kind: .slideOnBar, targetSurfaceID: surface.id, targetPoint: Vec2(x: destX, y: surface.topY), thoughtText: DesklingStrings.text(.barSlide, language: language), duration: quest.duration)
                showThought(DesklingStrings.text(.barSlide, language: language), for: 2.2)
            case .bounceOnButton:
                state = .buttonBouncing; stateTimer = 0; stateDuration = quest.duration
                showThought(DesklingStrings.text(.buttonBounce, language: language), for: 2.2)
            case .hugIconLogo:
                state = .huggingLogo; stateTimer = 0; stateDuration = quest.duration
                showThought(DesklingStrings.text(.hugIcon, language: language), for: 2.4)
            default:
                state = .idle; stateTimer = 0; stateDuration = Double.random(in: 1.2...2.5)
            }
        } else {
            state = .idle
            stateTimer = 0
            stateDuration = Double.random(in: 1.0...2.2)
        }
    }

    private func stepClimbing(
        dt: Double,
        surfaces: [Surface],
        language: AppLanguage,
        emitSound: (SoundCue) -> Void
    ) {
        guard let targetID = activeQuest?.targetSurfaceID,
              let surf = surfaces.first(where: { $0.id == targetID }) else {
            state = .falling
            fallStartY = position.y
            return
        }

        position.y += species.climbSpeed * dt
        position.x = (state == .climbingLeftEdge) ? (surf.leftX - 4) : (surf.rightX + 4)

        if stepSoundCooldown <= 0 {
            stepSoundCooldown = 0.34
            emitSound(.step(species: species))
        }

        if position.y >= surf.topY {
            position.y = surf.topY
            position.x = (state == .climbingLeftEdge) ? (surf.leftX + 16) : (surf.rightX - 16)
            currentSurfaceID = surf.id
            squashX = 1.15
            squashY = 0.86
            state = .idle
            stateTimer = 0
            stateDuration = 1.4
            activeQuest = nil
            showThought(DesklingStrings.text(.madeItClimb, language: language), for: 1.8)
        }
    }

    private func stepGroundedMove(
        dt: Double,
        worldBounds: Rect2D,
        currentSurface: Surface?,
        surfaces: [Surface],
        context: DesktopContext,
        settings: DesklingSettings,
        emitParticle: (Particle) -> Void,
        emitPortal: (ActivePortal) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        guard let surf = currentSurface else {
            state = .falling
            fallStartY = position.y
            return
        }

        let lang = settings.language
        position.y = surf.topY

        let boost = chaiBoostTimer > 0 ? 1.35 : 1.0
        let speed = ((state == .bellySliding || state == .barSliding) ? (species.walkSpeed * 2.1) : species.walkSpeed) * boost
        let targetX = activeQuest?.targetPoint?.x ?? (facingRight ? surf.rightX - 16 : surf.leftX + 16)
        let dx = targetX - position.x

        // Occasional hilarious comic trip while running!
        if state == .walking && stateTimer > 0.7 && abs(dx) > 45 && Double.random(in: 0...1) < 0.0024 {
            state = .tripped
            stateTimer = 0
            stateDuration = 1.65
            squashX = 1.30
            squashY = 0.65
            showThought(DesklingStrings.text(.comicTrip, language: lang), for: 1.6)
            emitSound(.tripBoing)
            return
        }

        if abs(dx) <= 6.0 || stateTimer >= stateDuration {
            if let quest = activeQuest {
                activeQuest = nil
                switch quest.kind {
                case .sneakyBathroom:
                    facingRight = (position.x >= surf.midX)
                    state = .bathroom; stateTimer = 0; stateDuration = quest.duration
                    showThought(quest.thoughtText, for: 2.5)
                    return
                case .ledgeFishing:
                    facingRight = (position.x >= surf.midX)
                    hasCaughtFish = false
                    state = .fishing; stateTimer = 0; stateDuration = quest.duration
                    showThought(DesklingStrings.text(.fishingWaiting, language: lang), for: 2.8)
                    return
                case .cliffPeek:
                    facingRight = (position.x >= surf.midX)
                    state = .cliffPeeking; stateTimer = 0; stateDuration = quest.duration
                    showThought(quest.thoughtText, for: 2.4)
                    return
                case .snackBreak:
                    state = .eating; stateTimer = 0; stateDuration = quest.duration
                    showThought(quest.thoughtText, for: 2.5)
                    return
                default:
                    break
                }
            }
            pickNextAutonomousAction(currentSurface: surf, surfaces: surfaces, worldBounds: worldBounds, context: context, settings: settings, emitPortal: emitPortal, emitSound: emitSound)
            return
        }

        facingRight = dx >= 0
        position.x += (facingRight ? 1.0 : -1.0) * speed * dt

        if (state == .bellySliding || state == .barSliding) && particleEmitCooldown <= 0 {
            particleEmitCooldown = 0.12
            emitParticle(Particle(
                kind: state == .barSliding ? .rainbowStar : .sparkle,
                position: Vec2(x: position.x - (facingRight ? 12 : -12), y: position.y + 4),
                velocity: Vec2(x: (facingRight ? -24 : 24), y: Double.random(in: 8...22)),
                lifetime: 0.45,
                size: 5,
                colorIndex: Int.random(in: 0...5)
            ))
        } else if stepSoundCooldown <= 0 {
            stepSoundCooldown = 0.36
            emitSound(.step(species: species))
        }

        if position.x < surf.leftX + 6 || position.x > surf.rightX - 6 {
            position.x = min(max(position.x, surf.leftX + 8), max(surf.leftX + 8, surf.rightX - 8))
            activeQuest = nil
            state = .idle
            stateTimer = 0
            stateDuration = 1.0
        }

        position.x = min(max(position.x, worldBounds.minX + 18), worldBounds.maxX - 18)
    }

    private func pickNextAutonomousAction(
        currentSurface: Surface?,
        surfaces: [Surface],
        worldBounds: Rect2D,
        context: DesktopContext,
        settings: DesklingSettings,
        emitPortal: (ActivePortal) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        let quest = planner.planNextQuest(
            for: position,
            currentSurface: currentSurface,
            species: species,
            surfaces: surfaces,
            newlyOpenedSurface: nil,
            context: context,
            settings: settings
        )
        startNewQuest(quest, currentSurface: currentSurface, surfaces: surfaces, worldBounds: worldBounds, language: settings.language, emitPortal: emitPortal, emitSound: emitSound)
    }

    private func startNewQuest(
        _ quest: DesklingQuest,
        currentSurface: Surface?,
        surfaces: [Surface],
        worldBounds: Rect2D,
        language: AppLanguage,
        emitPortal: (ActivePortal) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        activeQuest = quest
        stateTimer = 0
        stateDuration = quest.duration
        showThought(quest.thoughtText, for: min(2.6, quest.duration))

        switch quest.kind {
        case .swimAcrossScreen:
            triggerSwimAcross(worldBounds: worldBounds, language: language, emitSound: emitSound)

        case .portalWarp:
            triggerPortalWarp(surfaces: surfaces, worldBounds: worldBounds, language: language, emitPortal: emitPortal, emitSound: emitSound)

        case .chaseCursor:
            state = .chasingCursor

        case .leapToLowerSurface, .leapToHigherSurface, .inspectNewWindow,
             .hangOnLetters, .slideOnBar, .bounceOnButton, .hugIconLogo:
            if quest.targetSurfaceID == currentSurface?.id || quest.targetPoint == nil {
                switch quest.kind {
                case .hangOnLetters: state = .hangingFromEdge; emitSound(.grab); return
                case .slideOnBar:    state = .barSliding; squashX = 1.18; squashY = 0.84; return
                case .bounceOnButton:state = .buttonBouncing; emitSound(.jump(species: species)); return
                case .hugIconLogo:   state = .huggingLogo; emitSound(.happyChirp(species: species)); return
                default: break
                }
            }
            if let targetPt = quest.targetPoint {
                if let launchVel = physics.computeJumpVelocity(from: position, to: targetPt, species: species) {
                    let ignore = (quest.kind == .leapToLowerSurface || targetPt.y < position.y - 16) ? currentSurface?.id : nil
                    launchJump(velocity: launchVel, ignoreSurface: ignore, thought: quest.thoughtText, emitSound: emitSound)
                    return
                }
                if let targetID = quest.targetSurfaceID,
                   let targetSurf = surfaces.first(where: { $0.id == targetID }),
                   targetSurf.topY > position.y {
                    let distLeft = abs(position.x - targetSurf.leftX)
                    let distRight = abs(position.x - targetSurf.rightX)
                    if min(distLeft, distRight) < 130 {
                        currentSurfaceID = nil
                        state = (distLeft <= distRight) ? .climbingLeftEdge : .climbingRightEdge
                        facingRight = (state == .climbingLeftEdge)
                        return
                    }
                }
            }
            state = .walking

        case .bellySlideRun:
            state = .bellySliding; squashX = 1.22; squashY = 0.78

        case .snackBreak:
            state = .eating; emitSound(.munch(species: species))

        case .sneakyBathroom, .ledgeFishing, .cliffPeek:
            if let pt = quest.targetPoint, abs(pt.x - position.x) > 12 {
                state = .walking
            } else {
                hasCaughtFish = false
                state = (quest.kind == .ledgeFishing) ? .fishing : (quest.kind == .cliffPeek ? .cliffPeeking : .bathroom)
            }

        case .chaiBreak:    state = .sippingChai; emitSound(.chaiSip)
        case .discoParty:   state = .discoDancing; emitSound(.discoBeat)
        case .detectiveScan:state = .detectiveInspect
        case .paintDoodle:  state = .paintingArt; emitSound(.paintPop)
        case .miniWorkout:  state = .pushups; emitSound(.pushupPop)
        case .cozyNap:      state = .sleeping
        case .appReaction:  state = .appReacting
        case .patrolSurface, .climbToSurface, .greetBuddy:
            state = .walking
        }
    }

    private func launchJump(
        velocity launchVel: Vec2,
        ignoreSurface: String?,
        thought: String,
        emitSound: (SoundCue) -> Void
    ) {
        currentSurfaceID = nil
        ignoredSurfaceID = ignoreSurface
        velocity = launchVel
        facingRight = launchVel.x >= 0
        state = .jumping
        stateTimer = 0
        fallStartY = position.y
        squashX = 0.80
        squashY = 1.24
        showThought(thought, for: 1.6)
        emitSound(.jump(species: species))
    }
}
