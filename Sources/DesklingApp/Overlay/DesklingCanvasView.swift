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

        // Render particles behind/around characters
        particleRenderer.draw(particles: world.particles, in: ctx)

        // Render each live Deskling actor
        let size = CGFloat(world.settings.characterSize)
        for actor in world.actors {
            characterRenderer.draw(
                actor: actor,
                size: size,
                context: world.context,
                showThoughtBubble: world.settings.showThoughtBubbles,
                in: ctx
            )
        }
    }

    // MARK: - Mouse Interaction (Pick up, Toss, Pet, Right-Click Menu)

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
        draggedActor?.endDrag()
        draggedActor = nil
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
        feedItem.target = self
        feedItem.representedObject = actor
        menu.addItem(feedItem)

        let jumpItem = NSMenuItem(title: "Hop to Another Window", action: #selector(handleJumpActor(_:)), keyEquivalent: "")
        jumpItem.target = self
        jumpItem.representedObject = actor
        menu.addItem(jumpItem)

        if world.settings.bathroomAnticsEnabled {
            let bathItem = NSMenuItem(title: "Sneaky Bathroom Break 🫣", action: #selector(handleBathroomActor(_:)), keyEquivalent: "")
            bathItem.target = self
            bathItem.representedObject = actor
            menu.addItem(bathItem)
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
