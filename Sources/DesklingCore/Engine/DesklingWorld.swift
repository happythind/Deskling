import Foundation

/// Top-level simulation world managing 1–4 Desklings, shared particles, newly opened windows, and sound cues.
public final class DesklingWorld {
    public private(set) var actors: [DesklingActor] = []
    public private(set) var particles: [Particle] = []
    public private(set) var surfaces: [Surface] = []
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

    /// Synchronizes live Deskling actors to match the user's selected character roster (1–4 characters).
    public func syncRoster(to roster: [CharacterSpecies]) {
        let clamped = roster.isEmpty ? [.bloop] : Array(roster.prefix(4))
        settings.activeRoster = clamped

        // Keep existing actors whose species remain in the roster; spawn new ones for additions.
        var remaining = clamped
        var kept: [DesklingActor] = []

        for actor in actors {
            if let idx = remaining.firstIndex(of: actor.species) {
                kept.append(actor)
                remaining.remove(at: idx)
            }
        }

        for (offset, species) in remaining.enumerated() {
            let spawnX = worldBounds.midX + Double(offset - remaining.count / 2) * 84.0
            let spawnY = min(worldBounds.maxY - 120, worldBounds.midY + 140)
            let actor = DesklingActor(species: species, startPosition: Vec2(x: spawnX, y: spawnY))
            actor.state = .parachuting
            actor.showThought("Hi! I'm \(species.displayName)! ✨", for: 3.0)
            kept.append(actor)
        }

        actors = kept
    }

    /// Updates detected desktop surfaces (windows, UI boxes, dock, floor) and detects newly opened windows.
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
            guard let self else { return }
            if self.particles.count < 140 {
                self.particles.append(particle)
            }
        }

        let emitSound: (SoundCue) -> Void = { [weak self] cue in
            guard let self, self.settings.soundEnabled else { return }
            self.onSoundCue?(cue)
        }

        for actor in actors {
            actor.step(
                dt: clampedDt,
                worldBounds: worldBounds,
                surfaces: surfaces,
                newlyOpenedSurface: freshSurface,
                context: context,
                settings: settings,
                emitParticle: emitParticle,
                emitSound: emitSound
            )
        }

        // Multi-buddy friendly wave OR contagious disco dance party!
        buddyGreetCooldown = max(0, buddyGreetCooldown - clampedDt)
        if actors.count >= 2 && buddyGreetCooldown <= 0 {
            for i in 0..<actors.count {
                for j in (i + 1)..<actors.count {
                    let a = actors[i]
                    let b = actors[j]
                    if a.position.distance(to: b.position) < 95
                        && abs(a.position.y - b.position.y) < 28 {
                        if a.state == .discoDancing && b.state != .discoDancing {
                            b.triggerDiscoParty(emitSound: emitSound)
                            buddyGreetCooldown = 8.0
                            break
                        } else if b.state == .discoDancing && a.state != .discoDancing {
                            a.triggerDiscoParty(emitSound: emitSound)
                            buddyGreetCooldown = 8.0
                            break
                        } else if a.position.distance(to: b.position) < 62 && abs(a.position.y - b.position.y) < 16 {
                            a.triggerGreet(otherX: b.position.x, emitSound: emitSound)
                            b.triggerGreet(otherX: a.position.x, emitSound: emitSound)
                            buddyGreetCooldown = 14.0
                            break
                        }
                    }
                }
            }
        }

        // Advance and cull particles
        for idx in particles.indices {
            particles[idx].age += clampedDt
            switch particles[idx].kind {
            case .crumb, .popcorn, .bathroomMist, .fishSplash, .paintDot:
                particles[idx].velocity.y -= 300.0 * clampedDt
            case .heart, .zzz, .musicNote, .sparkle, .steam, .rainbowStar, .dizzyStar:
                particles[idx].velocity.x += sin(particles[idx].age * 6.0) * 14.0 * clampedDt
            case .dustPuff, .sweat:
                particles[idx].velocity.x *= pow(0.25, clampedDt)
            }
            particles[idx].position.x += particles[idx].velocity.x * clampedDt
            particles[idx].position.y += particles[idx].velocity.y * clampedDt
        }
        particles.removeAll { $0.isExpired }
    }

    /// Returns the topmost actor whose hitbox contains `point` (AppKit coordinates).
    public func actor(at point: Vec2) -> DesklingActor? {
        for actor in actors.reversed() {
            if actor.hitRect(characterSize: settings.characterSize).contains(point) {
                return actor
            }
        }
        return nil
    }

    /// Registers an element freshly probed at a drag-drop coordinate so the Deskling stays supported on it!
    public func registerDropSurface(_ surface: Surface) {
        if !surfaces.contains(where: { $0.id == surface.id }) {
            surfaces.append(surface)
        }
    }

    /// Finds the closest non-floor UI surface (icon, button, logo, bar, text, window) near a drag-drop point.
    public func bestDropSurface(near point: Vec2) -> Surface? {
        var best: Surface?
        var bestScore = Double.infinity

        for surf in surfaces {
            guard surf.kind != .screenFloor else { continue }
            // Expand hitbox slightly around top & body so dropping slightly above an icon snaps cleanly!
            let hitExpanded = Rect2D(
                x: surf.leftX - 18,
                y: surf.bottomY - 26,
                width: surf.width + 36,
                height: surf.height + 64
            )
            guard hitExpanded.contains(point) else { continue }

            // Strongly prefer compact UI elements (icons, buttons, bars, text) over giant background windows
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

    /// Spawns a visual particle into the shared particle pool.
    public func spawnParticle(_ particle: Particle) {
        if particles.count < 160 {
            particles.append(particle)
        }
    }

    /// Quick trigger helpers for menu bar & right-click actions.
    public func feedAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerEatNow(emitSound: emitSound) }
    }

    public func partyAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerDiscoParty(emitSound: emitSound) }
    }

    public func chaiAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerChaiBreak(emitSound: emitSound) }
    }

    public func fishAll() {
        for actor in actors { actor.triggerFishing(surfaces: surfaces) }
    }

    public func jumpAll() {
        let emitSound = makeSoundEmitter()
        for actor in actors { actor.triggerPlayfulJump(surfaces: surfaces, emitSound: emitSound) }
    }

    private func makeSoundEmitter() -> (SoundCue) -> Void {
        { [weak self] cue in
            guard let self, self.settings.soundEnabled else { return }
            self.onSoundCue?(cue)
        }
    }
}
