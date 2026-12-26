import Foundation

/// High-level story genres that can run autonomously or be triggered on demand from Deskling Studio.
public enum MiniStoryKind: String, CaseIterable, Identifiable, Sendable {
    case parachutePopRevenge
    case cuteWrestling
    case aquariumSwim
    case portalWarp
    case buddyConversation

    public var id: String { rawValue }
}

/// Active multi-actor mini-story choreography managed by `DesklingWorld`.
public final class StoryDirector {
    public enum ActiveStory {
        case parachutePopRevenge(
            victimID: UUID,
            shooterID: UUID,
            phase: Int, // 0 = shooting parachute, 1 = plummeting, 2 = marching to fight
            timer: Double,
            shotTimer: Double
        )
        case cuteWrestling(
            winnerID: UUID,
            loserID: UUID,
            phase: Int, // 0 = dust tumble, 1 = lifting overhead, 2 = slammed & laughing
            timer: Double,
            fxTimer: Double
        )
        case buddyConversation(
            speakerID: UUID,
            listenerID: UUID,
            line1: String,
            line2: String,
            replied: Bool,
            timer: Double
        )
    }

    public private(set) var activeStory: ActiveStory?
    private var autoStoryCooldown: Double = 16.0

    public init() {}

    public var isBusy: Bool { activeStory != nil }

    // MARK: - Story Starters

    public func triggerParachutePopRevenge(
        actors: [DesklingActor],
        worldBounds: Rect2D,
        surfaces: [Surface],
        language: AppLanguage,
        emitSound: (SoundCue) -> Void
    ) -> Bool {
        guard actors.count >= 2 else { return false }
        let victim = actors[0]
        let shooter = actors[1]
        guard !victim.isBeingDragged && !shooter.isBeingDragged else { return false }

        // Place shooter cleanly on a solid ledge or floor in middle of screen
        let baseSurface = surfaces.first(where: { $0.kind == .windowTop && $0.width >= 200 && $0.topY < worldBounds.height * 0.55 })
            ?? surfaces.first(where: { $0.kind == .dock })
            ?? surfaces.first(where: { $0.kind == .screenFloor })

        if let surf = baseSurface {
            shooter.position = Vec2(x: min(max(surf.midX + 90, surf.leftX + 24), max(surf.leftX + 24, surf.rightX - 24)), y: surf.topY)
            shooter.currentSurfaceID = surf.id
        } else {
            shooter.position = Vec2(x: worldBounds.midX + 110, y: worldBounds.minY)
        }
        shooter.velocity = .zero
        shooter.state = .shootingParachute
        shooter.stateTimer = 0
        shooter.stateDuration = 4.0
        shooter.facingRight = false
        shooter.activeQuest = nil
        shooter.showThought(DesklingStrings.text(.parachuteShotCaller, language: language), for: 2.5)

        // Launch victim floating down on a parachute up & to the left of shooter!
        victim.currentSurfaceID = nil
        victim.ignoredSurfaceID = nil
        victim.position = Vec2(
            x: max(worldBounds.minX + 120, shooter.position.x - 165),
            y: min(worldBounds.maxY - 90, shooter.position.y + 340)
        )
        victim.velocity = Vec2(x: 12, y: -48)
        victim.facingRight = true
        victim.state = .parachuting
        victim.stateTimer = 0
        victim.stateDuration = 4.0
        victim.activeQuest = nil
        victim.showThought(DesklingStrings.text(.parachuteOpen, language: language), for: 2.2)
        emitSound(.parachuteOpen)

        activeStory = .parachutePopRevenge(
            victimID: victim.id,
            shooterID: shooter.id,
            phase: 0,
            timer: 0,
            shotTimer: 0.45
        )
        autoStoryCooldown = 26.0
        return true
    }

