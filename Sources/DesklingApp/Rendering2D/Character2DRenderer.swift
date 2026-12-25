import AppKit
import CoreGraphics
import DesklingCore

/// Studio-clean, high-DPI CoreGraphics 2D vector renderer for all 5 Deskling characters.
/// Every character shares cohesive outlines, soft shading, non-overlapping facial layouts,
/// and expressive props for all autonomous behaviors.
final class Character2DRenderer: CharacterRendererProtocol {
    let dimension: RenderDimension = .twoD

    /// Draws a single Deskling character (without thought bubble, which is drawn in a clean anti-overlap pass).
    func draw(
        actor: DesklingActor,
        size: CGFloat,
        context desktopContext: DesktopContext,
        in ctx: CGContext
    ) {
        let scale = size / 48.0
        let pos = CGPoint(x: actor.position.x, y: actor.position.y)

        ctx.saveGState()
        ctx.translateBy(x: pos.x, y: pos.y)

        // Soft contact shadow when grounded
        if actor.state != .jumping && actor.state != .falling && actor.state != .parachuting && actor.state != .dragged && actor.state != .hangingFromEdge {
            ctx.setFillColor(NSColor.black.withAlphaComponent(0.20).cgColor)
            ctx.fillEllipse(in: CGRect(x: -15 * scale, y: -3 * scale, width: 30 * scale, height: 6 * scale))
        }

        // Parachute canopy overhead
        if actor.state == .parachuting && !actor.species.naturalGlider {
            drawParachute(in: ctx, scale: scale, time: actor.animTime)
        }

        // Disco ball hanging overhead during party mode!
        if actor.state == .discoDancing {
            drawDiscoBall(in: ctx, scale: scale, time: actor.animTime)
        }

        // Character body transform
        ctx.saveGState()
        let walkBob: CGFloat
        switch actor.state {
        case .walking:
            walkBob = abs(CGFloat(sin(actor.animTime * 11.0))) * 3.2 * scale
        case .happyPet, .waving:
            walkBob = abs(CGFloat(sin(actor.animTime * 14.0))) * 4.5 * scale
        case .discoDancing:
            walkBob = abs(CGFloat(sin(actor.animTime * 12.0))) * 6.5 * scale
        case .buttonBouncing:
            walkBob = abs(CGFloat(sin(actor.animTime * 8.5))) * 12.5 * scale
        case .pushups:
            walkBob = (0.5 + 0.5 * CGFloat(sin(actor.animTime * 9.5))) * 5.0 * scale
        case .huggingLogo:
            walkBob = abs(CGFloat(sin(actor.animTime * 4.5))) * 2.0 * scale
        default:
            walkBob = 0
        }

        let breath = 1.0 + CGFloat(sin(actor.animTime * 3.2)) * 0.022
        let sx = CGFloat(actor.squashX) * (actor.facingRight ? 1.0 : -1.0)
        let sy = CGFloat(actor.squashY) * breath

        ctx.translateBy(x: 0, y: walkBob)
        if actor.state == .hangingFromEdge {
            // Pendulum swing underneath the letters/bar!
            let swing = CGFloat(sin(actor.animTime * 4.2)) * 0.18
            ctx.translateBy(x: 0, y: 34 * scale)
            ctx.rotate(by: swing)
            ctx.translateBy(x: 0, y: -34 * scale)
        } else if actor.state == .bellySliding {
            ctx.rotate(by: actor.facingRight ? -0.28 : 0.28)
        } else if actor.state == .barSliding {
            ctx.rotate(by: actor.facingRight ? -0.14 : 0.14)
        } else if actor.state == .pushups {
            ctx.translateBy(x: 0, y: 6 * scale)
            ctx.rotate(by: actor.facingRight ? -0.34 : 0.34)
        } else if actor.state == .tripped {
            ctx.translateBy(x: 0, y: 4 * scale)
            ctx.rotate(by: actor.facingRight ? -0.52 : 0.52)
        } else if actor.state == .discoDancing {
            let sway = CGFloat(sin(actor.animTime * 12.0)) * 0.14
            ctx.rotate(by: sway)
        } else if actor.state == .dragged {
            let swing = CGFloat(sin(actor.animTime * 10.0)) * 0.15
            ctx.rotate(by: swing)
        }
        ctx.scaleBy(x: sx * scale, y: sy * scale)

        // Tiny skateboard underneath when bar-surfing!
        if actor.state == .barSliding {
            drawMiniSkateboard(in: ctx)
            ctx.translateBy(x: 0, y: 4.5)
        }

        // Draw species body with clean outlines & balanced face geometry
        switch actor.species {
        case .bloop:   drawBloop(actor: actor, in: ctx)
        case .pebble:  drawPebblePenguin(actor: actor, in: ctx)
        case .mochi:   drawMochiCat(actor: actor, in: ctx)
        case .pip:     drawPipBird(actor: actor, in: ctx)
        case .nibbles: drawNibblesMouse(actor: actor, in: ctx)
        }

        // Little gripping paws reaching up onto the letters/bar when hanging!
        if actor.state == .hangingFromEdge {
            drawHangingPaws(in: ctx)
        }

        // State-specific creative props (drawn cleanly outside face region)
        switch actor.state {
        case .eating:
            drawEatingProp(species: actor.species, time: actor.animTime, in: ctx)
        case .sippingChai:
            drawChaiCupProp(time: actor.animTime, in: ctx)
        case .detectiveInspect:
            drawDetectiveProps(time: actor.animTime, in: ctx)
        case .paintingArt:
            drawPainterProps(time: actor.animTime, in: ctx)
        case .fishing:
            drawFishingRodProp(time: actor.animTime, caught: actor.hasCaughtFish, in: ctx)
        case .bathroom:
            drawBathroomPrivacyCloud(time: actor.animTime, in: ctx)
        case .appReacting:
            drawAppReactionProp(category: desktopContext.activeAppCategory, time: actor.animTime, in: ctx)
        default:
            break
        }

        ctx.restoreGState()
        ctx.restoreGState()
    }

