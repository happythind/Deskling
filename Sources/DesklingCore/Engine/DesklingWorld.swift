import Foundation

/// Top-level simulation world managing 1–6 Desklings, shared particles, glowing portals,
/// live stories (Parachute-Pop Revenge, Wrestling, Swimming, Portals, Conversations), and sound cues.
public final class DesklingWorld {
    public private(set) var actors: [DesklingActor] = []
    public private(set) var particles: [Particle] = []
    public private(set) var portals: [ActivePortal] = []
    public private(set) var surfaces: [Surface] = []
    public let storyDirector = StoryDirector()
    public var worldBounds: Rect2D
    public var settings: DesklingSettings
    public var context: DesktopContext = DesktopContext()

    /// Callback invoked whenever the simulation emits a cute sound cue.
    public var onSoundCue: ((SoundCue) -> Void)?

    private var knownSurfaceIDs: Set<String> = []
    private var pendingNewSurface: Surface?
    private var buddyGreetCooldown: Double = 0

    public init(worldBounds: Rect2D, settings: DesklingSettings = .defaultSettings) {
        self.worldBounds = worldBounds
        self.settings = settings
        syncRoster(to: settings.activeRoster)
    }

    /// Synchronizes live Deskling actors to match the user's selected character roster (1–6 characters).
    public func syncRoster(to roster: [CharacterSpecies]) {
        let clamped = roster.isEmpty ? [.bloop] : Array(roster.prefix(6))
        settings.activeRoster = clamped

        var remaining = clamped
        var kept: [DesklingActor] = []

        for actor in actors {
            if let idx = remaining.firstIndex(of: actor.species) {
                kept.append(actor)
                remaining.remove(at: idx)
            }
        }

        for (offset, species) in remaining.enumerated() {
            let spawnX = worldBounds.midX + Double(offset - remaining.count / 2) * 86.0
            let spawnY = min(worldBounds.maxY - 120, worldBounds.midY + 150)
            let actor = DesklingActor(species: species, startPosition: Vec2(x: spawnX, y: spawnY))
            actor.state = .parachuting
            actor.showThought(DesklingStrings.text(.greeting(name: species.displayName), language: settings.language), for: 3.0)
            kept.append(actor)
        }

        actors = kept
    }

    /// Updates detected desktop surfaces (windows, UI boxes, bars, icons, letters, dock, floor) and detects newly opened windows.
    public func updateSurfaces(_ newSurfaces: [Surface]) {
        surfaces = newSurfaces
        let currentIDs = Set(newSurfaces.map(\.id))

        if !knownSurfaceIDs.isEmpty {
            let newlyOpened = newSurfaces.first {
                !knownSurfaceIDs.contains($0.id)
                    && ($0.kind == .windowTop || $0.kind == .uiBox)
                    && $0.width >= 60
            }
            if let fresh = newlyOpened {
                pendingNewSurface = fresh
            }
        }
        knownSurfaceIDs = currentIDs
    }

    /// Advances the entire world by `dt` seconds.
    public func step(dt: Double) {
        guard !settings.isPaused else { return }
        let clampedDt = min(max(dt, 0.001), 0.05)

        let freshSurface = pendingNewSurface
        pendingNewSurface = nil

        let emitParticle: (Particle) -> Void = { [weak self] particle in
            self?.spawnParticle(particle)
        }
        let emitPortal: (ActivePortal) -> Void = { [weak self] portal in
            self?.spawnPortal(portal)
        }
        let emitSound = makeSoundEmitter()

        // Step active multi-buddy stories (Parachute Pop Revenge, Wrestling, Conversations)
        storyDirector.step(
            dt: clampedDt,
            actors: actors,
            worldBounds: worldBounds,
            surfaces: surfaces,
            settings: settings,
            emitParticle: emitParticle,
            emitPortal: emitPortal,
            emitSound: emitSound
        )

        for actor in actors {
            actor.step(
                dt: clampedDt,
                worldBounds: worldBounds,
                surfaces: surfaces,
                newlyOpenedSurface: freshSurface,
                context: context,
                settings: settings,
                storyActive: storyDirector.isBusy,
                emitParticle: emitParticle,
                emitPortal: emitPortal,
                emitSound: emitSound
            )
        }

        // Contagious Disco Party OR friendly bilingual conversation when buddies meet!
        buddyGreetCooldown = max(0, buddyGreetCooldown - clampedDt)
        if actors.count >= 2 && buddyGreetCooldown <= 0 && !storyDirector.isBusy {
            for i in 0..<actors.count {
                for j in (i + 1)..<actors.count {
                    let a = actors[i]
                    let b = actors[j]
                    if a.position.distance(to: b.position) < 95 && abs(a.position.y - b.position.y) < 28 {
                        if a.state == .discoDancing && b.state != .discoDancing {
                            b.triggerDiscoParty(language: settings.language, emitSound: emitSound)
                            buddyGreetCooldown = 8.0
                            break
                        } else if b.state == .discoDancing && a.state != .discoDancing {
                            a.triggerDiscoParty(language: settings.language, emitSound: emitSound)
                            buddyGreetCooldown = 8.0
                            break
                        } else if a.position.distance(to: b.position) < 75 && abs(a.position.y - b.position.y) < 20 {
                            if settings.storiesEnabled && Bool.random() {
                                _ = storyDirector.triggerBuddyConversation(actors: [a, b], language: settings.language, emitSound: emitSound)
                            } else {
                                a.triggerGreet(otherX: b.position.x, emitSound: emitSound)
                                b.triggerGreet(otherX: a.position.x, emitSound: emitSound)
                            }
                            buddyGreetCooldown = 14.0
                            break
                        }
                    }
                }
            }
        }

        // Advance and cull glowing portals
        for idx in portals.indices {
            portals[idx].age += clampedDt
        }
        portals.removeAll { $0.isExpired }

        // Advance and cull particles
        for idx in particles.indices {
            particles[idx].age += clampedDt
            switch particles[idx].kind {
            case .crumb, .popcorn, .bathroomMist, .fishSplash, .paintDot, .parachuteScrap:
                particles[idx].velocity.y -= 290.0 * clampedDt
            case .heart, .zzz, .musicNote, .sparkle, .steam, .rainbowStar, .dizzyStar, .bubble, .fireSpark:
                particles[idx].velocity.x += sin(particles[idx].age * 6.0) * 14.0 * clampedDt
            case .popPellet, .portalRing, .powBurst:
                break
            case .dustPuff, .sweat:
                particles[idx].velocity.x *= pow(0.25, clampedDt)
            }
            particles[idx].position.x += particles[idx].velocity.x * clampedDt
            particles[idx].position.y += particles[idx].velocity.y * clampedDt
        }
        particles.removeAll { $0.isExpired }
    }

