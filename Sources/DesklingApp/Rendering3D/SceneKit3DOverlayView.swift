import AppKit
import DesklingCore
import SceneKit

/// True hardware-accelerated SceneKit 3D figurine overlay view for macOS!
/// Uses a pixel-aligned orthographic camera so glossy 3D toy figurines stand with 100% precision
/// on every sensed macOS window, button, bar, icon, and line of text.
@MainActor
final class SceneKit3DOverlayView: SCNView, CharacterRendererProtocol {
    nonisolated let dimension: RenderDimension = .threeD

    private let cameraNode = SCNNode()
    private var actorNodes: [UUID: SCNNode] = [:]
    private var actorSpecies: [UUID: CharacterSpecies] = [:]

    override init(frame: NSRect, options: [String: Any]? = nil) {
        super.init(frame: frame, options: options)
        setupScene()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Let transparent 2D canvas layer above handle all drag/pet/right-click hit testing!
        return nil
    }

    private func setupScene() {
        let scn = SCNScene()
        scn.background.contents = NSColor.clear
        self.scene = scn
        self.backgroundColor = .clear
        self.wantsLayer = true
        self.layer?.isOpaque = false
        self.layer?.backgroundColor = NSColor.clear.cgColor
        self.antialiasingMode = .multisampling4X
        self.allowsCameraControl = false
        self.autoenablesDefaultLighting = false
        self.isPlaying = true

        // Pixel-aligned orthographic camera
        let cam = SCNCamera()
        cam.usesOrthographicProjection = true
        cam.zNear = 1
        cam.zFar = 1200
        cameraNode.camera = cam
        scn.rootNode.addChildNode(cameraNode)
        self.pointOfView = cameraNode

        // Three-point collectible-toy studio lighting!
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .directional
        keyLight.light?.intensity = 1050
        keyLight.light?.color = NSColor(calibratedRed: 1.0, green: 0.98, blue: 0.94, alpha: 1)
        keyLight.eulerAngles = SCNVector3(-0.45, 0.35, 0)
        scn.rootNode.addChildNode(keyLight)

        let rimLight = SCNNode()
        rimLight.light = SCNLight()
        rimLight.light?.type = .directional
        rimLight.light?.intensity = 520
        rimLight.light?.color = NSColor(calibratedRed: 0.65, green: 0.88, blue: 1.0, alpha: 1)
        rimLight.eulerAngles = SCNVector3(0.25, -2.5, 0)
        scn.rootNode.addChildNode(rimLight)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 420
        ambient.light?.color = NSColor(calibratedRed: 0.88, green: 0.92, blue: 1.0, alpha: 1)
        scn.rootNode.addChildNode(ambient)

        syncCameraToBounds()
    }

    func syncCameraToBounds() {
        let w = max(bounds.width, 100)
        let h = max(bounds.height, 100)
        cameraNode.position = SCNVector3(w * 0.5, h * 0.5, 500)
        cameraNode.camera?.orthographicScale = Double(h * 0.5)
    }