    /// Computes desired thought-bubble rect and draws it cleanly with anti-overlap offset & screen clamping.
    func drawThoughtBubble(
        text: String,
        anchor: CGPoint,
        alpha: Double,
        boundsWidth: CGFloat,
        placedRects: inout [CGRect],
        in ctx: CGContext
    ) {
        let clampedAlpha = CGFloat(min(max(alpha, 0), 1))
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: NSColor(calibratedRed: 0.14, green: 0.16, blue: 0.22, alpha: clampedAlpha)
        ]
        let nsStr = text as NSString
        let textSize = nsStr.size(withAttributes: attrs)
        let padX: CGFloat = 9
        let padY: CGFloat = 4.5
        let bw = textSize.width + padX * 2
        let bh = textSize.height + padY * 2

        let bx = min(max(8, anchor.x - bw * 0.5), max(8, boundsWidth - bw - 8))
        var by = anchor.y

        // Anti-overlap bump against other characters' thought bubbles
        var bubbleRect = CGRect(x: bx, y: by, width: bw, height: bh)
        for _ in 0..<4 {
            if let collider = placedRects.first(where: { $0.insetBy(dx: -4, dy: -4).intersects(bubbleRect) }) {
                by = collider.maxY + 6
                bubbleRect = CGRect(x: bx, y: by, width: bw, height: bh)
            } else {
                break
            }
        }
        placedRects.append(bubbleRect)

