import AppKit
import DesklingCore

/// Transparent 60 FPS overlay canvas that draws 2D Desklings (when in 2D mode), glowing portals,
/// particles, thought bubbles, debug boxes, and handles drag/drop-snap, petting, and right-click menus in BOTH 2D & 3D modes!
@MainActor
final class DesklingCanvasView: NSView {
    let world: DesklingWorld
    private let characterRenderer = Character2DRenderer()
    private let particleRenderer = Particle2DRenderer()

    private weak var draggedActor: DesklingActor?
    private var lastDragPoint: Vec2 = .zero
    private var lastDragTimestamp: TimeInterval = 0

    var onOpenStudio: (() -> Void)?
    var onDropProbe: ((Vec2) -> Surface?)?

    init(frame: NSRect, world: DesklingWorld) {
        self.world = world
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)

        guard !world.settings.isPaused else { return }

        if world.settings.showSensedBoxesDebug {
            drawSensedBoxesDebug(in: ctx)
        }

        // Draw active teleport portals & particles in both 2D and 3D modes
        particleRenderer.drawPortals(world.portals, in: ctx)
        particleRenderer.draw(particles: world.particles, in: ctx)

        let size = CGFloat(world.settings.characterSize)
        let scale = size / 48.0

        // Draw 2D vector characters only when in 2D mode (SceneKit3DOverlayView handles 3D figurines!)
        if world.settings.renderDimension == .twoD {
            for actor in world.actors {
                characterRenderer.draw(actor: actor, size: size, context: world.context, in: ctx)
            }
        }