    public func actor(at point: Vec2) -> DesklingActor? {
        for actor in actors.reversed() {
            if actor.hitRect(characterSize: settings.characterSize).contains(point) {
                return actor
            }
        }
        return nil
    }

    public func registerDropSurface(_ surface: Surface) {
        if !surfaces.contains(where: { $0.id == surface.id }) {
            surfaces.append(surface)
        }
    }

    public func bestDropSurface(near point: Vec2) -> Surface? {
        var best: Surface?
        var bestScore = Double.infinity
        for surf in surfaces {
            guard surf.kind != .screenFloor else { continue }
            let hitExpanded = Rect2D(
                x: surf.leftX - 18,
                y: surf.bottomY - 26,
                width: surf.width + 36,
                height: surf.height + 64
            )
            guard hitExpanded.contains(point) else { continue }
            let areaPenalty = (surf.width * surf.height) / 50_000.0
            let distToTop = abs(point.y - surf.topY) + abs(point.x - surf.midX) * 0.25
            let score = distToTop + areaPenalty
            if score < bestScore {
                bestScore = score
                best = surf
            }
        }
        return best
    }

    public func spawnParticle(_ particle: Particle) {
        if particles.count < 200 {
            particles.append(particle)
        }
    }

    public func spawnPortal(_ portal: ActivePortal) {
        if portals.count < 8 {
            portals.append(portal)
        }
    }

    // MARK: - Studio & Menu Bar Story / Antics Triggers

    public func feedAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerEatNow(language: settings.language, emitSound: emitSound) }
    }

    public func partyAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerDiscoParty(language: settings.language, emitSound: emitSound) }
    }

    public func chaiAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerChaiBreak(language: settings.language, emitSound: emitSound) }
    }

    public func fishAll() {
        for actor in actors { actor.triggerFishing(surfaces: surfaces, language: settings.language) }
    }

    public func jumpAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerPlayfulJump(surfaces: surfaces, language: settings.language, emitSound: emitSound) }
    }

    public func swimAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerSwimAcross(worldBounds: worldBounds, language: settings.language, emitSound: emitSound) }
    }

    public func portalWarpAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors {
            actor.triggerPortalWarp(
                surfaces: surfaces,
                worldBounds: worldBounds,
                language: settings.language,
                emitPortal: { [weak self] p in self?.spawnPortal(p) },
                emitSound: emitSound
            )
        }
    }

    public func triggerStory(_ story: MiniStoryKind) {
        let emitSound = makeSoundEmitter()
        // Auto-add a second buddy briefly if user triggers a 2-buddy story while only 1 is active
        if (story == .parachutePopRevenge || story == .cuteWrestling || story == .buddyConversation) && actors.count < 2 {
            let partner: CharacterSpecies = (actors.first?.species == .mochi) ? .bloop : .mochi
            syncRoster(to: settings.activeRoster + [partner])
        }
        switch story {
        case .parachutePopRevenge:
            _ = storyDirector.triggerParachutePopRevenge(actors: actors, worldBounds: worldBounds, surfaces: surfaces, language: settings.language, emitSound: emitSound)
        case .cuteWrestling:
            _ = storyDirector.triggerCuteWrestling(actors: actors, worldBounds: worldBounds, surfaces: surfaces, language: settings.language, emitSound: emitSound)
        case .aquariumSwim:
            swimAll()
        case .portalWarp:
            portalWarpAll()
        case .buddyConversation:
            _ = storyDirector.triggerBuddyConversation(actors: actors, language: settings.language, emitSound: emitSound)
        }
    }

    private func makeSoundEmitter() -> (SoundCue) -> Void {
        { [weak self] cue in
            guard let self, self.settings.soundEnabled else { return }
            self.onSoundCue?(cue)
        }
    }
}
