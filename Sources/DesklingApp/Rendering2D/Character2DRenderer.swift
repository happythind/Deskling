import AppKit
import CoreGraphics
import DesklingCore

/// Hand-crafted, high-DPI CoreGraphics 2D vector renderer for all 5 Deskling characters.
/// Conforms to `CharacterRendererProtocol` so v2.0 3D SceneKit rendering can plug in cleanly.
final class Character2DRenderer: CharacterRendererProtocol {
    let dimension: RenderDimension = .twoD

    /// Draws a single Deskling actor in AppKit view coordinates (+Y pointing UP).
    func draw(
        actor: DesklingActor,
        size: CGFloat,
        context desktopContext: DesktopContext,
        showThoughtBubble: Bool,
        in ctx: CGContext
    ) {
        let scale = size / 48.0
        let pos = CGPoint(x: actor.position.x, y: actor.position.y)

        ctx.saveGState()
        ctx.translateBy(x: pos.x, y: pos.y)

        // Soft contact shadow when grounded
        if actor.state != .jumping && actor.state != .falling && actor.state != .parachuting && actor.state != .dragged {
            ctx.setFillColor(NSColor.black.withAlphaComponent(0.20).cgColor)
            ctx.fillEllipse(in: CGRect(x: -16 * scale, y: -3 * scale, width: 32 * scale, height: 6 * scale))
        }

        // Draw parachute above character when gliding down from high boxes
        if actor.state == .parachuting && !actor.species.naturalGlider {
            drawParachute(in: ctx, scale: scale, time: actor.animTime)
        }

        // Character transform (squash/stretch, breathing, walking bob, flip direction)
        ctx.saveGState()
        let walkBob: CGFloat
        if actor.state == .walking {
            walkBob = abs(CGFloat(sin(actor.animTime * 11.0))) * 3.5 * scale
        } else if actor.state == .happyPet || actor.state == .waving {
            walkBob = abs(CGFloat(sin(actor.animTime * 14.0))) * 4.5 * scale
        } else {
            walkBob = 0
        }

        let breath = 1.0 + CGFloat(sin(actor.animTime * 3.2)) * 0.025
        let sx = CGFloat(actor.squashX) * (actor.facingRight ? 1.0 : -1.0)
        let sy = CGFloat(actor.squashY) * breath

        ctx.translateBy(x: 0, y: walkBob)
        if actor.state == .bellySliding {
            ctx.rotate(by: actor.facingRight ? -0.32 : 0.32)
        } else if actor.state == .dragged {
            let swing = CGFloat(sin(actor.animTime * 10.0)) * 0.16
            ctx.rotate(by: swing)
        }
        ctx.scaleBy(x: sx * scale, y: sy * scale)

        // Draw the species body
        switch actor.species {
        case .bloop:
            drawBloop(actor: actor, in: ctx)
        case .pebble:
            drawPebblePenguin(actor: actor, in: ctx)
        case .mochi:
            drawMochiCat(actor: actor, in: ctx)
        case .pip:
            drawPipBird(actor: actor, in: ctx)
        case .nibbles:
            drawNibblesMouse(actor: actor, in: ctx)
        }

        // Draw eating snack / roti prop
        if actor.state == .eating {
            drawEatingProp(species: actor.species, time: actor.animTime, in: ctx)
        }

        // Draw cheeky pixel-cloud privacy screen during bathroom gag
        if actor.state == .bathroom {
            drawBathroomPrivacyCloud(time: actor.animTime, in: ctx)
        }

        // Draw app-aware accessories (glasses/laptop for coding, headphones for music, popcorn for video)
        if actor.state == .appReacting {
            drawAppReactionProp(category: desktopContext.activeAppCategory, time: actor.animTime, in: ctx)
        }

        ctx.restoreGState()

        // Draw rounded thought bubble above head
        if showThoughtBubble, let thought = actor.thoughtText, !thought.isEmpty {
            let bubbleY = (actor.state == .parachuting && !actor.species.naturalGlider) ? (76 * scale) : (54 * scale)
            drawThoughtBubble(text: thought, at: CGPoint(x: 0, y: bubbleY), alpha: min(1.0, actor.thoughtTimer * 2.0), in: ctx)
        }

        ctx.restoreGState()
    }

    // MARK: - 1. Bloop (Original Glowing Mochi-Sprite)

