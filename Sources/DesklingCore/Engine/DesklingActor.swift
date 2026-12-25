import Foundation

/// A single live Deskling character entity with physics, animations, journeys, and interactions.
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

    /// Bounding hitbox in AppKit screen coordinates for mouse hover, petting, and dragging.
    public func hitRect(characterSize: Double) -> Rect2D {
        let w = characterSize * 1.15
        let h = characterSize * 1.15
        return Rect2D(x: position.x - w * 0.5, y: position.y, width: w, height: h)
    }

    // MARK: - User Interactions

    public func beginDrag(at point: Vec2, emitSound: (SoundCue) -> Void) {
        isBeingDragged = true
        state = .dragged
        activeQuest = nil
        currentSurfaceID = nil
        velocity = .zero
        squashX = 0.86
        squashY = 1.16
        showThought("Whoa! 😮", for: 1.6)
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

    public func endDrag() {
        guard isBeingDragged else { return }
        isBeingDragged = false
        state = .falling
        fallStartY = position.y
        ignoredSurfaceID = nil
    }

    /// Call when cursor gently moves over the character without clicking.
    public func registerHoverPet(
        cursor: Vec2,
        emitParticle: (Particle) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        guard !isBeingDragged, state != .falling, state != .jumping, state != .parachuting else {
            lastPetPoint = nil
            return
        }
        if let prev = lastPetPoint {
            petAccumulatedDistance += prev.distance(to: cursor)
        }
        lastPetPoint = cursor

        if petAccumulatedDistance > 38 {
            petAccumulatedDistance = 0
            state = .happyPet
            stateTimer = 0
            stateDuration = 1.3
            squashX = 1.18
            squashY = 0.84
            showThought("Hehe ❤️", for: 1.5)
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

    // MARK: - Triggered Quick Actions (from Menu Bar or Context Menu)

    public func triggerEatNow(emitSound: (SoundCue) -> Void) {
        guard !isBeingDragged else { return }
        state = .eating
        stateTimer = 0
        stateDuration = 5.5
        activeQuest = nil
        showThought("Yum! \(species.favoriteSnackName) 🍽️", for: 3.0)
        emitSound(.munch(species: species))
    }

    public func triggerPlayfulJump(surfaces: [Surface], emitSound: (SoundCue) -> Void) {
        guard !isBeingDragged else { return }
        let current = surfaces.first { $0.id == currentSurfaceID }
        let others = surfaces.filter { $0.id != currentSurfaceID && $0.width >= 40 }.shuffled()

        for targetSurf in others {
            let targetX = targetSurf.midX + Double.random(in: -min(40, targetSurf.width * 0.25)...min(40, targetSurf.width * 0.25))
            if let v = physics.computeJumpVelocity(from: position, to: Vec2(x: targetX, y: targetSurf.topY), species: species) {
                launchJump(velocity: v, ignoreSurface: current?.id, thought: "Boing! ✨", emitSound: emitSound)
                return
            }
        }
        // Fallback cute hop in place
        launchJump(
            velocity: Vec2(x: (facingRight ? 1 : -1) * 95, y: 420),
            ignoreSurface: nil,
            thought: "Hop! ✨",
            emitSound: emitSound
        )
    }

    public func triggerBathroomGag(surfaces: [Surface]) {
        guard !isBeingDragged else { return }
        state = .bathroom
        stateTimer = 0
        stateDuration = 4.2
        activeQuest = nil
        showThought("Excuse me! 🫣", for: 2.8)
        if let surf = surfaces.first(where: { $0.id == currentSurfaceID }) {
            let nearRight = abs(position.x - surf.rightX) < abs(position.x - surf.leftX)
            facingRight = nearRight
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
        emitParticle: (Particle) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        let clampedDt = min(max(dt, 0.001), 0.05)
        animTime += clampedDt
        stateTimer += clampedDt
        stepSoundCooldown = max(0, stepSoundCooldown - clampedDt)
        particleEmitCooldown = max(0, particleEmitCooldown - clampedDt)

        // Elastic squash/stretch relaxation back to (1, 1)
        let relax = min(1.0, clampedDt * 12.0)
        squashX += (1.0 - squashX) * relax
        squashY += (1.0 - squashY) * relax

        // Thought bubble countdown
        if thoughtTimer > 0 {
            thoughtTimer -= clampedDt
            if thoughtTimer <= 0 {
                thoughtText = nil
            }
        }

        // Cute blinking cadence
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

        if isBeingDragged {
            return
        }

        let currentSurface = surfaces.first { $0.id == currentSurfaceID }

        // If a brand new window just opened and we are grounded & relaxed, react eagerly!
        if let fresh = newlyOpenedSurface,
           fresh.id != currentSurfaceID,
           (state == .idle || state == .walking || state == .sitting || state == .sleeping) {
            startNewQuest(
                planner.planNextQuest(
                    for: position,
                    currentSurface: currentSurface,
                    species: species,
                    surfaces: surfaces,
                    newlyOpenedSurface: fresh,
                    context: context,
                    settings: settings
                ),
                currentSurface: currentSurface,
                surfaces: surfaces,
                emitSound: emitSound
            )
        }

        switch state {
        case .jumping, .falling, .parachuting:
            stepAirborne(
                dt: clampedDt,
                worldBounds: worldBounds,
                surfaces: surfaces,
                emitParticle: emitParticle,
                emitSound: emitSound
            )

        case .climbingLeftEdge, .climbingRightEdge:
            stepClimbing(dt: clampedDt, surfaces: surfaces, emitSound: emitSound)

        case .walking, .bellySliding:
            stepGroundedMove(
                dt: clampedDt,
                worldBounds: worldBounds,
                currentSurface: currentSurface,
                surfaces: surfaces,
                context: context,
                settings: settings,
                emitParticle: emitParticle,
                emitSound: emitSound
            )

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
                if Double.random(in: 0...1) < 0.45 {
                    emitSound(.munch(species: species))
                }
            }
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(
                    currentSurface: currentSurface,
                    surfaces: surfaces,
                    context: context,
                    settings: settings,
                    emitSound: emitSound
                )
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
                if stateTimer < 0.35 {
                    emitSound(.bathroomSplash)
                }
            }
            if stateTimer >= stateDuration {
                showThought("Aah, much better! 😌", for: 1.8)
                pickNextAutonomousAction(
                    currentSurface: currentSurface,
                    surfaces: surfaces,
                    context: context,
                    settings: settings,
                    emitSound: emitSound
                )
            }

        case .sleeping:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 1.15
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
                pickNextAutonomousAction(
                    currentSurface: currentSurface,
                    surfaces: surfaces,
                    context: context,
                    settings: settings,
                    emitSound: emitSound
                )
            }

        case .appReacting:
            verifySupportOrFall(currentSurface: currentSurface)
            if particleEmitCooldown <= 0 {
                particleEmitCooldown = 0.75
                let pKind: ParticleKind
                switch context.activeAppCategory {
                case .music: pKind = .musicNote
                case .video: pKind = .popcorn
                default:     pKind = .sparkle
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
                pickNextAutonomousAction(
                    currentSurface: currentSurface,
                    surfaces: surfaces,
                    context: context,
                    settings: settings,
                    emitSound: emitSound
                )
            }

        case .idle, .sitting, .happyPet, .waving, .peeking:
            verifySupportOrFall(currentSurface: currentSurface)
            if stateTimer >= stateDuration {
                pickNextAutonomousAction(
                    currentSurface: currentSurface,
                    surfaces: surfaces,
                    context: context,
                    settings: settings,
                    emitSound: emitSound
                )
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
        // Keep snapped to moving window top!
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
            if velocity.y < -120 && (fallStartY - position.y) > PhysicsEngine.parachuteTriggerHeight {
                state = .parachuting
                if !species.naturalGlider {
                    showThought("Parachute! ☂️", for: 1.4)
                    emitSound(.parachuteOpen)
                }
            }
        }

        position.x += velocity.x * dt
        position.y += velocity.y * dt

        // Soft screen boundary bounce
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

        // Check landing on any surface top ledge
        if velocity.y <= 0 {
            if let landed = physics.findLandingSurface(
                x: position.x,
                previousY: prevY,
                nextY: position.y,
                surfaces: surfaces,
                ignoredSurfaceID: ignoredSurfaceID
            ) {
                landOn(surface: landed, emitParticle: emitParticle, emitSound: emitSound)
                return
            }
        }

        // Safety floor clamp
        if position.y <= worldBounds.minY {
            position.y = worldBounds.minY
            velocity = .zero
            squashX = 1.24
            squashY = 0.78
            currentSurfaceID = surfaces.first(where: { $0.kind == .screenFloor })?.id
            ignoredSurfaceID = nil
            state = .idle
            stateTimer = 0
            stateDuration = 1.2
            emitSound(.land(species: species))
        }
    }

    private func landOn(
        surface: Surface,
        emitParticle: (Particle) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        position.y = surface.topY
        position.x = min(max(position.x, surface.leftX + 10), max(surface.leftX + 10, surface.rightX - 10))
        velocity = .zero
        currentSurfaceID = surface.id
        ignoredSurfaceID = nil
        squashX = 1.25
        squashY = 0.76
        emitSound(.land(species: species))

        for _ in 0..<3 {
            emitParticle(Particle(
                kind: .dustPuff,
                position: Vec2(x: position.x + Double.random(in: -10...10), y: position.y + 2),
                velocity: Vec2(x: Double.random(in: -35...35), y: Double.random(in: 12...28)),
                lifetime: 0.45,
                size: 5
            ))
        }

        // Follow up quest arrival behavior
        if let quest = activeQuest {
            activeQuest = nil
            switch quest.kind {
            case .snackBreak:
                state = .eating
                stateTimer = 0
                stateDuration = quest.duration
                showThought(quest.thoughtText, for: 2.5)
            case .sneakyBathroom:
                state = .bathroom
                stateTimer = 0
                stateDuration = quest.duration
                showThought(quest.thoughtText, for: 2.5)
            case .inspectNewWindow:
                state = .sitting
                stateTimer = 0
                stateDuration = 2.6
                showThought("Comfy spot! ✨", for: 2.0)
            default:
                state = .idle
                stateTimer = 0
                stateDuration = Double.random(in: 1.2...2.5)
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
            showThought("Made it! 🏔️", for: 1.8)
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
        emitSound: (SoundCue) -> Void
    ) {
        guard let surf = currentSurface else {
            state = .falling
            fallStartY = position.y
            return
        }

        // Keep feet snapped vertically to the window ledge even if user drags the window
        position.y = surf.topY

        let speed = (state == .bellySliding) ? (species.walkSpeed * 1.95) : species.walkSpeed
        let targetX = activeQuest?.targetPoint?.x ?? (facingRight ? surf.rightX - 16 : surf.leftX + 16)
        let dx = targetX - position.x

        if abs(dx) <= 6.0 || stateTimer >= stateDuration {
            // Reached destination on this ledge
            if let quest = activeQuest {
                activeQuest = nil
                switch quest.kind {
                case .sneakyBathroom:
                    facingRight = (position.x >= surf.midX)
                    state = .bathroom
                    stateTimer = 0
                    stateDuration = quest.duration
                    showThought(quest.thoughtText, for: 2.5)
                    return
                case .snackBreak:
                    state = .eating
                    stateTimer = 0
                    stateDuration = quest.duration
                    showThought(quest.thoughtText, for: 2.5)
                    return
                default:
                    break
                }
            }
            pickNextAutonomousAction(
                currentSurface: surf,
                surfaces: surfaces,
                context: context,
                settings: settings,
                emitSound: emitSound
            )
            return
        }

        facingRight = dx >= 0
        position.x += (facingRight ? 1.0 : -1.0) * speed * dt

        if state == .bellySliding && particleEmitCooldown <= 0 {
            particleEmitCooldown = 0.14
            emitParticle(Particle(
                kind: .sparkle,
                position: Vec2(x: position.x - (facingRight ? 12 : -12), y: position.y + 4),
                velocity: Vec2(x: (facingRight ? -24 : 24), y: Double.random(in: 8...22)),
                lifetime: 0.4,
                size: 4
            ))
        } else if stepSoundCooldown <= 0 {
            stepSoundCooldown = 0.36
            emitSound(.step(species: species))
        }

        // Check if walked past the ledge edge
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
        context: DesktopContext,
        settings: DesklingSettings,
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
        startNewQuest(quest, currentSurface: currentSurface, surfaces: surfaces, emitSound: emitSound)
    }

    private func startNewQuest(
        _ quest: DesklingQuest,
        currentSurface: Surface?,
        surfaces: [Surface],
        emitSound: (SoundCue) -> Void
    ) {
        activeQuest = quest
        stateTimer = 0
        stateDuration = quest.duration
        showThought(quest.thoughtText, for: min(2.6, quest.duration))

        switch quest.kind {
        case .leapToLowerSurface, .leapToHigherSurface, .inspectNewWindow:
            if let targetPt = quest.targetPoint {
                if let launchVel = physics.computeJumpVelocity(from: position, to: targetPt, species: species) {
                    let ignore = (quest.kind == .leapToLowerSurface) ? currentSurface?.id : nil
                    launchJump(velocity: launchVel, ignoreSurface: ignore, thought: quest.thoughtText, emitSound: emitSound)
                    return
                }
                // Too tall to jump directly? Climb the side of the target window if close!
                if let targetID = quest.targetSurfaceID,
                   let targetSurf = surfaces.first(where: { $0.id == targetID }),
                   targetSurf.topY > position.y {
                    let distLeft = abs(position.x - targetSurf.leftX)
                    let distRight = abs(position.x - targetSurf.rightX)
                    if min(distLeft, distRight) < 120 {
                        currentSurfaceID = nil
                        state = (distLeft <= distRight) ? .climbingLeftEdge : .climbingRightEdge
                        facingRight = (state == .climbingLeftEdge)
                        return
                    }
                }
            }
            state = .walking

        case .bellySlideRun:
            state = .bellySliding
            squashX = 1.22
            squashY = 0.78

        case .snackBreak:
            if quest.targetSurfaceID == currentSurface?.id || quest.targetPoint == nil {
                state = .eating
                emitSound(.munch(species: species))
            } else if let pt = quest.targetPoint,
                      let v = physics.computeJumpVelocity(from: position, to: pt, species: species) {
                launchJump(velocity: v, ignoreSurface: nil, thought: "Snack spot! 🍽️", emitSound: emitSound)
            } else {
                state = .eating
            }

        case .sneakyBathroom:
            if let pt = quest.targetPoint, abs(pt.x - position.x) > 12 {
                state = .walking
            } else {
                state = .bathroom
            }

        case .cozyNap:
            state = .sleeping

        case .appReaction:
            state = .appReacting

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