    public func triggerCuteWrestling(
        actors: [DesklingActor],
        winner: DesklingActor? = nil,
        loser: DesklingActor? = nil,
        worldBounds: Rect2D,
        surfaces: [Surface],
        language: AppLanguage,
        emitSound: (SoundCue) -> Void
    ) -> Bool {
        guard actors.count >= 2 else { return false }
        let a = winner ?? actors[0]
        let b = loser ?? actors.first(where: { $0.id != a.id })!
        guard !a.isBeingDragged && !b.isBeingDragged else { return false }

        // Meet together on fighter A's current surface (or floor/dock)
        let arenaSurf = surfaces.first(where: { $0.id == a.currentSurfaceID && $0.width >= 90 })
            ?? surfaces.first(where: { $0.kind == .windowTop && $0.width >= 180 })
            ?? surfaces.first(where: { $0.kind == .dock })
            ?? surfaces.first(where: { $0.kind == .screenFloor })

        let centerX = arenaSurf?.midX ?? worldBounds.midX
        let arenaY = arenaSurf?.topY ?? worldBounds.minY

        a.position = Vec2(x: centerX - 18, y: arenaY)
        b.position = Vec2(x: centerX + 18, y: arenaY)
        a.currentSurfaceID = arenaSurf?.id
        b.currentSurfaceID = arenaSurf?.id
        a.velocity = .zero
        b.velocity = .zero
        a.facingRight = true
        b.facingRight = false
        a.activeQuest = nil
        b.activeQuest = nil
        a.state = .wrestling
        b.state = .wrestling
        a.stateTimer = 0
        b.stateTimer = 0
        a.stateDuration = 5.0
        b.stateDuration = 5.0
        a.showThought(DesklingStrings.text(.wrestleStart, language: language), for: 2.2)
        b.showThought("Bring it! 🥊", for: 2.0)
        emitSound(.wrestlePow)

        activeStory = .cuteWrestling(
            winnerID: a.id,
            loserID: b.id,
            phase: 0,
            timer: 0,
            fxTimer: 0.15
        )
        autoStoryCooldown = 24.0
        return true
    }

    public func triggerBuddyConversation(
        actors: [DesklingActor],
        language: AppLanguage,
        emitSound: (SoundCue) -> Void
    ) -> Bool {
        guard actors.count >= 2 else { return false }
        for i in 0..<actors.count {
            for j in (i + 1)..<actors.count {
                let a = actors[i]
                let b = actors[j]
                if !a.isBeingDragged && !b.isBeingDragged
                    && a.position.distance(to: b.position) < 220
                    && abs(a.position.y - b.position.y) < 35 {
                    let pair = DesklingStrings.randomConversation(language: language)
                    a.facingRight = b.position.x >= a.position.x
                    b.facingRight = a.position.x >= b.position.x
                    a.state = .conversing
                    b.state = .conversing
                    a.stateTimer = 0
                    b.stateTimer = 0
                    a.stateDuration = 4.2
                    b.stateDuration = 4.2
                    a.activeQuest = nil
                    b.activeQuest = nil
                    a.showThought(pair.first, for: 2.4)
                    emitSound(.chatBlip(species: a.species))
                    activeStory = .buddyConversation(
                        speakerID: a.id,
                        listenerID: b.id,
                        line1: pair.first,
                        line2: pair.reply,
                        replied: false,
                        timer: 0
                    )
                    autoStoryCooldown = 18.0
                    return true
                }
            }
        }
        return false
    }

    // MARK: - Story Update Tick