    private func drawBloop(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 11.0)) * 4.5 : 0

        // Tiny glowing feet
        ctx.setFillColor(NSColor(calibratedRed: 0.45, green: 0.80, blue: 0.96, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 7, height: 5))
        ctx.fillEllipse(in: CGRect(x: 3 - stride, y: 0, width: 7, height: 5))

        // Soft outer glow halo
        ctx.setFillColor(NSColor(calibratedRed: 0.52, green: 0.88, blue: 1.0, alpha: 0.22).cgColor)
        ctx.fillEllipse(in: CGRect(x: -21, y: 1, width: 42, height: 38))

        // Squishy mochi body
        let bodyPath = CGPath(roundedRect: CGRect(x: -17, y: 3, width: 34, height: 31), cornerWidth: 16, cornerHeight: 15, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.97, blue: 1.0, alpha: 1).cgColor)
        ctx.addPath(bodyPath)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.36, green: 0.72, blue: 0.92, alpha: 0.9).cgColor)
        ctx.setLineWidth(1.8)
        ctx.addPath(bodyPath)
        ctx.strokePath()

        // Cute glowing sprout antenna bobbing on top!
        let sway = CGFloat(sin(t * 5.0)) * 2.8
        ctx.setStrokeColor(NSColor(calibratedRed: 0.36, green: 0.74, blue: 0.92, alpha: 1).cgColor)
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: 0, y: 34))
        ctx.addQuadCurve(to: CGPoint(x: sway, y: 42), control: CGPoint(x: sway * 0.5, y: 38))
        ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.34, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: sway - 3.6, y: 39.5, width: 7.2, height: 7.2))

        // Cute tiny side arms (wave when greeting!)
        let waveOffset: CGFloat = (actor.state == .waving || actor.state == .happyPet) ? CGFloat(sin(t * 16)) * 5 + 6 : 0
        ctx.setFillColor(NSColor(calibratedRed: 0.80, green: 0.94, blue: 1.0, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 13, y: 12 + waveOffset, width: 7, height: 6))

        drawCuteFace(actor: actor, eyeY: 20, cheekColor: NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.72, alpha: 0.65), in: ctx)
    }

    // MARK: - 2. Pebble (Belly-Sliding Penguin)

    private func drawPebblePenguin(actor: DesklingActor, in ctx: CGContext) {
        let stride = actor.state == .walking ? CGFloat(sin(actor.animTime * 11.0)) * 4.0 : 0

        // Orange webbed feet
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.16, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 9, height: 5))
        ctx.fillEllipse(in: CGRect(x: 2 - stride, y: 0, width: 9, height: 5))

        // Plump dark navy body
        ctx.setFillColor(NSColor(calibratedRed: 0.17, green: 0.22, blue: 0.31, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -16, y: 3, width: 32, height: 36))

        // Snowy white tummy
        ctx.setFillColor(NSColor(calibratedRed: 0.97, green: 0.98, blue: 1.0, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10, y: 5, width: 22, height: 26))

        // Cute cozy red scarf
        ctx.setFillColor(NSColor(calibratedRed: 0.93, green: 0.32, blue: 0.35, alpha: 1).cgColor)
        let scarf = CGPath(roundedRect: CGRect(x: -13, y: 20, width: 26, height: 5.5), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil)
        ctx.addPath(scarf)
        ctx.fillPath()

        // Flipper wing
        let flap = (actor.state == .waving || actor.state == .jumping || actor.state == .falling) ? CGFloat(sin(actor.animTime * 18)) * 6 : 0
        ctx.setFillColor(NSColor(calibratedRed: 0.15, green: 0.20, blue: 0.28, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -18, y: 11 + flap * 0.4, width: 7, height: 14))
        ctx.fillEllipse(in: CGRect(x: 11, y: 11 + flap, width: 7, height: 14))

        // Face + orange beak
        drawCuteFace(actor: actor, eyeY: 28, cheekColor: NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.65, alpha: 0.55), drawMouth: false, in: ctx)

        // Beak
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.18, alpha: 1).cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 1, y: 26))
        ctx.addLine(to: CGPoint(x: 8, y: 24))
        ctx.addLine(to: CGPoint(x: 1, y: 22))
        ctx.closePath()
        ctx.fillPath()
    }

    // MARK: - 3. Mochi (Playful Ledge-Climbing Cat)

    private func drawMochiCat(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 12.0)) * 4.5 : 0
        let tailWag = CGFloat(sin(t * 5.0)) * 5.0

        // Swishing tail behind body
        ctx.setStrokeColor(NSColor(calibratedRed: 0.96, green: 0.72, blue: 0.42, alpha: 1).cgColor)
        ctx.setLineWidth(4.5)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -12, y: 11))
        ctx.addQuadCurve(to: CGPoint(x: -22, y: 24 + tailWag * 0.4), control: CGPoint(x: -23, y: 12))
        ctx.strokePath()

        // Paws
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 7, height: 5))
        ctx.fillEllipse(in: CGRect(x: 4 - stride, y: 0, width: 7, height: 5))

        // Ginger-cream plump cat body
        let catColor = NSColor(calibratedRed: 0.99, green: 0.79, blue: 0.50, alpha: 1)
        ctx.setFillColor(catColor.cgColor)
        ctx.fillEllipse(in: CGRect(x: -16, y: 3, width: 32, height: 32))

        // Pointy cat ears
        for sign: CGFloat in [-1, 1] {
            ctx.setFillColor(catColor.cgColor)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: sign * 12, y: 28))
            ctx.addLine(to: CGPoint(x: sign * 9, y: 40))
            ctx.addLine(to: CGPoint(x: sign * 2, y: 32))
            ctx.closePath()
            ctx.fillPath()

            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.72, alpha: 1).cgColor)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: sign * 10.5, y: 29.5))
            ctx.addLine(to: CGPoint(x: sign * 8.8, y: 36.5))
            ctx.addLine(to: CGPoint(x: sign * 4.5, y: 32))
            ctx.closePath()
            ctx.fillPath()
        }

        // Cream belly patch & cute forehead stripes
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.90, alpha: 0.95).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9, y: 5, width: 18, height: 14))

        ctx.setStrokeColor(NSColor(calibratedRed: 0.85, green: 0.56, blue: 0.25, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.6)
        for dx: CGFloat in [-3, 0, 3] {
            ctx.move(to: CGPoint(x: dx, y: 34))
            ctx.addLine(to: CGPoint(x: dx, y: 30))
        }
        ctx.strokePath()

        drawCuteFace(actor: actor, eyeY: 22, cheekColor: NSColor(calibratedRed: 1.0, green: 0.55, blue: 0.62, alpha: 0.55), in: ctx)
    }

    // MARK: - 4. Pip (Fluttering Little Bird)

    private func drawPipBird(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 14.0)) * 3.5 : 0
        let airborne = actor.state == .jumping || actor.state == .falling || actor.state == .parachuting
        let wingAngle = airborne ? CGFloat(sin(t * 28.0)) * 0.65 : CGFloat(sin(t * 4.0)) * 0.08

        // Tiny stick feet
        ctx.setStrokeColor(NSColor(calibratedRed: 0.95, green: 0.58, blue: 0.16, alpha: 1).cgColor)
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: -4 + stride, y: 6))
        ctx.addLine(to: CGPoint(x: -4 + stride, y: 1))
        ctx.move(to: CGPoint(x: 5 - stride, y: 6))
        ctx.addLine(to: CGPoint(x: 5 - stride, y: 1))
        ctx.strokePath()

        // Cute tail feathers
        ctx.setFillColor(NSColor(calibratedRed: 0.22, green: 0.66, blue: 0.95, alpha: 1).cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -12, y: 14))
        ctx.addLine(to: CGPoint(x: -22, y: 20))
        ctx.addLine(to: CGPoint(x: -19, y: 11))
        ctx.closePath()
        ctx.fillPath()

        // Round sky-blue bird body
        ctx.setFillColor(NSColor(calibratedRed: 0.34, green: 0.77, blue: 0.99, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -15, y: 5, width: 30, height: 29))

        // Cream chest
        ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.97, blue: 0.88, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -6, y: 7, width: 19, height: 18))

        // Little head tuft
        ctx.setFillColor(NSColor(calibratedRed: 0.24, green: 0.68, blue: 0.95, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -3, y: 32, width: 5, height: 8))
        ctx.fillEllipse(in: CGRect(x: 1, y: 31, width: 5, height: 7))

        // Flapping wing
        ctx.saveGState()
        ctx.translateBy(x: -3, y: 18)
        ctx.rotate(by: wingAngle)
        ctx.setFillColor(NSColor(calibratedRed: 0.20, green: 0.60, blue: 0.90, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10, y: -5, width: 15, height: 10))
        ctx.restoreGState()

        drawCuteFace(actor: actor, eyeY: 23, cheekColor: NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.64, alpha: 0.6), drawMouth: false, in: ctx)

        // Beak
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.72, blue: 0.16, alpha: 1).cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 12, y: 22))
        ctx.addLine(to: CGPoint(x: 20, y: 20))
        ctx.addLine(to: CGPoint(x: 12, y: 17))
        ctx.closePath()
        ctx.fillPath()
    }

    // MARK: - 5. Nibbles (Speedy Cheese Mouse)

    private func drawNibblesMouse(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 15.0)) * 4.0 : 0

        // Pink curly tail
        ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.74, alpha: 1).cgColor)
        ctx.setLineWidth(2.4)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -13, y: 8))
        ctx.addQuadCurve(to: CGPoint(x: -25, y: 14 + CGFloat(sin(t * 7)) * 3), control: CGPoint(x: -22, y: 4))
        ctx.strokePath()

        // Big round mouse ears
        for ex: CGFloat in [-9, 7] {
            ctx.setFillColor(NSColor(calibratedRed: 0.76, green: 0.77, blue: 0.81, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 7, y: 26, width: 14, height: 14))
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.75, blue: 0.80, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 4.5, y: 28.5, width: 9, height: 9))
        }

        // Tiny pink feet
        ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.72, blue: 0.77, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9 + stride, y: 0, width: 7, height: 4.5))
        ctx.fillEllipse(in: CGRect(x: 3 - stride, y: 0, width: 7, height: 4.5))

        // Plump soft-gray mouse body
        ctx.setFillColor(NSColor(calibratedRed: 0.83, green: 0.84, blue: 0.88, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -16, y: 3, width: 32, height: 28))

        // Pink nose
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.50, blue: 0.62, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 11, y: 15, width: 5.5, height: 4.5))

        drawCuteFace(actor: actor, eyeY: 20, cheekColor: NSColor(calibratedRed: 1.0, green: 0.60, blue: 0.68, alpha: 0.5), in: ctx)
    }

    // MARK: - Shared Expressive Face & Props

    private func drawCuteFace(
        actor: DesklingActor,
        eyeY: CGFloat,
        cheekColor: NSColor,
        drawMouth: Bool = true,
        in ctx: CGContext
    ) {
        // Rosy cheeks
        ctx.setFillColor(cheekColor.cgColor)
        ctx.fillEllipse(in: CGRect(x: -10, y: eyeY - 5, width: 6, height: 3.6))
        ctx.fillEllipse(in: CGRect(x: 7, y: eyeY - 5, width: 6, height: 3.6))

        let happyEyes = actor.state == .happyPet || actor.state == .bellySliding || actor.state == .waving
        let closedEyes = actor.isBlinking || actor.state == .sleeping

        ctx.setStrokeColor(NSColor(calibratedRed: 0.14, green: 0.15, blue: 0.20, alpha: 1).cgColor)
        ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.15, blue: 0.20, alpha: 1).cgColor)
        ctx.setLineWidth(1.9)
        ctx.setLineCap(.round)

        let leftX: CGFloat = -3.5
        let rightX: CGFloat = 7.5

        if happyEyes {
            // ^ ^ happy arcs
            for ex in [leftX, rightX] {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: ex - 2.6, y: eyeY - 0.5))
                ctx.addQuadCurve(to: CGPoint(x: ex + 2.6, y: eyeY - 0.5), control: CGPoint(x: ex, y: eyeY + 3.5))
                ctx.strokePath()
            }
        } else if closedEyes {
            // Peaceful sleeping/blinking lines
            for ex in [leftX, rightX] {
                ctx.move(to: CGPoint(x: ex - 2.5, y: eyeY))
                ctx.addLine(to: CGPoint(x: ex + 2.5, y: eyeY))
            }
            ctx.strokePath()
        } else {
            // Glossy cute kawaii eyes with specular sparkle
            for ex in [leftX, rightX] {
                ctx.setFillColor(NSColor(calibratedRed: 0.12, green: 0.13, blue: 0.18, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: ex - 2.5, y: eyeY - 2.6, width: 5.0, height: 5.4))
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fillEllipse(in: CGRect(x: ex - 1.2, y: eyeY + 0.2, width: 1.9, height: 1.9))
            }
        }

        if drawMouth {
            ctx.setStrokeColor(NSColor(calibratedRed: 0.20, green: 0.18, blue: 0.22, alpha: 0.9).cgColor)
            ctx.setLineWidth(1.5)
            if actor.state == .eating {
                let chew = abs(CGFloat(sin(actor.animTime * 12.0))) * 2.4
                ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.42, blue: 0.48, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: 0.2, y: eyeY - 6.0, width: 4.2, height: 2.2 + chew))
            } else if actor.state == .bathroom {
                // Shy "o" mouth
                ctx.strokeEllipse(in: CGRect(x: 0.8, y: eyeY - 6.0, width: 3.2, height: 3.2))
            } else {
                // Cute tiny smile
                ctx.beginPath()
                ctx.move(to: CGPoint(x: 0.0, y: eyeY - 4.0))
                ctx.addQuadCurve(to: CGPoint(x: 4.4, y: eyeY - 4.0), control: CGPoint(x: 2.2, y: eyeY - 6.5))
                ctx.strokePath()
            }
        }
    }

    private func drawParachute(in ctx: CGContext, scale: CGFloat, time: Double) {
        let sway = CGFloat(sin(time * 4.5)) * 3.0 * scale
        ctx.saveGState()
        ctx.translateBy(x: sway, y: 42 * scale)

        // Strings
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.75).cgColor)
        ctx.setLineWidth(1.2 * scale)
        ctx.move(to: CGPoint(x: -14 * scale, y: 12 * scale))
        ctx.addLine(to: CGPoint(x: -4 * scale, y: -6 * scale))
        ctx.move(to: CGPoint(x: 14 * scale, y: 12 * scale))
        ctx.addLine(to: CGPoint(x: 4 * scale, y: -6 * scale))
        ctx.strokePath()

        // Cute coral-pastel umbrella canopy
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.48, blue: 0.56, alpha: 0.95).cgColor)
        ctx.beginPath()
        ctx.addArc(center: CGPoint(x: 0, y: 12 * scale), radius: 17 * scale, startAngle: 0, endAngle: .pi, clockwise: false)
        ctx.closePath()
        ctx.fillPath()

        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.42, alpha: 0.95).cgColor)
        ctx.beginPath()
        ctx.addArc(center: CGPoint(x: 0, y: 12 * scale), radius: 9 * scale, startAngle: 0, endAngle: .pi, clockwise: false)
        ctx.closePath()
        ctx.fillPath()

        ctx.restoreGState()
    }

    private func drawEatingProp(species: CharacterSpecies, time: Double, in ctx: CGContext) {
        let lift = CGFloat(sin(time * 10.0)) * 1.8
        ctx.saveGState()
        ctx.translateBy(x: 12, y: 9 + lift)

        switch species {
        case .bloop:
            // Tiny golden roti / flatbread + warm bowl!
            ctx.setFillColor(NSColor(calibratedRed: 0.93, green: 0.78, blue: 0.48, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -6, y: -3, width: 12, height: 8))
            ctx.setFillColor(NSColor(calibratedRed: 0.76, green: 0.52, blue: 0.24, alpha: 0.7).cgColor)
            ctx.fillEllipse(in: CGRect(x: -2, y: 0, width: 3, height: 2))
            ctx.fillEllipse(in: CGRect(x: 2, y: -1, width: 2.5, height: 2))
        case .pebble, .mochi:
            // Tiny silver-blue fish snack
            ctx.setFillColor(NSColor(calibratedRed: 0.55, green: 0.82, blue: 0.98, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -6, y: -2, width: 10, height: 6))
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -6, y: 1))
            ctx.addLine(to: CGPoint(x: -10, y: 4))
            ctx.addLine(to: CGPoint(x: -10, y: -2))
            ctx.closePath()
            ctx.fillPath()
        case .pip:
            // Berry snack
            ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.28, blue: 0.45, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -3, y: -2, width: 6, height: 6))
        case .nibbles:
            // Classic yellow cheese wedge
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.24, alpha: 1).cgColor)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -5, y: -3))
            ctx.addLine(to: CGPoint(x: 7, y: -3))
            ctx.addLine(to: CGPoint(x: 1, y: 6))
            ctx.closePath()
            ctx.fillPath()
        }
        ctx.restoreGState()
    }

    private func drawBathroomPrivacyCloud(time: Double, in ctx: CGContext) {
        let pulse = CGFloat(sin(time * 8.0)) * 1.2
        // Cute cartoon pixel-blur cloud + tiny cheeky arc off the box ledge
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.88).cgColor)
        ctx.fillEllipse(in: CGRect(x: 8, y: 1 + pulse * 0.4, width: 12, height: 9))
        ctx.fillEllipse(in: CGRect(x: 14, y: 3 - pulse * 0.4, width: 10, height: 8))
        ctx.setStrokeColor(NSColor(calibratedRed: 0.46, green: 0.80, blue: 0.98, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.6)
        ctx.setLineDash(phase: CGFloat(time * 24), lengths: [3, 3])
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 16, y: 5))
        ctx.addQuadCurve(to: CGPoint(x: 26, y: -12), control: CGPoint(x: 25, y: 4))
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
    }

    private func drawAppReactionProp(category: ActiveAppCategory, time: Double, in ctx: CGContext) {
        switch category {
        case .coding, .writing:
            // Tiny adorable glasses + mini laptop!
            ctx.setStrokeColor(NSColor(calibratedRed: 0.16, green: 0.18, blue: 0.24, alpha: 1).cgColor)
            ctx.setLineWidth(1.4)
            ctx.stroke(CGRect(x: -7, y: 18, width: 7, height: 5))
            ctx.stroke(CGRect(x: 4, y: 18, width: 7, height: 5))
            ctx.move(to: CGPoint(x: 0, y: 20.5))
            ctx.addLine(to: CGPoint(x: 4, y: 20.5))
            ctx.strokePath()

            // Mini silver laptop in front
            ctx.setFillColor(NSColor(calibratedRed: 0.78, green: 0.82, blue: 0.88, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 10, y: 2, width: 13, height: 2.5))
            ctx.setFillColor(NSColor(calibratedRed: 0.30, green: 0.36, blue: 0.46, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 17, y: 4.5, width: 6, height: 9))

        case .music:
            // Cute coral headphones bobbing to the beat
            let beat = abs(CGFloat(sin(time * 9.0))) * 1.5
            ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.36, blue: 0.48, alpha: 1).cgColor)
            ctx.setLineWidth(2.6)
            ctx.beginPath()
            ctx.addArc(center: CGPoint(x: 0, y: 24 + beat), radius: 16, startAngle: 0.15, endAngle: .pi - 0.15, clockwise: false)
            ctx.strokePath()
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.36, blue: 0.48, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -19, y: 18 + beat, width: 6, height: 9))
            ctx.fillEllipse(in: CGRect(x: 13, y: 18 + beat, width: 6, height: 9))

        case .video:
            // Mini striped popcorn bucket!
            ctx.setFillColor(NSColor(calibratedRed: 0.95, green: 0.30, blue: 0.32, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 11, y: 2, width: 10, height: 11))
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(CGRect(x: 14, y: 2, width: 2.5, height: 11))
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.68, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 11, y: 11, width: 5, height: 5))
            ctx.fillEllipse(in: CGRect(x: 15, y: 12, width: 5, height: 5))

        default:
            break
        }
    }

    private func drawThoughtBubble(text: String, at origin: CGPoint, alpha: Double, in ctx: CGContext) {
        let clampedAlpha = CGFloat(min(max(alpha, 0), 1))
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: NSColor(calibratedRed: 0.14, green: 0.16, blue: 0.22, alpha: clampedAlpha)
        ]
        let nsStr = text as NSString
        let textSize = nsStr.size(withAttributes: attrs)
        let padX: CGFloat = 8
        let padY: CGFloat = 4
        let bubbleRect = CGRect(
            x: origin.x - (textSize.width + padX * 2) * 0.5,
            y: origin.y,
            width: textSize.width + padX * 2,
            height: textSize.height + padY * 2
        )

        ctx.saveGState()
        let path = CGPath(roundedRect: bubbleRect, cornerWidth: 9, cornerHeight: 9, transform: nil)
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.92 * clampedAlpha).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.12 * clampedAlpha).cgColor)
        ctx.setLineWidth(1.0)
        ctx.addPath(path)
        ctx.strokePath()

        // Tiny thought dots underneath
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.9 * clampedAlpha).cgColor)
        ctx.fillEllipse(in: CGRect(x: origin.x - 2.5, y: origin.y - 5, width: 5, height: 5))
        ctx.fillEllipse(in: CGRect(x: origin.x - 1.5, y: origin.y - 9.5, width: 3, height: 3))

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        nsStr.draw(
            at: CGPoint(x: bubbleRect.minX + padX, y: bubbleRect.minY + padY),
            withAttributes: attrs
        )
        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()
    }
}
