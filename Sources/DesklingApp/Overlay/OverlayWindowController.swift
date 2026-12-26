import AppKit
import DesklingCore

/// Full-screen transparent floating overlay panel stacking:
/// 1. `SceneKit3DOverlayView` (true hardware-accelerated 3D toy figurines when in 3D mode)
/// 2. `DesklingCanvasView` (2D characters in 2D mode, plus portals, particles, thought bubbles, debug boxes, and hit-testing!)
@MainActor
final class OverlayWindowController {
    let panel: NSPanel
    let containerView: NSView
    let scene3DView: SceneKit3DOverlayView
    let canvasView: DesklingCanvasView
    let world: DesklingWorld

    private let windowScanner = WindowScanner()
    private let axScanner = AccessibilityBoxScanner()
    private var renderTimer: Timer?
    private var scanTimer: Timer?
    private var lastFrameTime: TimeInterval = ProcessInfo.processInfo.systemUptime

    var onSensedCountUpdate: ((Int) -> Void)?

    init(world: DesklingWorld, onOpenStudio: @escaping () -> Void) {
        self.world = world

        let screenFrame = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        self.panel = NSPanel(
            contentRect: screenFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false

        let localBounds = NSRect(origin: .zero, size: screenFrame.size)
        self.containerView = NSView(frame: localBounds)
        self.containerView.wantsLayer = true
        self.containerView.layer?.backgroundColor = NSColor.clear.cgColor

        self.scene3DView = SceneKit3DOverlayView(frame: localBounds, options: nil)
        self.scene3DView.autoresizingMask = [.width, .height]
        self.scene3DView.isHidden = (world.settings.renderDimension != .threeD)

        self.canvasView = DesklingCanvasView(frame: localBounds, world: world)
        self.canvasView.autoresizingMask = [.width, .height]
        self.canvasView.onOpenStudio = onOpenStudio

        containerView.addSubview(scene3DView)
        containerView.addSubview(canvasView)
        panel.contentView = containerView

        self.canvasView.onDropProbe = { [weak self] localPoint in
            guard let self else { return nil }
            let frame = self.panel.frame
            let screenPt = Vec2(x: localPoint.x + Double(frame.minX), y: localPoint.y + Double(frame.minY))
            let wasIgnoring = self.panel.ignoresMouseEvents
            self.panel.ignoresMouseEvents = true
            let rawHit = self.axScanner.probeDropSurface(atAppKitPoint: screenPt, screenFrame: frame)
            self.panel.ignoresMouseEvents = wasIgnoring

            if let hit = rawHit {
                let localized = Surface(
                    id: hit.id,
                    kind: hit.kind,
                    frame: Rect2D(
                        x: hit.frame.x - Double(frame.minX),
                        y: hit.frame.y - Double(frame.minY),
                        width: hit.frame.width,
                        height: hit.frame.height
                    ),
                    label: hit.label,
                    windowID: hit.windowID,
                    isFrontmost: hit.isFrontmost
                )
                self.world.registerDropSurface(localized)
                return localized
            }
            return self.world.bestDropSurface(near: localPoint)
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.realignToMainScreen()
            }
        }
    }

    func start() {
        realignToMainScreen()
        refreshDesktopSurfaces()
        panel.orderFrontRegardless()

        lastFrameTime = ProcessInfo.processInfo.systemUptime
        renderTimer?.invalidate()
        renderTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickFrame()
            }
        }

        scanTimer?.invalidate()
        scanTimer = Timer.scheduledTimer(withTimeInterval: 0.50, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshDesktopSurfaces()
            }
        }
    }

    func stop() {
        renderTimer?.invalidate()
        scanTimer?.invalidate()
        panel.orderOut(nil)
    }

    func realignToMainScreen() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = screen.frame
        let localBounds = NSRect(origin: .zero, size: frame.size)
        panel.setFrame(frame, display: true)
        containerView.frame = localBounds
        scene3DView.frame = localBounds
        canvasView.frame = localBounds
        scene3DView.syncCameraToBounds()
        world.worldBounds = Rect2D(x: 0, y: 0, width: Double(frame.width), height: Double(frame.height))
    }

    private func refreshDesktopSurfaces() {
        guard !world.settings.isPaused else { return }
        let frame = panel.frame
        var detected = windowScanner.scanWindowSurfaces(screenFrame: frame)
        if world.settings.buttonSensingEnabled {
            detected.append(contentsOf: axScanner.scanInteractiveSurfaces(screenFrame: frame))
        }
        let originX = Double(frame.minX)
        let originY = Double(frame.minY)
        let localized = detected.map { surf in
            Surface(
                id: surf.id,
                kind: surf.kind,
                frame: Rect2D(
                    x: surf.frame.x - originX,
                    y: surf.frame.y - originY,
                    width: surf.frame.width,
                    height: surf.frame.height
                ),
                label: surf.label,
                windowID: surf.windowID,
                isFrontmost: surf.isFrontmost
            )
        }
        world.updateSurfaces(localized)
        world.context = windowScanner.scanDesktopContext()

        let interactiveCount = localized.filter { $0.kind != .screenFloor && $0.kind != .dock }.count
        onSensedCountUpdate?(interactiveCount)
    }

    private func tickFrame() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = now - lastFrameTime
        lastFrameTime = now

        updateDynamicHitTestingAndPetting()

        world.step(dt: dt)
        scene3DView.sync(world: world)
        canvasView.needsDisplay = true
    }

    private func updateDynamicHitTestingAndPetting() {
        guard !world.settings.isPaused else {
            panel.ignoresMouseEvents = true
            return
        }

        let mouseScreen = NSEvent.mouseLocation
        let localPoint = Vec2(
            x: Double(mouseScreen.x - panel.frame.minX),
            y: Double(mouseScreen.y - panel.frame.minY)
        )

        if world.actors.contains(where: \.isBeingDragged) {
            panel.ignoresMouseEvents = false
            return
        }

        if let hovered = world.actor(at: localPoint) {
            panel.ignoresMouseEvents = false
            hovered.registerHoverPet(
                cursor: localPoint,
                language: world.settings.language,
                emitParticle: { [weak self] particle in self?.world.spawnParticle(particle) },
                emitSound: { [weak self] cue in
                    guard let self, self.world.settings.soundEnabled else { return }
                    self.world.onSoundCue?(cue)
                }
            )
        } else {
            panel.ignoresMouseEvents = true
            for actor in world.actors { actor.clearHoverPet() }
        }
    }
}