    public func step(
        dt: Double,
        actors: [DesklingActor],
        worldBounds: Rect2D,
        surfaces: [Surface],
        settings: DesklingSettings,
        emitParticle: (Particle) -> Void,
        emitPortal: (ActivePortal) -> Void,
        emitSound: (SoundCue) -> Void
    ) {
        let lang = settings.language

        // Autonomous story scheduling when no story is currently running
        if activeStory == nil {
            guard settings.storiesEnabled else { return }
            autoStoryCooldown -= dt
            if autoStoryCooldown <= 0 {
                autoStoryCooldown = Double.random(in: 22.0...36.0)
                let roll = Double.random(in: 0...1)
                if actors.count >= 2 && roll < 0.28 {
                    _ = triggerParachutePopRevenge(actors: actors, worldBounds: worldBounds, surfaces: surfaces, language: lang, emitSound: emitSound)
                } else if actors.count >= 2 && roll < 0.54 {
                    _ = triggerCuteWrestling(actors: actors, worldBounds: worldBounds, surfaces: surfaces, language: lang, emitSound: emitSound)
                } else if actors.count >= 2 && roll < 0.74 {
                    _ = triggerBuddyConversation(actors: actors, language: lang, emitSound: emitSound)
                } else if let swimmer = actors.randomElement(), !swimmer.isBeingDragged {
                    if Bool.random() {
                        swimmer.triggerSwimAcross(worldBounds: worldBounds, language: lang, emitSound: emitSound)
                    } else {
                        swimmer.triggerPortalWarp(surfaces: surfaces, worldBounds: worldBounds, language: lang, emitPortal: emitPortal, emitSound: emitSound)
                    }
                }
            }
            return
        }

        switch activeStory {
        case .parachutePopRevenge(let victimID, let shooterID, var phase, var timer, var shotTimer):
            guard let victim = actors.first(where: { $0.id == victimID }),
                  let shooter = actors.first(where: { $0.id == shooterID }),
                  !victim.isBeingDragged && !shooter.isBeingDragged else {
                activeStory = nil
                return
            }

            timer += dt
            if phase == 0 {
                // Victim glides slowly downward while shooter fires cute pop pellets upward!
                victim.state = .parachuting
                victim.velocity = Vec2(x: sin(timer * 3.0) * 16, y: -38)
                shooter.state = .shootingParachute
                shooter.facingRight = victim.position.x >= shooter.position.x

                shotTimer -= dt
                if shotTimer <= 0 && timer < 1.85 {
                    shotTimer = 0.48
                    let aimX = victim.position.x - shooter.position.x
                    let aimY = (victim.position.y + 52) - (shooter.position.y + 22)
                    let dist = max(1, hypot(aimX, aimY))
                    emitParticle(Particle(
                        kind: .popPellet,
                        position: Vec2(x: shooter.position.x + (shooter.facingRight ? 18 : -18), y: shooter.position.y + 22),
                        velocity: Vec2(x: (aimX / dist) * 520, y: (aimY / dist) * 520),
                        lifetime: min(0.7, dist / 520.0 + 0.05),
                        size: 7
                    ))
                    emitSound(.popShot)
                }

                // POP THE PARACHUTE!
                if timer >= 1.95 {
                    phase = 1
                    timer = 0
                    victim.state = .plummeting
                    victim.velocity = Vec2(x: (shooter.position.x > victim.position.x ? -35 : 35), y: -60)
                    victim.showThought(DesklingStrings.text(.parachutePopped, language: lang), for: 2.2)
                    shooter.state = .happyPet
                    shooter.showThought("Oops hehe! 🤭", for: 1.5)
                    emitSound(.parachutePop)
                    for i in 0..<8 {
                        emitParticle(Particle(
                            kind: .parachuteScrap,
                            position: Vec2(x: victim.position.x + Double.random(in: -14...14), y: victim.position.y + 54),
                            velocity: Vec2(x: Double.random(in: -120...120), y: Double.random(in: 40...150)),
                            lifetime: 1.1,
                            size: Double.random(in: 6...9),
                            colorIndex: i % 2
                        ))
                    }
                }
                activeStory = .parachutePopRevenge(victimID: victimID, shooterID: shooterID, phase: phase, timer: timer, shotTimer: shotTimer)
            } else if phase == 1 {
                // Wait until victim hits the ground/surface or 2.2s timeout
                if victim.state != .plummeting && victim.state != .falling && victim.state != .parachuting {
                    phase = 2
                    timer = 0
                    victim.showThought(DesklingStrings.text(.parachuteRevenge, language: lang), for: 2.0)
                    victim.facingRight = shooter.position.x >= victim.position.x
                } else if timer > 2.4 {
                    phase = 2
                    timer = 0
                }
                activeStory = .parachutePopRevenge(victimID: victimID, shooterID: shooterID, phase: phase, timer: timer, shotTimer: shotTimer)
            } else {
                // Victim gets revenge -> launches right into a Cute Wrestling Match with the shooter!
                if timer >= 1.05 {
                    activeStory = nil
                    _ = triggerCuteWrestling(
                        actors: actors,
                        winner: victim,
                        loser: shooter,
                        worldBounds: worldBounds,
                        surfaces: surfaces,
                        language: lang,
                        emitSound: emitSound
                    )
                } else {
                    activeStory = .parachutePopRevenge(victimID: victimID, shooterID: shooterID, phase: phase, timer: timer, shotTimer: shotTimer)
                }
            }

        case .cuteWrestling(let winnerID, let loserID, var phase, var timer, var fxTimer):
            guard let winner = actors.first(where: { $0.id == winnerID }),
                  let loser = actors.first(where: { $0.id == loserID }),
                  !winner.isBeingDragged && !loser.isBeingDragged else {
                activeStory = nil
                return
            }

            timer += dt
            fxTimer -= dt

            if phase == 0 {
                // Hilarious cartoon dust-cloud wrestling tumble!
                winner.state = .wrestling
                loser.state = .wrestling
                let centerX = (winner.position.x + loser.position.x) * 0.5
                let baseY = winner.position.y
                winner.position.x = centerX + sin(timer * 14.0) * 16.0
                loser.position.x = centerX - sin(timer * 14.0) * 16.0
                loser.position.y = baseY

                if fxTimer <= 0 {
                    fxTimer = 0.28
                    emitParticle(Particle(
                        kind: Bool.random() ? .powBurst : .dustPuff,
                        position: Vec2(x: centerX + Double.random(in: -22...22), y: baseY + Double.random(in: 12...40)),
                        velocity: Vec2(x: Double.random(in: -45...45), y: Double.random(in: 24...65)),
                        lifetime: 0.65,
                        size: Double.random(in: 10...14),
                        colorIndex: Int.random(in: 0...5)
                    ))
                    emitSound(.wrestlePow)
                }

                if timer >= 2.0 {
                    phase = 1
                    timer = 0
                    winner.state = .liftingBuddy
                    loser.state = .bodySlammed
                    loser.currentSurfaceID = nil
                    winner.showThought(DesklingStrings.text(.wrestleLift, language: lang), for: 1.4)
                    loser.showThought("WHOA!! 😵‍💫", for: 1.4)
                    emitSound(.grab)
                }
                activeStory = .cuteWrestling(winnerID: winnerID, loserID: loserID, phase: phase, timer: timer, fxTimer: fxTimer)
            } else if phase == 1 {
                // Winner hoists Loser overhead and spins!
                winner.state = .liftingBuddy
                loser.state = .bodySlammed
                loser.position = Vec2(x: winner.position.x + sin(timer * 12.0) * 5.0, y: winner.position.y + settings.characterSize * 0.92)
                loser.velocity = .zero

                if timer >= 1.15 {
                    phase = 2
                    timer = 0
                    // Playful toss/body-slam across the ledge!
                    let tossDir = winner.position.x > worldBounds.midX ? -1.0 : 1.0
                    winner.facingRight = tossDir > 0
                    loser.velocity = Vec2(x: tossDir * 290, y: 310)
                    loser.state = .bodySlammed
                    loser.fallStartY = loser.position.y
                    loser.ignoredSurfaceID = nil
                    winner.state = .happyPet
                    winner.stateTimer = 0
                    winner.stateDuration = 2.0
                    winner.showThought(DesklingStrings.text(.wrestleLaugh, language: lang), for: 2.2)
                    loser.showThought(DesklingStrings.text(.wrestleSlammed, language: lang), for: 2.2)
                    emitSound(.wrestlePow)
                    for _ in 0..<5 {
                        emitParticle(Particle(
                            kind: .powBurst,
                            position: Vec2(x: winner.position.x, y: winner.position.y + 38),
                            velocity: Vec2(x: Double.random(in: -80...80), y: Double.random(in: 30...90)),
                            lifetime: 0.7,
                            size: 12,
                            colorIndex: Int.random(in: 0...5)
                        ))
                    }
                }
                activeStory = .cuteWrestling(winnerID: winnerID, loserID: loserID, phase: phase, timer: timer, fxTimer: fxTimer)
            } else {
                // Done once loser lands or after 1.6s
                if timer >= 1.6 {
                    activeStory = nil
                } else {
                    activeStory = .cuteWrestling(winnerID: winnerID, loserID: loserID, phase: phase, timer: timer, fxTimer: fxTimer)
                }
            }

        case .buddyConversation(let speakerID, let listenerID, let line1, let line2, var replied, var timer):
            guard let speaker = actors.first(where: { $0.id == speakerID }),
                  let listener = actors.first(where: { $0.id == listenerID }) else {
                activeStory = nil
                return
            }
            timer += dt
            if !replied && timer >= 1.75 {
                replied = true
                listener.showThought(line2, for: 2.3)
                emitSound(.chatBlip(species: listener.species))
            }
            if timer >= 4.0 {
                speaker.state = .waving
                listener.state = .waving
                speaker.stateTimer = 0; speaker.stateDuration = 1.2
                listener.stateTimer = 0; listener.stateDuration = 1.2
                activeStory = nil
            } else {
                activeStory = .buddyConversation(speakerID: speakerID, listenerID: listenerID, line1: line1, line2: line2, replied: replied, timer: timer)
            }

        case .none:
            break
        }
    }
}