    /// Synchronizes all 3D SceneKit figurines cleanly to `world.actors` every frame.
    func sync(world: DesklingWorld) {
        let is3D = (world.settings.renderDimension == .threeD && !world.settings.isPaused)
        self.isHidden = !is3D
        guard is3D, let root = scene?.rootNode else { return }

        syncCameraToBounds()
        let activeIDs = Set(world.actors.map(\.id))

        // Remove stale nodes
        for (id, node) in actorNodes where !activeIDs.contains(id) {
            node.removeFromParentNode()
            actorNodes.removeValue(forKey: id)
            actorSpecies.removeValue(forKey: id)
        }

        let unitScale = CGFloat(world.settings.characterSize / 48.0)

        for actor in world.actors {
            let node: SCNNode
            if let existing = actorNodes[actor.id], actorSpecies[actor.id] == actor.species {
                node = existing
            } else {
                actorNodes[actor.id]?.removeFromParentNode()
                let fresh = build3DFigurine(for: actor.species)
                root.addChildNode(fresh)
                actorNodes[actor.id] = fresh
                actorSpecies[actor.id] = actor.species
                node = fresh
            }

            // Compute animation transforms in 3D space!
            let t = actor.animTime
            var bob: CGFloat = 0
            if actor.state == .walking || actor.state == .chasingCursor {
                bob = abs(CGFloat(sin(t * 11.5))) * 3.8 * unitScale
            } else if actor.state == .discoDancing {
                bob = abs(CGFloat(sin(t * 12.0))) * 7.0 * unitScale
            } else if actor.state == .buttonBouncing {
                bob = abs(CGFloat(sin(t * 8.5))) * 13.0 * unitScale
            } else if actor.state == .waving || actor.state == .happyPet {
                bob = abs(CGFloat(sin(t * 13.0))) * 4.5 * unitScale
            }

            var portalScale: CGFloat = 1.0
            if actor.state == .portalDive {
                portalScale = actor.stateTimer < 0.72
                    ? max(0.08, 1.0 - CGFloat(actor.stateTimer / 0.72))
                    : min(1.0, CGFloat((actor.stateTimer - 0.72) / 0.45))
            }

            let breath = 1.0 + CGFloat(sin(t * 3.2)) * 0.025
            node.position = SCNVector3(CGFloat(actor.position.x), CGFloat(actor.position.y) + bob, 0)
            node.scale = SCNVector3(
                CGFloat(actor.squashX) * unitScale * portalScale,
                CGFloat(actor.squashY) * breath * unitScale * portalScale,
                unitScale * portalScale
            )

            // Smooth 3D yaw & expressive roll/pitch!
            let baseYaw: CGFloat = actor.facingRight ? 0.34 : -0.34
            var yaw = baseYaw
            var pitch: CGFloat = 0.08
            var roll: CGFloat = 0

            switch actor.state {
            case .discoDancing:
                yaw = CGFloat(sin(t * 4.0)) * 1.15
                roll = CGFloat(sin(t * 12.0)) * 0.16
            case .plummeting, .bodySlammed:
                roll = CGFloat(t * 10.0)
                yaw = CGFloat(t * 6.0)
            case .wrestling:
                yaw = CGFloat(t * 12.0)
                roll = CGFloat(sin(t * 18.0)) * 0.25
            case .swimmingAcross:
                pitch = 0.35
                roll = (actor.facingRight ? -0.38 : 0.38) + CGFloat(sin(t * 4.2)) * 0.14
            case .hangingFromEdge:
                roll = CGFloat(sin(t * 4.2)) * 0.18
            case .bellySliding, .barSliding:
                roll = actor.facingRight ? -0.24 : 0.24
            case .pushups:
                pitch = 0.45 + CGFloat(sin(t * 9.5)) * 0.20
            case .tripped:
                roll = actor.facingRight ? -0.58 : 0.58
            case .dragged:
                roll = CGFloat(sin(t * 10.0)) * 0.18
            default:
                break
            }

            node.eulerAngles = SCNVector3(pitch, yaw, roll)

            // Toggle 3D parachute & 3D disco ball child props!
            node.childNode(withName: "chute3d", recursively: false)?.isHidden = !(actor.state == .parachuting && !actor.species.naturalGlider)
            node.childNode(withName: "disco3d", recursively: false)?.isHidden = (actor.state != .discoDancing)
            node.childNode(withName: "goggles3d", recursively: false)?.isHidden = (actor.state != .swimmingAcross)
            if let disco = node.childNode(withName: "disco3d", recursively: false), !disco.isHidden {
                disco.eulerAngles = SCNVector3(0, CGFloat(t * 3.5), 0)
            }
        }
    }

    // MARK: - Procedural Glossy 3D Collectible Toy Builder (All 9 Species!)