        ctx.saveGState()
        let path = CGPath(roundedRect: bubbleRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.94 * clampedAlpha).cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.12 * clampedAlpha).cgColor)
        ctx.setLineWidth(1.0)
        ctx.addPath(path)
        ctx.strokePath()

        // Tiny thought dots pointing toward anchor
        let dotX = min(max(bubbleRect.minX + 10, anchor.x), bubbleRect.maxX - 10)
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.92 * clampedAlpha).cgColor)
        ctx.fillEllipse(in: CGRect(x: dotX - 2.5, y: bubbleRect.minY - 5, width: 5, height: 5))
        ctx.fillEllipse(in: CGRect(x: dotX - 1.5, y: bubbleRect.minY - 9.5, width: 3, height: 3))

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        nsStr.draw(at: CGPoint(x: bubbleRect.minX + padX, y: bubbleRect.minY + padY), withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()
    }

    // MARK: - 1. Bloop (Original Glowing Mochi-Sprite)

    private func drawBloop(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 11.0)) * 4.0 : 0

        // Tiny sky-blue feet
        ctx.setFillColor(NSColor(calibratedRed: 0.42, green: 0.78, blue: 0.96, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 7, height: 5))
        ctx.fillEllipse(in: CGRect(x: 3 - stride, y: 0, width: 7, height: 5))

        // Soft ambient aura
        ctx.setFillColor(NSColor(calibratedRed: 0.52, green: 0.88, blue: 1.0, alpha: 0.22).cgColor)
        ctx.fillEllipse(in: CGRect(x: -21, y: 1, width: 42, height: 37))

        // Squishy mochi body + cohesive outline
        let body = CGPath(roundedRect: CGRect(x: -17, y: 3, width: 34, height: 31), cornerWidth: 16, cornerHeight: 15, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.97, blue: 1.0, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.34, green: 0.70, blue: 0.90, alpha: 0.95).cgColor)
        ctx.setLineWidth(1.7)
        ctx.addPath(body); ctx.strokePath()

        // Glossy soft highlight
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.65).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10, y: 27, width: 10, height: 4.2))

        // Glowing golden sprout antenna
        let sway = CGFloat(sin(t * 5.0)) * 2.5
        ctx.setStrokeColor(NSColor(calibratedRed: 0.34, green: 0.72, blue: 0.92, alpha: 1).cgColor)
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: 0, y: 34))
        ctx.addQuadCurve(to: CGPoint(x: sway, y: 41.5), control: CGPoint(x: sway * 0.5, y: 38))
        ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.32, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: sway - 3.6, y: 39, width: 7.2, height: 7.2))

        // Expressive little dancing/waving arms
        let armUp: CGFloat = (actor.state == .waving || actor.state == .happyPet || actor.state == .discoDancing)
            ? (6 + CGFloat(sin(t * 16)) * 4.5) : 0
        ctx.setFillColor(NSColor(calibratedRed: 0.80, green: 0.95, blue: 1.0, alpha: 1).cgColor)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.34, green: 0.70, blue: 0.90, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.3)
        let rArm = CGRect(x: 13.5, y: 12 + armUp, width: 6.5, height: 5.5)
        ctx.fillEllipse(in: rArm); ctx.strokeEllipse(in: rArm)
        if actor.state == .discoDancing {
            let lArm = CGRect(x: -20, y: 12 + (6 - CGFloat(sin(t * 16)) * 4.5), width: 6.5, height: 5.5)
            ctx.fillEllipse(in: lArm); ctx.strokeEllipse(in: lArm)
        }

        drawCleanFace(actor: actor, eyeY: 20.5, cheekColor: NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.72, alpha: 0.65), mouthStyle: .smile, in: ctx)
    }

    // MARK: - 2. Pebble (Clean Studio Penguin — Zero Overlap!)

    private func drawPebblePenguin(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 11.0)) * 3.8 : 0

        // Cute orange feet
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.18, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 8.5, height: 4.8))
        ctx.fillEllipse(in: CGRect(x: 2.5 - stride, y: 0, width: 8.5, height: 4.8))

        // Flippers (behind body outline so they never clutter face)
        let flap = (actor.state == .waving || actor.state == .jumping || actor.state == .discoDancing)
            ? CGFloat(sin(t * 16)) * 5.0 : 0
        ctx.setFillColor(NSColor(calibratedRed: 0.21, green: 0.28, blue: 0.39, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -19.5, y: 11 + flap * 0.5, width: 7, height: 13))
        ctx.fillEllipse(in: CGRect(x: 12.5, y: 11 + flap, width: 7, height: 13))

        // Plump mochi-penguin body with crisp outline
        let body = CGPath(roundedRect: CGRect(x: -16.5, y: 3, width: 33, height: 35), cornerWidth: 16, cornerHeight: 16, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.22, green: 0.29, blue: 0.40, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.11, green: 0.16, blue: 0.24, alpha: 0.95).cgColor)
        ctx.setLineWidth(1.7)
        ctx.addPath(body); ctx.strokePath()

        // Clean snowy belly + face mask (gives crisp contrast for eyes & beak!)
        ctx.setFillColor(NSColor(calibratedRed: 0.97, green: 0.98, blue: 1.0, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -11.5, y: 4.5, width: 23, height: 22))
        ctx.fillEllipse(in: CGRect(x: -12, y: 20, width: 24, height: 14))

        // Cozy red scarf sits cleanly at waist (y=13..17.5), far below eyes & cheeks!
        let scarf = CGPath(roundedRect: CGRect(x: -13.5, y: 13, width: 27, height: 4.6), cornerWidth: 2.3, cornerHeight: 2.3, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.34, blue: 0.38, alpha: 1).cgColor)
        ctx.addPath(scarf); ctx.fillPath()
        // Cute scarf tail
        ctx.fill(CGRect(x: 6, y: 8.5, width: 4.2, height: 6.0))

        // Balanced face on snowy mask (eyeY=27.5, centered beak at x=1, y=24)
        drawCleanFace(actor: actor, eyeY: 27.5, cheekColor: NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.64, alpha: 0.6), mouthStyle: .beak, in: ctx)
    }

    // MARK: - 3. Mochi (Clean Studio Ginger Cat — Cohesive Silhouette!)

    private func drawMochiCat(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 12.0)) * 4.0 : 0
        let tailWag = CGFloat(sin(t * 5.0)) * 4.0

        // Swishing tail behind body
        ctx.setStrokeColor(NSColor(calibratedRed: 0.85, green: 0.56, blue: 0.28, alpha: 1).cgColor)
        ctx.setLineWidth(5.8)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -12, y: 11))
        ctx.addQuadCurve(to: CGPoint(x: -22, y: 23 + tailWag * 0.4), control: CGPoint(x: -23, y: 12))
        ctx.strokePath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.99, green: 0.78, blue: 0.48, alpha: 1).cgColor)
        ctx.setLineWidth(3.6)
        ctx.move(to: CGPoint(x: -12, y: 11))
        ctx.addQuadCurve(to: CGPoint(x: -22, y: 23 + tailWag * 0.4), control: CGPoint(x: -23, y: 12))
        ctx.strokePath()

        // Cute white paws
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.78, green: 0.50, blue: 0.24, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.2)
        for rx in [CGRect(x: -10 + stride, y: 0, width: 7, height: 4.8), CGRect(x: 3.5 - stride, y: 0, width: 7, height: 4.8)] {
            ctx.fillEllipse(in: rx); ctx.strokeEllipse(in: rx)
        }

        // Pointy cat ears BEHIND body outline for crisp clean junction
        let catFill = NSColor(calibratedRed: 0.99, green: 0.80, blue: 0.52, alpha: 1).cgColor
        let catStroke = NSColor(calibratedRed: 0.78, green: 0.49, blue: 0.22, alpha: 0.95).cgColor
        for sign: CGFloat in [-1, 1] {
            ctx.beginPath()
            ctx.move(to: CGPoint(x: sign * 13.5, y: 26))
            ctx.addLine(to: CGPoint(x: sign * 10.5, y: 39))
            ctx.addLine(to: CGPoint(x: sign * 3.0, y: 32))
            ctx.closePath()
            ctx.setFillColor(catFill); ctx.fillPath()
            ctx.setStrokeColor(catStroke); ctx.setLineWidth(1.6); ctx.strokePath()

            ctx.beginPath()
            ctx.move(to: CGPoint(x: sign * 11.4, y: 28.5))
            ctx.addLine(to: CGPoint(x: sign * 10.0, y: 35.5))
            ctx.addLine(to: CGPoint(x: sign * 5.2, y: 31.8))
            ctx.closePath()
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.74, alpha: 1).cgColor)
            ctx.fillPath()
        }

        // Plump mochi-cat body with cohesive outline
        let body = CGPath(roundedRect: CGRect(x: -16.5, y: 3, width: 33, height: 31), cornerWidth: 16, cornerHeight: 15, transform: nil)
        ctx.setFillColor(catFill); ctx.addPath(body); ctx.fillPath()
        ctx.setStrokeColor(catStroke); ctx.setLineWidth(1.7); ctx.addPath(body); ctx.strokePath()

        // Cream tummy patch (cleanly below face)
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.90, alpha: 0.96).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9, y: 4.5, width: 18, height: 11.5))

        // Tiny forehead tabby ticks (well above eyes at y=31..33.5)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.80, green: 0.50, blue: 0.22, alpha: 0.8).cgColor)
        ctx.setLineWidth(1.5)
        for dx: CGFloat in [-2.8, 0.2, 3.2] {
            ctx.move(to: CGPoint(x: dx, y: 33.5)); ctx.addLine(to: CGPoint(x: dx, y: 30.2))
        }
        ctx.strokePath()

        // Delicate whiskers cleanly outside cheeks
        ctx.setStrokeColor(NSColor(calibratedRed: 0.55, green: 0.36, blue: 0.18, alpha: 0.65).cgColor)
        ctx.setLineWidth(1.1)
        ctx.move(to: CGPoint(x: -14, y: 19)); ctx.addLine(to: CGPoint(x: -20, y: 20))
        ctx.move(to: CGPoint(x: -14, y: 16.5)); ctx.addLine(to: CGPoint(x: -20, y: 15.5))
        ctx.move(to: CGPoint(x: 15, y: 19)); ctx.addLine(to: CGPoint(x: 21, y: 20))
        ctx.move(to: CGPoint(x: 15, y: 16.5)); ctx.addLine(to: CGPoint(x: 21, y: 15.5))
        ctx.strokePath()

        drawCleanFace(actor: actor, eyeY: 22.0, cheekColor: NSColor(calibratedRed: 1.0, green: 0.54, blue: 0.62, alpha: 0.58), mouthStyle: .catNose, in: ctx)
    }

    // MARK: - 4. Pip (Clean Studio Songbird — Crisp Separated Beak & Wing!)

    private func drawPipBird(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 14.0)) * 3.2 : 0
        let airborne = actor.state == .jumping || actor.state == .falling || actor.state == .parachuting || actor.state == .discoDancing
        let wingAngle = airborne ? CGFloat(sin(t * 24.0)) * 0.55 : CGFloat(sin(t * 4.0)) * 0.08

        // Neat orange feet
        ctx.setStrokeColor(NSColor(calibratedRed: 0.94, green: 0.58, blue: 0.16, alpha: 1).cgColor)
        ctx.setLineWidth(2.2); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -4.5 + stride, y: 6)); ctx.addLine(to: CGPoint(x: -4.5 + stride, y: 1))
        ctx.move(to: CGPoint(x: 4.5 - stride, y: 6)); ctx.addLine(to: CGPoint(x: 4.5 - stride, y: 1))
        ctx.strokePath()

        // Tail feathers behind body
        let birdStroke = NSColor(calibratedRed: 0.16, green: 0.48, blue: 0.78, alpha: 0.95).cgColor
        ctx.setFillColor(NSColor(calibratedRed: 0.25, green: 0.68, blue: 0.96, alpha: 1).cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -13, y: 14))
        ctx.addLine(to: CGPoint(x: -22, y: 19))
        ctx.addLine(to: CGPoint(x: -19, y: 11))
        ctx.closePath()
        ctx.fillPath()

        // Plump mochi-bird body + cohesive outline
        let body = CGPath(roundedRect: CGRect(x: -15.5, y: 5, width: 31, height: 29), cornerWidth: 15, cornerHeight: 14, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.42, green: 0.82, blue: 1.0, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        ctx.setStrokeColor(birdStroke); ctx.setLineWidth(1.7)
        ctx.addPath(body); ctx.strokePath()

        // Soft cream belly patch
        ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.98, blue: 0.90, alpha: 0.96).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9, y: 6.5, width: 19, height: 13))

        // Cute head tuft
        ctx.setFillColor(NSColor(calibratedRed: 0.28, green: 0.72, blue: 0.97, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -3, y: 33, width: 5, height: 7))
        ctx.fillEllipse(in: CGRect(x: 1, y: 32, width: 4.5, height: 6))

        // Clean side wing (low on left flank, never touches face)
        ctx.saveGState()
        ctx.translateBy(x: -11, y: 17)
        ctx.rotate(by: wingAngle)
        ctx.setFillColor(NSColor(calibratedRed: 0.25, green: 0.66, blue: 0.94, alpha: 1).cgColor)
        ctx.setStrokeColor(birdStroke); ctx.setLineWidth(1.3)
        let wing = CGRect(x: -6, y: -4.5, width: 12, height: 8.5)
        ctx.fillEllipse(in: wing); ctx.strokeEllipse(in: wing)
        ctx.restoreGState()

        // Balanced face + centered golden beak between eyes!
        drawCleanFace(actor: actor, eyeY: 24.0, cheekColor: NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.66, alpha: 0.62), mouthStyle: .beak, in: ctx)
    }

    // MARK: - 5. Nibbles (Clean Studio Mouse — Crisp Round Ears & Nose!)

    private func drawNibblesMouse(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = actor.state == .walking ? CGFloat(sin(t * 14.0)) * 3.8 : 0

        // Cute pink curly tail behind body
        ctx.setStrokeColor(NSColor(calibratedRed: 0.96, green: 0.62, blue: 0.72, alpha: 1).cgColor)
        ctx.setLineWidth(2.6); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -13, y: 8))
        ctx.addQuadCurve(to: CGPoint(x: -24, y: 15 + CGFloat(sin(t * 7)) * 2.5), control: CGPoint(x: -22, y: 5))
        ctx.strokePath()

        // Big adorable circular mouse ears BEHIND head outline
        let mouseStroke = NSColor(calibratedRed: 0.48, green: 0.50, blue: 0.58, alpha: 0.95).cgColor
        for ex: CGFloat in [-10.5, 10.5] {
            let outer = CGRect(x: ex - 7.5, y: 25, width: 15, height: 15)
            ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.87, blue: 0.91, alpha: 1).cgColor)
            ctx.fillEllipse(in: outer)
            ctx.setStrokeColor(mouseStroke); ctx.setLineWidth(1.6); ctx.strokeEllipse(in: outer)
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.80, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 4.5, y: 28, width: 9, height: 9))
        }

        // Tiny pink feet
        ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.76, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9.5 + stride, y: 0, width: 7, height: 4.5))
        ctx.fillEllipse(in: CGRect(x: 2.5 - stride, y: 0, width: 7, height: 4.5))

        // Plump soft mochi-mouse body + cohesive outline
        let body = CGPath(roundedRect: CGRect(x: -16.5, y: 3, width: 33, height: 29), cornerWidth: 16, cornerHeight: 14, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.90, green: 0.91, blue: 0.94, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        ctx.setStrokeColor(mouseStroke); ctx.setLineWidth(1.7)
        ctx.addPath(body); ctx.strokePath()

        // Soft tummy patch
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.75).cgColor)
        ctx.fillEllipse(in: CGRect(x: -8.5, y: 4.5, width: 17, height: 10))

        // Clean centered nose & face (ZERO overlap!)
        drawCleanFace(actor: actor, eyeY: 21.0, cheekColor: NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.68, alpha: 0.58), mouthStyle: .mouseNose, in: ctx)
    }

    // MARK: - Unified Clean Non-Overlapping Face System

    private enum MouthStyle {
        case smile
        case beak
        case catNose
        case mouseNose
    }

    private func drawCleanFace(
        actor: DesklingActor,
        eyeY: CGFloat,
        cheekColor: NSColor,
        mouthStyle: MouthStyle,
        in ctx: CGContext
    ) {
        // Balanced symmetric-3/4 layout: left eye at -5.2, right eye at +7.2, center at +1.0
        let leftX: CGFloat = -5.2
        let rightX: CGFloat = 7.2
        let midX: CGFloat = 1.0

        // Soft rosy cheeks positioned cleanly OUTSIDE & BELOW eyes
        ctx.setFillColor(cheekColor.cgColor)
        ctx.fillEllipse(in: CGRect(x: leftX - 6.8, y: eyeY - 5.2, width: 5.4, height: 3.2))
        ctx.fillEllipse(in: CGRect(x: rightX + 1.4, y: eyeY - 5.2, width: 5.4, height: 3.2))

        let happyEyes = actor.state == .happyPet || actor.state == .bellySliding || actor.state == .barSliding || actor.state == .waving || actor.state == .discoDancing || actor.state == .sippingChai || actor.state == .buttonBouncing || actor.state == .huggingLogo
        let closedEyes = actor.isBlinking || actor.state == .sleeping
        let dizzyEyes = actor.state == .tripped

        ctx.setStrokeColor(NSColor(calibratedRed: 0.13, green: 0.14, blue: 0.20, alpha: 1).cgColor)
        ctx.setLineWidth(1.85)
        ctx.setLineCap(.round)

        if dizzyEyes {
            for ex in [leftX, rightX] {
                ctx.move(to: CGPoint(x: ex - 2.2, y: eyeY - 2.2)); ctx.addLine(to: CGPoint(x: ex + 2.2, y: eyeY + 2.2))
                ctx.move(to: CGPoint(x: ex + 2.2, y: eyeY - 2.2)); ctx.addLine(to: CGPoint(x: ex - 2.2, y: eyeY + 2.2))
            }
            ctx.strokePath()
        } else if happyEyes {
            for ex in [leftX, rightX] {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: ex - 2.5, y: eyeY - 0.5))
                ctx.addQuadCurve(to: CGPoint(x: ex + 2.5, y: eyeY - 0.5), control: CGPoint(x: ex, y: eyeY + 3.2))
                ctx.strokePath()
            }
        } else if closedEyes {
            for ex in [leftX, rightX] {
                ctx.move(to: CGPoint(x: ex - 2.4, y: eyeY)); ctx.addLine(to: CGPoint(x: ex + 2.4, y: eyeY))
            }
            ctx.strokePath()
        } else {
            for ex in [leftX, rightX] {
                ctx.setFillColor(NSColor(calibratedRed: 0.11, green: 0.13, blue: 0.19, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: ex - 2.4, y: eyeY - 2.6, width: 4.8, height: 5.2))
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fillEllipse(in: CGRect(x: ex - 1.1, y: eyeY + 0.2, width: 1.8, height: 1.8))
            }
        }

        // Centered mouth / beak / nose cleanly placed between & slightly below eyes
        switch mouthStyle {
        case .beak:
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.16, alpha: 1).cgColor)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: midX - 2.6, y: eyeY - 1.5))
            ctx.addLine(to: CGPoint(x: midX + 2.6, y: eyeY - 1.5))
            ctx.addLine(to: CGPoint(x: midX, y: eyeY - 5.4))
            ctx.closePath()
            ctx.fillPath()

        case .catNose:
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.52, blue: 0.64, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: midX - 1.7, y: eyeY - 3.6, width: 3.4, height: 2.4))
            ctx.setStrokeColor(NSColor(calibratedRed: 0.28, green: 0.20, blue: 0.18, alpha: 0.9).cgColor)
            ctx.setLineWidth(1.35)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: midX - 3.0, y: eyeY - 4.6))
            ctx.addQuadCurve(to: CGPoint(x: midX, y: eyeY - 4.4), control: CGPoint(x: midX - 1.5, y: eyeY - 6.6))
            ctx.addQuadCurve(to: CGPoint(x: midX + 3.0, y: eyeY - 4.6), control: CGPoint(x: midX + 1.5, y: eyeY - 6.6))
            ctx.strokePath()

        case .mouseNose:
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.48, blue: 0.62, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: midX - 2.1, y: eyeY - 4.2, width: 4.2, height: 3.0))
            ctx.setStrokeColor(NSColor(calibratedRed: 0.22, green: 0.22, blue: 0.28, alpha: 0.85).cgColor)
            ctx.setLineWidth(1.3)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: midX - 2.2, y: eyeY - 5.4))
            ctx.addQuadCurve(to: CGPoint(x: midX + 2.2, y: eyeY - 5.4), control: CGPoint(x: midX, y: eyeY - 7.2))
            ctx.strokePath()

        case .smile:
            ctx.setStrokeColor(NSColor(calibratedRed: 0.18, green: 0.19, blue: 0.24, alpha: 0.9).cgColor)
            ctx.setLineWidth(1.5)
            if actor.state == .eating {
                let chew = abs(CGFloat(sin(actor.animTime * 12.0))) * 2.2
                ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.42, blue: 0.48, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: midX - 2.1, y: eyeY - 6.0, width: 4.2, height: 2.0 + chew))
            } else if actor.state == .bathroom {
                ctx.strokeEllipse(in: CGRect(x: midX - 1.6, y: eyeY - 6.0, width: 3.2, height: 3.2))
            } else {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: midX - 2.3, y: eyeY - 3.8))
                ctx.addQuadCurve(to: CGPoint(x: midX + 2.3, y: eyeY - 3.8), control: CGPoint(x: midX, y: eyeY - 6.4))
                ctx.strokePath()
            }
        }
    }

    // MARK: - Creative Props & Animations

    private func drawParachute(in ctx: CGContext, scale: CGFloat, time: Double) {
        let sway = CGFloat(sin(time * 4.5)) * 3.0 * scale
        ctx.saveGState()
        ctx.translateBy(x: sway, y: 42 * scale)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.8).cgColor)
        ctx.setLineWidth(1.2 * scale)
        ctx.move(to: CGPoint(x: -14 * scale, y: 12 * scale)); ctx.addLine(to: CGPoint(x: -4 * scale, y: -6 * scale))
        ctx.move(to: CGPoint(x: 14 * scale, y: 12 * scale)); ctx.addLine(to: CGPoint(x: 4 * scale, y: -6 * scale))
        ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.48, blue: 0.56, alpha: 0.95).cgColor)
        ctx.beginPath(); ctx.addArc(center: CGPoint(x: 0, y: 12 * scale), radius: 17 * scale, startAngle: 0, endAngle: .pi, clockwise: false); ctx.closePath(); ctx.fillPath()
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.42, alpha: 0.95).cgColor)
        ctx.beginPath(); ctx.addArc(center: CGPoint(x: 0, y: 12 * scale), radius: 9 * scale, startAngle: 0, endAngle: .pi, clockwise: false); ctx.closePath(); ctx.fillPath()
        ctx.restoreGState()
    }

    private func drawDiscoBall(in ctx: CGContext, scale: CGFloat, time: Double) {
        ctx.saveGState()
        ctx.translateBy(x: 0, y: 52 * scale)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.7).cgColor)
        ctx.setLineWidth(1.2 * scale)
        ctx.move(to: CGPoint(x: 0, y: 9 * scale)); ctx.addLine(to: CGPoint(x: 0, y: 20 * scale)); ctx.strokePath()

        let r = 8.5 * scale
        ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.92, blue: 1.0, alpha: 0.96).cgColor)
        ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))

        // Shimmering pastel disco facets
        let colors: [NSColor] = [
            NSColor(calibratedRed: 1.0, green: 0.42, blue: 0.72, alpha: 0.9),
            NSColor(calibratedRed: 0.36, green: 0.86, blue: 1.0, alpha: 0.9),
            NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.32, alpha: 0.9)
        ]
        for i in 0..<3 {
            let phase = CGFloat(sin(time * 8.0 + Double(i) * 2.1))
            ctx.setFillColor(colors[i].cgColor)
            ctx.fill(CGRect(x: phase * 4.5 * scale - 2 * scale, y: CGFloat(i - 1) * 3.5 * scale - 1.5 * scale, width: 3.6 * scale, height: 3.0 * scale))
        }
        ctx.restoreGState()
    }

    private func drawChaiCupProp(time: Double, in ctx: CGContext) {
        let sip = CGFloat(sin(time * 5.0)) * 1.6
        ctx.saveGState()
        ctx.translateBy(x: 15, y: 9 + sip)
        // Ceramic mug
        let cup = CGPath(roundedRect: CGRect(x: -4.5, y: -4, width: 9, height: 9.5), cornerWidth: 2, cornerHeight: 2, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.90, alpha: 1).cgColor)
        ctx.addPath(cup); ctx.fillPath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.72, green: 0.45, blue: 0.24, alpha: 0.9).cgColor)
        ctx.setLineWidth(1.3); ctx.addPath(cup); ctx.strokePath()
        // Cup handle
        ctx.strokeEllipse(in: CGRect(x: 4, y: -1.5, width: 3.5, height: 5))
        // Warm masala chai top
        ctx.setFillColor(NSColor(calibratedRed: 0.78, green: 0.48, blue: 0.22, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -3.5, y: 3.8, width: 7, height: 2.4))
        ctx.restoreGState()
    }

    private func drawDetectiveProps(time: Double, in ctx: CGContext) {
        let scan = CGFloat(sin(time * 5.0)) * 3.0
        ctx.saveGState()
        ctx.translateBy(x: 17 + scan, y: 14)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.46, green: 0.30, blue: 0.16, alpha: 1).cgColor)
        ctx.setLineWidth(2.4); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -3, y: -3)); ctx.addLine(to: CGPoint(x: -8, y: -9)); ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 0.75, green: 0.93, blue: 1.0, alpha: 0.55).cgColor)
        ctx.fillEllipse(in: CGRect(x: -5.5, y: -5.5, width: 11, height: 11))
        ctx.setStrokeColor(NSColor(calibratedRed: 0.22, green: 0.26, blue: 0.34, alpha: 1).cgColor)
        ctx.setLineWidth(1.8); ctx.strokeEllipse(in: CGRect(x: -5.5, y: -5.5, width: 11, height: 11))
        ctx.restoreGState()
    }

    private func drawPainterProps(time: Double, in ctx: CGContext) {
        // Cute red artist beret sitting cleanly on top of head
        ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.28, blue: 0.38, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -11, y: 33, width: 20, height: 6.5))
        ctx.fill(CGRect(x: -2, y: 38.5, width: 2.4, height: 3.0))

        // Swishing paintbrush held cleanly to the side
        let swish = CGFloat(sin(time * 10.0)) * 0.35
        ctx.saveGState()
        ctx.translateBy(x: 16, y: 13)
        ctx.rotate(by: swish)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.74, green: 0.52, blue: 0.26, alpha: 1).cgColor)
        ctx.setLineWidth(2.2); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -4, y: -4)); ctx.addLine(to: CGPoint(x: 6, y: 6)); ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 0.34, green: 0.76, blue: 1.0, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 4.5, y: 4.5, width: 5, height: 5))
        ctx.restoreGState()
    }

    private func drawFishingRodProp(time: Double, caught: Bool, in ctx: CGContext) {
        let bob = CGFloat(sin(time * 4.0)) * 2.0
        ctx.saveGState()
        // Curved bamboo fishing rod extending past the ledge edge
        ctx.setStrokeColor(NSColor(calibratedRed: 0.72, green: 0.50, blue: 0.24, alpha: 1).cgColor)
        ctx.setLineWidth(2.0); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 10, y: 12))
        ctx.addQuadCurve(to: CGPoint(x: 34, y: 26 + bob * 0.4), control: CGPoint(x: 24, y: 26))
        ctx.strokePath()

        // Fishing line dropping below window edge
        let lineEndY: CGFloat = caught ? (2 + bob) : (-22 + bob)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.75).cgColor)
        ctx.setLineWidth(1.0)
        ctx.move(to: CGPoint(x: 34, y: 26 + bob * 0.4))
        ctx.addLine(to: CGPoint(x: 34, y: lineEndY))
        ctx.strokePath()

        if caught {
            // Shiny golden fish dangling happily on the hook!
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.22, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 29.5, y: lineEndY - 5, width: 9, height: 5.5))
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 38, y: lineEndY - 2.2))
            ctx.addLine(to: CGPoint(x: 42, y: lineEndY + 0.8))
            ctx.addLine(to: CGPoint(x: 42, y: lineEndY - 5.2))
            ctx.closePath(); ctx.fillPath()
        } else {
            // Cute red/white bobber
            ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.30, blue: 0.34, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 31.8, y: lineEndY - 2.2, width: 4.4, height: 4.4))
        }
        ctx.restoreGState()
    }

    private func drawEatingProp(species: CharacterSpecies, time: Double, in ctx: CGContext) {
        let lift = CGFloat(sin(time * 10.0)) * 1.8
        ctx.saveGState()
        ctx.translateBy(x: 15, y: 9 + lift)
        switch species {
        case .bloop:
            ctx.setFillColor(NSColor(calibratedRed: 0.93, green: 0.78, blue: 0.48, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -6, y: -3, width: 12, height: 8))
            ctx.setFillColor(NSColor(calibratedRed: 0.76, green: 0.52, blue: 0.24, alpha: 0.7).cgColor)
            ctx.fillEllipse(in: CGRect(x: -2, y: 0, width: 3, height: 2))
            ctx.fillEllipse(in: CGRect(x: 2, y: -1, width: 2.5, height: 2))
        case .pebble, .mochi:
            ctx.setFillColor(NSColor(calibratedRed: 0.55, green: 0.82, blue: 0.98, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -6, y: -2, width: 10, height: 6))
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -6, y: 1)); ctx.addLine(to: CGPoint(x: -10, y: 4)); ctx.addLine(to: CGPoint(x: -10, y: -2))
            ctx.closePath(); ctx.fillPath()
        case .pip:
            ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.28, blue: 0.45, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -3, y: -2, width: 6, height: 6))
        case .nibbles:
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.24, alpha: 1).cgColor)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -5, y: -3)); ctx.addLine(to: CGPoint(x: 7, y: -3)); ctx.addLine(to: CGPoint(x: 1, y: 6))
            ctx.closePath(); ctx.fillPath()
        }
        ctx.restoreGState()
    }

    private func drawBathroomPrivacyCloud(time: Double, in ctx: CGContext) {
        let pulse = CGFloat(sin(time * 8.0)) * 1.2
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.90).cgColor)
        ctx.fillEllipse(in: CGRect(x: 10, y: 1 + pulse * 0.4, width: 12, height: 9))
        ctx.fillEllipse(in: CGRect(x: 16, y: 3 - pulse * 0.4, width: 10, height: 8))
        ctx.setStrokeColor(NSColor(calibratedRed: 0.46, green: 0.80, blue: 0.98, alpha: 0.88).cgColor)
        ctx.setLineWidth(1.6)
        ctx.setLineDash(phase: CGFloat(time * 24), lengths: [3, 3])
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 18, y: 5))
        ctx.addQuadCurve(to: CGPoint(x: 28, y: -12), control: CGPoint(x: 27, y: 4))
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
    }

    private func drawAppReactionProp(category: ActiveAppCategory, time: Double, in ctx: CGContext) {
        switch category {
        case .coding, .writing:
            ctx.setStrokeColor(NSColor(calibratedRed: 0.16, green: 0.18, blue: 0.24, alpha: 1).cgColor)
            ctx.setLineWidth(1.3)
            ctx.stroke(CGRect(x: -8.5, y: 18, width: 7, height: 5))
            ctx.stroke(CGRect(x: 3.5, y: 18, width: 7, height: 5))
            ctx.move(to: CGPoint(x: -1.5, y: 20.5)); ctx.addLine(to: CGPoint(x: 3.5, y: 20.5)); ctx.strokePath()
            ctx.setFillColor(NSColor(calibratedRed: 0.78, green: 0.82, blue: 0.88, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 13, y: 2, width: 13, height: 2.5))
            ctx.setFillColor(NSColor(calibratedRed: 0.30, green: 0.36, blue: 0.46, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 20, y: 4.5, width: 6, height: 9))
        case .music:
            let beat = abs(CGFloat(sin(time * 9.0))) * 1.5
            ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.36, blue: 0.48, alpha: 1).cgColor)
            ctx.setLineWidth(2.6)
            ctx.beginPath()
            ctx.addArc(center: CGPoint(x: 0, y: 24 + beat), radius: 17, startAngle: 0.15, endAngle: .pi - 0.15, clockwise: false)
            ctx.strokePath()
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.36, blue: 0.48, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -20, y: 18 + beat, width: 6, height: 9))
            ctx.fillEllipse(in: CGRect(x: 14, y: 18 + beat, width: 6, height: 9))
        case .video:
            ctx.setFillColor(NSColor(calibratedRed: 0.95, green: 0.30, blue: 0.32, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 13, y: 2, width: 10, height: 11))
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(CGRect(x: 16, y: 2, width: 2.5, height: 11))
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.68, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 13, y: 11, width: 5, height: 5))
            ctx.fillEllipse(in: CGRect(x: 17, y: 12, width: 5, height: 5))
        default:
            break
        }
    }

    private func drawMiniSkateboard(in ctx: CGContext) {
        // Tiny teal-coral skateboard deck with 2 rolling wheels
        let deck = CGPath(roundedRect: CGRect(x: -16, y: 2.0, width: 32, height: 3.4), cornerWidth: 1.7, cornerHeight: 1.7, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.44, blue: 0.36, alpha: 1).cgColor)
        ctx.addPath(deck); ctx.fillPath()
        ctx.setFillColor(NSColor(calibratedRed: 0.20, green: 0.24, blue: 0.32, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -11, y: 0, width: 4.0, height: 3.5))
        ctx.fillEllipse(in: CGRect(x: 7, y: 0, width: 4.0, height: 3.5))
    }

    private func drawHangingPaws(in ctx: CGContext) {
        // Two adorable gripping paws clamped right onto the letters/bar overhead!
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.95).cgColor)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.22, green: 0.28, blue: 0.38, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.4)
        for px: CGFloat in [-10, 4] {
            let paw = CGRect(x: px, y: 31.5, width: 6.5, height: 6.5)
            ctx.fillEllipse(in: paw)
            ctx.strokeEllipse(in: paw)
        }
    }
}