        // Anti-overlap thought bubbles on top of both 2D and 3D characters
        if world.settings.showThoughtBubbles {
            var placedBubbles: [CGRect] = []
            for actor in world.actors {
                guard let thought = actor.thoughtText, !thought.isEmpty else { continue }
                let extraHeight: CGFloat
                if (actor.state == .parachuting && !actor.species.naturalGlider) || actor.state == .discoDancing {
                    extraHeight = 76 * scale
                } else {
                    extraHeight = 56 * scale
                }
                characterRenderer.drawThoughtBubble(
                    text: thought,
                    anchor: CGPoint(x: CGFloat(actor.position.x), y: CGFloat(actor.position.y) + extraHeight),
                    alpha: min(1.0, actor.thoughtTimer * 2.0),
                    boundsWidth: bounds.width,
                    placedRects: &placedBubbles,
                    in: ctx
                )
            }
        }
    }

    private func drawSensedBoxesDebug(in ctx: CGContext) {
        ctx.saveGState()
        ctx.setLineWidth(1.6)
        ctx.setLineDash(phase: 0, lengths: [4, 3])
        for surf in world.surfaces where surf.kind != .screenFloor {
            let color: NSColor
            switch surf.kind {
            case .iconOrLogo: color = NSColor.systemPink
            case .textLine:   color = NSColor.systemPurple
            case .bar:        color = NSColor.systemGreen
            case .uiBox:      color = NSColor.systemYellow
            case .dock:       color = NSColor.systemOrange
            default:          color = NSColor.systemTeal
            }
            let r = CGRect(x: surf.frame.x, y: surf.frame.y, width: surf.frame.width, height: surf.frame.height)
            ctx.setStrokeColor(color.withAlphaComponent(0.78).cgColor)
            ctx.stroke(r)
            ctx.setFillColor(color.withAlphaComponent(0.85).cgColor)
            ctx.fill(CGRect(x: r.minX, y: r.maxY - 2, width: r.width, height: 2.5))
        }
        ctx.restoreGState()
    }

    // MARK: - Mouse Interaction

    override func mouseDown(with event: NSEvent) {
        let pt = convertToVec2(event)
        guard let actor = world.actor(at: pt) else { return }
        draggedActor = actor
        lastDragPoint = pt
        lastDragTimestamp = event.timestamp
        actor.beginDrag(at: pt, language: world.settings.language) { [weak self] cue in
            guard let self, self.world.settings.soundEnabled else { return }
            self.world.onSoundCue?(cue)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let actor = draggedActor else { return }
        let pt = convertToVec2(event)
        let dt = max(0.008, event.timestamp - lastDragTimestamp)
        let vel = Vec2(x: (pt.x - lastDragPoint.x) / dt, y: (pt.y - lastDragPoint.y) / dt)
        actor.updateDrag(to: pt, velocity: vel)
        lastDragPoint = pt
        lastDragTimestamp = event.timestamp
    }

    override func mouseUp(with event: NSEvent) {
        guard let actor = draggedActor else { return }
        draggedActor = nil
        let dropPt = convertToVec2(event)
        let probed = onDropProbe?(dropPt) ?? world.bestDropSurface(near: dropPt)
        actor.endDrag(
            snappedSurface: probed,
            characterSize: world.settings.characterSize,
            language: world.settings.language
        ) { [weak self] cue in
            guard let self, self.world.settings.soundEnabled else { return }
            self.world.onSoundCue?(cue)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        let pt = convertToVec2(event)
        guard let actor = world.actor(at: pt) else { return }

        let menu = NSMenu(title: actor.species.displayName)
        let header = NSMenuItem(title: "\(actor.species.emoji) \(actor.species.displayName)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        addItem(to: menu, title: "🎯 Parachute Pop Revenge!", action: #selector(handleParachutePop), obj: actor)
        addItem(to: menu, title: "🤼 Cute Wrestling Match", action: #selector(handleWrestling), obj: actor)
        addItem(to: menu, title: "🏊 Swim Across Screen", action: #selector(handleSwim(_:)), obj: actor)
        addItem(to: menu, title: "🌀 Magic Portal Warp", action: #selector(handlePortal(_:)), obj: actor)
        menu.addItem(.separator())
        addItem(to: menu, title: "🎣 Deep Cliff Fishing", action: #selector(handleFishActor(_:)), obj: actor)
        addItem(to: menu, title: "🪩 Disco Party", action: #selector(handlePartyActor(_:)), obj: actor)
        addItem(to: menu, title: "☕ Hot Chai Break", action: #selector(handleChaiActor(_:)), obj: actor)
        addItem(to: menu, title: "🍽️ Feed \(actor.species.favoriteSnackName)", action: #selector(handleFeedActor(_:)), obj: actor)
        addItem(to: menu, title: "🦘 Hop to Another Box", action: #selector(handleJumpActor(_:)), obj: actor)

        if world.settings.bathroomAnticsEnabled {
            addItem(to: menu, title: "🫣 Sneaky Edge Break", action: #selector(handleBathroomActor(_:)), obj: actor)
        }

        menu.addItem(.separator())
        addItem(to: menu, title: "Open Deskling Studio…", action: #selector(handleOpenStudio), obj: nil)
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func addItem(to menu: NSMenu, title: String, action: Selector, obj: Any?) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = obj
        menu.addItem(item)
    }

    @objc private func handleParachutePop() { world.triggerStory(.parachutePopRevenge) }
    @objc private func handleWrestling()    { world.triggerStory(.cuteWrestling) }
    @objc private func handleSwim(_ s: NSMenuItem) {
        (s.representedObject as? DesklingActor)?.triggerSwimAcross(worldBounds: world.worldBounds, language: world.settings.language, emitSound: emitSound)
    }
    @objc private func handlePortal(_ s: NSMenuItem) {
        (s.representedObject as? DesklingActor)?.triggerPortalWarp(surfaces: world.surfaces, worldBounds: world.worldBounds, language: world.settings.language, emitPortal: { [weak self] p in self?.world.spawnPortal(p) }, emitSound: emitSound)
    }
    @objc private func handleFeedActor(_ s: NSMenuItem) { (s.representedObject as? DesklingActor)?.triggerEatNow(language: world.settings.language, emitSound: emitSound) }
    @objc private func handleChaiActor(_ s: NSMenuItem) { (s.representedObject as? DesklingActor)?.triggerChaiBreak(language: world.settings.language, emitSound: emitSound) }
    @objc private func handlePartyActor(_ s: NSMenuItem) { (s.representedObject as? DesklingActor)?.triggerDiscoParty(language: world.settings.language, emitSound: emitSound) }
    @objc private func handleFishActor(_ s: NSMenuItem) { (s.representedObject as? DesklingActor)?.triggerFishing(surfaces: world.surfaces, language: world.settings.language) }
    @objc private func handleJumpActor(_ s: NSMenuItem) { (s.representedObject as? DesklingActor)?.triggerPlayfulJump(surfaces: world.surfaces, language: world.settings.language, emitSound: emitSound) }
    @objc private func handleBathroomActor(_ s: NSMenuItem) { (s.representedObject as? DesklingActor)?.triggerBathroomGag(surfaces: world.surfaces, language: world.settings.language) }
    @objc private func handleOpenStudio() { onOpenStudio?() }

    private func emitSound(_ cue: SoundCue) {
        guard world.settings.soundEnabled else { return }
        world.onSoundCue?(cue)
    }

    private func convertToVec2(_ event: NSEvent) -> Vec2 {
        let local = convert(event.locationInWindow, from: nil)
        return Vec2(x: Double(local.x), y: Double(local.y))
    }
}
