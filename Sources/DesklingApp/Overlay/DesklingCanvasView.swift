import AppKit
import DesklingCore

/// Transparent 60 FPS overlay canvas that draws Desklings & particles and handles drag, throw, pet, and right-click actions.
@MainActor
final class DesklingCanvasView: NSView {
    let world: DesklingWorld
    private let characterRenderer = Character2DRenderer()
    private let particleRenderer = Particle2DRenderer()

    private weak var draggedActor: DesklingActor?
    private var lastDragPoint: Vec2 = .zero
    private var lastDragTimestamp: TimeInterval = 0

    var onOpenSettings: (() -> Void)?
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

        // Optional visual debug overlay showing every sensed button, icon, logo, bar & letter!
        if world.settings.showSensedBoxesDebug {
            drawSensedBoxesDebug(in: ctx)
        }

        // Render particles behind/around characters
        particleRenderer.draw(particles: world.particles, in: ctx)

        // Render each live Deskling actor
        let size = CGFloat(world.settings.characterSize)
        let scale = size / 48.0
        for actor in world.actors {
            characterRenderer.draw(
                actor: actor,
                size: size,
                context: world.context,
                in: ctx
            )
        }

        // Render thought bubbles in a second pass with anti-overlap & screen clamping
        if world.settings.showThoughtBubbles {
            var placedBubbles: [CGRect] = []
            for actor in world.actors {
                guard let thought = actor.thoughtText, !thought.isEmpty else { continue }
                let extraHeight: CGFloat
                if (actor.state == .parachuting && !actor.species.naturalGlider) || actor.state == .discoDancing {
                    extraHeight = 76 * scale
                } else {
                    extraHeight = 54 * scale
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

    // MARK: - Mouse Interaction (Pick up, Toss, Drop-Snap, Pet, Right-Click Menu)

    override func mouseDown(with event: NSEvent) {
        let pt = convertToVec2(event)
        guard let actor = world.actor(at: pt) else { return }
        draggedActor = actor
        lastDragPoint = pt
        lastDragTimestamp = event.timestamp
        actor.beginDrag(at: pt) { [weak self] cue in
            guard let self, self.world.settings.soundEnabled else { return }
            self.world.onSoundCue?(cue)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let actor = draggedActor else { return }
        let pt = convertToVec2(event)
        let dt = max(0.008, event.timestamp - lastDragTimestamp)
        let vel = Vec2(
            x: (pt.x - lastDragPoint.x) / dt,
            y: (pt.y - lastDragPoint.y) / dt
        )
        actor.updateDrag(to: pt, velocity: vel)
        lastDragPoint = pt
        lastDragTimestamp = event.timestamp
    }

    override func mouseUp(with event: NSEvent) {
        guard let actor = draggedActor else { return }
        draggedActor = nil
        let dropPt = convertToVec2(event)

        // Probe the exact icon, logo, button, bar, or text underneath the drop point!
        let probed = onDropProbe?(dropPt) ?? world.bestDropSurface(near: dropPt)
        actor.endDrag(
            snappedSurface: probed,
            characterSize: world.settings.characterSize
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

        let feedItem = NSMenuItem(title: "Feed \(actor.species.favoriteSnackName)", action: #selector(handleFeedActor(_:)), keyEquivalent: "")
        feedItem.target = self; feedItem.representedObject = actor; menu.addItem(feedItem)

        let chaiItem = NSMenuItem(title: "Chai Break ☕", action: #selector(handleChaiActor(_:)), keyEquivalent: "")
        chaiItem.target = self; chaiItem.representedObject = actor; menu.addItem(chaiItem)

        let partyItem = NSMenuItem(title: "Disco Party 🪩", action: #selector(handlePartyActor(_:)), keyEquivalent: "")
        partyItem.target = self; partyItem.representedObject = actor; menu.addItem(partyItem)

        let fishItem = NSMenuItem(title: "Go Fishing 🎣", action: #selector(handleFishActor(_:)), keyEquivalent: "")
        fishItem.target = self; fishItem.representedObject = actor; menu.addItem(fishItem)

        let jumpItem = NSMenuItem(title: "Hop to Another Window", action: #selector(handleJumpActor(_:)), keyEquivalent: "")
        jumpItem.target = self; jumpItem.representedObject = actor; menu.addItem(jumpItem)

        if world.settings.bathroomAnticsEnabled {
            let bathItem = NSMenuItem(title: "Sneaky Bathroom Break 🫣", action: #selector(handleBathroomActor(_:)), keyEquivalent: "")
            bathItem.target = self; bathItem.representedObject = actor; menu.addItem(bathItem)
        }

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Deskling Preferences…", action: #selector(handleOpenSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc private func handleFeedActor(_ sender: NSMenuItem) {
        guard let actor = sender.representedObject as? DesklingActor else { return }
        actor.triggerEatNow { [weak self] cue in
            guard let self, self.world.settings.soundEnabled else { return }
            self.world.onSoundCue?(cue)
        }
    }

    @objc private func handleChaiActor(_ sender: NSMenuItem) {
        guard let actor = sender.representedObject as? DesklingActor else { return }
        actor.triggerChaiBreak { [weak self] cue in
            guard let self, self.world.settings.soundEnabled else { return }
            self.world.onSoundCue?(cue)
        }
    }

    @objc private func handlePartyActor(_ sender: NSMenuItem) {
        guard let actor = sender.representedObject as? DesklingActor else { return }
        actor.triggerDiscoParty { [weak self] cue in
            guard let self, self.world.settings.soundEnabled else { return }
            self.world.onSoundCue?(cue)
        }
    }

    @objc private func handleFishActor(_ sender: NSMenuItem) {
        guard let actor = sender.representedObject as? DesklingActor else { return }
        actor.triggerFishing(surfaces: world.surfaces)
    }

    @objc private func handleJumpActor(_ sender: NSMenuItem) {
        guard let actor = sender.representedObject as? DesklingActor else { return }
        actor.triggerPlayfulJump(surfaces: world.surfaces) { [weak self] cue in
            guard let self, self.world.settings.soundEnabled else { return }
            self.world.onSoundCue?(cue)
        }
    }

    @objc private func handleBathroomActor(_ sender: NSMenuItem) {
        guard let actor = sender.representedObject as? DesklingActor else { return }
        actor.triggerBathroomGag(surfaces: world.surfaces)
    }

    @objc private func handleOpenSettings() {
        onOpenSettings?()
    }

    private func convertToVec2(_ event: NSEvent) -> Vec2 {
        let local = convert(event.locationInWindow, from: nil)
        return Vec2(x: Double(local.x), y: Double(local.y))
    }
}