    private func glossyMaterial(_ color: NSColor, roughness: CGFloat = 0.26, emission: NSColor? = nil) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.roughness.contents = roughness
        m.metalness.contents = 0.08
        if let emission { m.emission.contents = emission }
        return m
    }

    private func build3DFigurine(for species: CharacterSpecies) -> SCNNode {
        let root = SCNNode()

        let palette: (body: NSColor, belly: NSColor, accent: NSColor, feet: NSColor)
        switch species {
        case .bloop:
            palette = (NSColor(calibratedRed: 0.80, green: 0.96, blue: 1.0, alpha: 1),
                       NSColor(calibratedRed: 0.94, green: 0.99, blue: 1.0, alpha: 1),
                       NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.30, alpha: 1),
                       NSColor(calibratedRed: 0.44, green: 0.80, blue: 0.96, alpha: 1))
        case .pebble:
            palette = (NSColor(calibratedRed: 0.20, green: 0.27, blue: 0.39, alpha: 1),
                       NSColor(calibratedRed: 0.98, green: 0.99, blue: 1.0, alpha: 1),
                       NSColor(calibratedRed: 0.94, green: 0.32, blue: 0.36, alpha: 1),
                       NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.16, alpha: 1))
        case .mochi:
            palette = (NSColor(calibratedRed: 0.99, green: 0.78, blue: 0.48, alpha: 1),
                       NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.88, alpha: 1),
                       NSColor(calibratedRed: 1.0, green: 0.66, blue: 0.72, alpha: 1),
                       NSColor.white)
        case .pip:
            palette = (NSColor(calibratedRed: 0.38, green: 0.80, blue: 1.0, alpha: 1),
                       NSColor(calibratedRed: 0.99, green: 0.98, blue: 0.88, alpha: 1),
                       NSColor(calibratedRed: 1.0, green: 0.70, blue: 0.16, alpha: 1),
                       NSColor(calibratedRed: 0.96, green: 0.58, blue: 0.16, alpha: 1))
        case .nibbles:
            palette = (NSColor(calibratedRed: 0.88, green: 0.89, blue: 0.94, alpha: 1),
                       NSColor.white,
                       NSColor(calibratedRed: 1.0, green: 0.70, blue: 0.78, alpha: 1),
                       NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.76, alpha: 1))
        case .koko:
            palette = (NSColor(calibratedRed: 0.86, green: 0.38, blue: 0.20, alpha: 1),
                       NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.88, alpha: 1),
                       NSColor(calibratedRed: 0.92, green: 0.18, blue: 0.28, alpha: 1),
                       NSColor(calibratedRed: 0.22, green: 0.14, blue: 0.12, alpha: 1))
        case .zuzu:
            palette = (NSColor(calibratedRed: 0.28, green: 0.82, blue: 0.62, alpha: 1),
                       NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.74, alpha: 1),
                       NSColor(calibratedRed: 1.0, green: 0.64, blue: 0.18, alpha: 1),
                       NSColor(calibratedRed: 0.18, green: 0.60, blue: 0.46, alpha: 1))
        case .boba:
            palette = (NSColor(calibratedRed: 0.50, green: 0.86, blue: 0.34, alpha: 1),
                       NSColor(calibratedRed: 0.92, green: 0.99, blue: 0.82, alpha: 1),
                       NSColor(calibratedRed: 0.24, green: 0.72, blue: 0.28, alpha: 1),
                       NSColor(calibratedRed: 0.44, green: 0.78, blue: 0.28, alpha: 1))
        case .tiko:
            palette = (NSColor(calibratedRed: 0.88, green: 0.91, blue: 0.99, alpha: 1),
                       NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.20, alpha: 1),
                       NSColor(calibratedRed: 0.24, green: 0.94, blue: 0.86, alpha: 1),
                       NSColor(calibratedRed: 0.36, green: 0.44, blue: 0.58, alpha: 1))
        }

        // Main plump 3D toy body (robot gets glossy rounded box; organic buddies get plump spheres)
        let bodyGeo: SCNGeometry
        if species == .tiko {
            let box = SCNBox(width: 30, height: 28, length: 26, chamferRadius: 8)
            box.materials = [glossyMaterial(palette.body, roughness: 0.22)]
            bodyGeo = box
        } else {
            let sphere = SCNSphere(radius: 16.5)
            sphere.segmentCount = 32
            sphere.materials = [glossyMaterial(palette.body, roughness: 0.24, emission: species == .bloop ? NSColor(calibratedRed: 0.08, green: 0.18, blue: 0.25, alpha: 1) : nil)]
            bodyGeo = sphere
        }
        let bodyNode = SCNNode(geometry: bodyGeo)
        bodyNode.position = SCNVector3(0, 19.5, 0)
        bodyNode.scale = (species == .pebble) ? SCNVector3(0.96, 1.12, 0.96) : SCNVector3(1.04, 0.95, 0.98)
        root.addChildNode(bodyNode)

        // Belly / Visor front patch
        if species == .tiko {
            let visor = SCNBox(width: 22, height: 13, length: 4, chamferRadius: 3)
            visor.materials = [glossyMaterial(palette.belly, roughness: 0.10)]
            let vNode = SCNNode(geometry: visor)
            vNode.position = SCNVector3(0, 21, 12)
            root.addChildNode(vNode)
        } else {
            let belly = SCNSphere(radius: 11.5)
            belly.materials = [glossyMaterial(palette.belly, roughness: 0.35)]
            let bNode = SCNNode(geometry: belly)
            bNode.position = SCNVector3(0, 15.5, 8.5)
            bNode.scale = SCNVector3(1.0, 0.92, 0.55)
            root.addChildNode(bNode)
        }

        // 3D Feet
        for fx: CGFloat in [-6.5, 6.5] {
            let foot = SCNSphere(radius: 4.2)
            foot.materials = [glossyMaterial(palette.feet, roughness: 0.35)]
            let fNode = SCNNode(geometry: foot)
            fNode.position = SCNVector3(fx, 3.2, 3)
            fNode.scale = SCNVector3(1.1, 0.65, 1.3)
            root.addChildNode(fNode)
        }

        // 3D Glossy Eyes & Rosy Cheeks
        let eyeY: CGFloat = (species == .pebble) ? 26 : (species == .boba ? 29 : 21.5)
        let eyeZ: CGFloat = (species == .tiko) ? 14.5 : 14.8
        let eyeColor = (species == .tiko) ? palette.accent : NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.16, alpha: 1)
        for ex: CGFloat in [-5.8, 5.8] {
            let eye = SCNSphere(radius: 2.5)
            eye.materials = [glossyMaterial(eyeColor, roughness: 0.08, emission: species == .tiko ? palette.accent : nil)]
            let eNode = SCNNode(geometry: eye)
            eNode.position = SCNVector3(ex, eyeY, eyeZ)
            root.addChildNode(eNode)

            if species != .tiko {
                let spec = SCNSphere(radius: 0.95)
                spec.materials = [glossyMaterial(.white, roughness: 0.05, emission: .white)]
                let sNode = SCNNode(geometry: spec)
                sNode.position = SCNVector3(ex - 0.8, eyeY + 0.9, eyeZ + 1.9)
                root.addChildNode(sNode)

                let cheek = SCNSphere(radius: 2.6)
                cheek.materials = [glossyMaterial(NSColor(calibratedRed: 1.0, green: 0.54, blue: 0.68, alpha: 0.85), roughness: 0.4)]
                let cNode = SCNNode(geometry: cheek)
                cNode.position = SCNVector3(ex * 1.75, eyeY - 4.0, eyeZ - 1.5)
                cNode.scale = SCNVector3(1.1, 0.65, 0.5)
                root.addChildNode(cNode)
            }
        }

        // Species-signature 3D silhouettes (sprout, ears, beak, horns, scarf, headband, leaf hat!)
        switch species {
        case .bloop, .tiko:
            let stem = SCNCylinder(radius: 1.2, height: 8)
            stem.materials = [glossyMaterial(palette.feet)]
            let sNode = SCNNode(geometry: stem); sNode.position = SCNVector3(0, 36, 0); root.addChildNode(sNode)
            let bulb = SCNSphere(radius: 4.0)
            bulb.materials = [glossyMaterial(palette.accent, roughness: 0.15, emission: palette.accent)]
            let bNode = SCNNode(geometry: bulb); bNode.position = SCNVector3(0, 41.5, 0); root.addChildNode(bNode)

        case .pebble:
            let scarf = SCNTorus(ringRadius: 13.5, pipeRadius: 2.6)
            scarf.materials = [glossyMaterial(palette.accent, roughness: 0.45)]
            let scNode = SCNNode(geometry: scarf); scNode.position = SCNVector3(0, 15, 0); root.addChildNode(scNode)
            let beak = SCNCone(topRadius: 0.2, bottomRadius: 3.2, height: 6.5)
            beak.materials = [glossyMaterial(palette.feet)]
            let bkNode = SCNNode(geometry: beak); bkNode.position = SCNVector3(0, 23, 17); bkNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0); root.addChildNode(bkNode)

        case .mochi, .zuzu:
            for ex: CGFloat in [-8.5, 8.5] {
                let ear = SCNCone(topRadius: 0.5, bottomRadius: 4.8, height: 10.5)
                ear.materials = [glossyMaterial(species == .zuzu ? palette.belly : palette.body)]
                let eNode = SCNNode(geometry: ear)
                eNode.position = SCNVector3(ex, 35, 0)
                eNode.eulerAngles = SCNVector3(0, 0, ex < 0 ? 0.25 : -0.25)
                root.addChildNode(eNode)
            }

        case .pip:
            let beak = SCNCone(topRadius: 0.2, bottomRadius: 3.4, height: 7.5)
            beak.materials = [glossyMaterial(palette.accent)]
            let bkNode = SCNNode(geometry: beak); bkNode.position = SCNVector3(0, 20, 17.5); bkNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0); root.addChildNode(bkNode)
            for wx: CGFloat in [-16, 16] {
                let wing = SCNSphere(radius: 5.5)
                wing.materials = [glossyMaterial(NSColor(calibratedRed: 0.22, green: 0.64, blue: 0.94, alpha: 1))]
                let wNode = SCNNode(geometry: wing); wNode.position = SCNVector3(wx, 18, 0); wNode.scale = SCNVector3(0.55, 1.0, 1.2); root.addChildNode(wNode)
            }

        case .nibbles, .koko:
            for ex: CGFloat in [-11.5, 11.5] {
                let ear = SCNSphere(radius: 6.5)
                ear.materials = [glossyMaterial(species == .koko ? .white : palette.body)]
                let eNode = SCNNode(geometry: ear); eNode.position = SCNVector3(ex, 33, -1); eNode.scale = SCNVector3(1, 1, 0.45); root.addChildNode(eNode)
            }
            if species == .koko {
                let band = SCNTorus(ringRadius: 14.5, pipeRadius: 2.2)
                band.materials = [glossyMaterial(palette.accent)]
                let bn = SCNNode(geometry: band); bn.position = SCNVector3(0, 28, 0); root.addChildNode(bn)
            }

        case .boba:
            for ex: CGFloat in [-7.5, 7.5] {
                let bump = SCNSphere(radius: 5.8)
                bump.materials = [glossyMaterial(palette.body)]
                let bn = SCNNode(geometry: bump); bn.position = SCNVector3(ex, 30, 3); root.addChildNode(bn)
            }
            let leaf = SCNCylinder(radius: 6.5, height: 1.8)
            leaf.materials = [glossyMaterial(palette.accent)]
            let ln = SCNNode(geometry: leaf); ln.position = SCNVector3(0, 34, 0); root.addChildNode(ln)
        }

        // Toggleable 3D Parachute Canopy
        let chute = SCNNode()
        chute.name = "chute3d"
        let dome = SCNSphere(radius: 17)
        dome.materials = [glossyMaterial(NSColor(calibratedRed: 1.0, green: 0.46, blue: 0.56, alpha: 1), roughness: 0.3)]
        let dNode = SCNNode(geometry: dome); dNode.position = SCNVector3(0, 56, 0); dNode.scale = SCNVector3(1.1, 0.55, 1.1)
        chute.addChildNode(dNode)
        chute.isHidden = true
        root.addChildNode(chute)

        // Toggleable 3D Shimmering Disco Ball
        let disco = SCNNode()
        disco.name = "disco3d"
        let dBall = SCNSphere(radius: 8.5)
        dBall.segmentCount = 14
        dBall.materials = [glossyMaterial(NSColor(calibratedRed: 0.85, green: 0.94, blue: 1.0, alpha: 1), roughness: 0.06, emission: NSColor(calibratedRed: 0.25, green: 0.35, blue: 0.55, alpha: 1))]
        let dbNode = SCNNode(geometry: dBall); dbNode.position = SCNVector3(0, 54, 0)
        disco.addChildNode(dbNode)
        disco.isHidden = true
        root.addChildNode(disco)

        // Toggleable 3D Swim Goggles
        let goggles = SCNNode()
        goggles.name = "goggles3d"
        for gx: CGFloat in [-5.8, 5.8] {
            let lens = SCNTorus(ringRadius: 3.6, pipeRadius: 0.9)
            lens.materials = [glossyMaterial(NSColor(calibratedRed: 0.20, green: 0.74, blue: 1.0, alpha: 1), roughness: 0.1)]
            let lNode = SCNNode(geometry: lens)
            lNode.position = SCNVector3(gx, eyeY, eyeZ + 1.5)
            lNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
            goggles.addChildNode(lNode)
        }
        goggles.isHidden = true
        root.addChildNode(goggles)

        return root
    }
}
