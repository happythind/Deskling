import AppKit
import CoreGraphics
import DesklingCore

/// Enhanced high-depth CoreGraphics 2D vector renderer for all 9 Deskling characters,
/// deep cliff-edge fishing lines, swimming goggles, cartoon peashooter, wrestling clouds, and props.
final class Character2DRenderer: CharacterRendererProtocol {
    let dimension: RenderDimension = .twoD

    /// Draws a single Deskling character in AppKit coordinates (+Y points UP).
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

        // Portal dive shrink/grow animation
        var portalScale: CGFloat = 1.0
        if actor.state == .portalDive {
            let phase = actor.stateTimer
            if phase < 0.72 {
                portalScale = max(0.08, 1.0 - CGFloat(phase / 0.72))
            } else {
                portalScale = min(1.0, CGFloat((phase - 0.72) / 0.45))
            }
        }

        // Soft contact shadow when grounded
        let airborneStates: Set<BehaviorState> = [.jumping, .falling, .parachuting, .plummeting, .bodySlammed, .dragged, .hangingFromEdge, .swimmingAcross, .portalDive]
        if !airborneStates.contains(actor.state) {
            ctx.setFillColor(NSColor.black.withAlphaComponent(0.22).cgColor)
            ctx.fillEllipse(in: CGRect(x: -16 * scale, y: -3.2 * scale, width: 32 * scale, height: 6.4 * scale))
        }

        // Parachute canopy overhead
        if actor.state == .parachuting && !actor.species.naturalGlider {
            drawParachute(in: ctx, scale: scale, time: actor.animTime)
        }

        // Disco ball hanging overhead
        if actor.state == .discoDancing {
            drawDiscoBall(in: ctx, scale: scale, time: actor.animTime)
        }

        // Cartoon wrestling dust cloud around fighters
        if actor.state == .wrestling {
            drawWrestlingCloud(in: ctx, scale: scale, time: actor.animTime)
        }

        // Character body transform
        ctx.saveGState()
        let walkBob: CGFloat
        switch actor.state {
        case .walking, .chasingCursor:
            walkBob = abs(CGFloat(sin(actor.animTime * 11.5))) * 3.4 * scale
        case .happyPet, .waving, .conversing:
            walkBob = abs(CGFloat(sin(actor.animTime * 13.0))) * 4.2 * scale
        case .discoDancing:
            walkBob = abs(CGFloat(sin(actor.animTime * 12.0))) * 6.8 * scale
        case .buttonBouncing:
            walkBob = abs(CGFloat(sin(actor.animTime * 8.5))) * 13.0 * scale
        case .pushups:
            walkBob = (0.5 + 0.5 * CGFloat(sin(actor.animTime * 9.5))) * 5.0 * scale
        case .huggingLogo:
            walkBob = abs(CGFloat(sin(actor.animTime * 4.5))) * 2.2 * scale
        case .wrestling:
            walkBob = abs(CGFloat(sin(actor.animTime * 18.0))) * 5.0 * scale
        default:
            walkBob = 0
        }

        let breath = 1.0 + CGFloat(sin(actor.animTime * 3.2)) * 0.022
        let sx = CGFloat(actor.squashX) * (actor.facingRight ? 1.0 : -1.0) * portalScale
        let sy = CGFloat(actor.squashY) * breath * portalScale

        ctx.translateBy(x: 0, y: walkBob)
        if actor.state == .hangingFromEdge {
            let swing = CGFloat(sin(actor.animTime * 4.2)) * 0.18
            ctx.translateBy(x: 0, y: 34 * scale)
            ctx.rotate(by: swing)
            ctx.translateBy(x: 0, y: -34 * scale)
        } else if actor.state == .plummeting || actor.state == .bodySlammed {
            ctx.translateBy(x: 0, y: 18 * scale)
            ctx.rotate(by: CGFloat(actor.animTime * 11.0))
            ctx.translateBy(x: 0, y: -18 * scale)
        } else if actor.state == .swimmingAcross {
            let tilt = CGFloat(sin(actor.animTime * 4.2)) * 0.16 + (actor.facingRight ? -0.35 : 0.35)
            ctx.translateBy(x: 0, y: 16 * scale)
            ctx.rotate(by: tilt)
            ctx.translateBy(x: 0, y: -16 * scale)
        } else if actor.state == .cliffPeeking {
            ctx.rotate(by: actor.facingRight ? -0.24 : 0.24)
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
            ctx.rotate(by: CGFloat(sin(actor.animTime * 12.0)) * 0.14)
        } else if actor.state == .dragged {
            ctx.rotate(by: CGFloat(sin(actor.animTime * 10.0)) * 0.15)
        }

        ctx.scaleBy(x: sx * scale, y: sy * scale)

        // Tiny skateboard underneath when bar-surfing!
        if actor.state == .barSliding {
            drawMiniSkateboard(in: ctx)
            ctx.translateBy(x: 0, y: 4.5)
        }

        // Draw species body (all 9 studio-clean characters with depth shading!)
        switch actor.species {
        case .bloop:   drawBloop(actor: actor, in: ctx)
        case .pebble:  drawPebblePenguin(actor: actor, in: ctx)
        case .mochi:   drawMochiCat(actor: actor, in: ctx)
        case .pip:     drawPipBird(actor: actor, in: ctx)
        case .nibbles: drawNibblesMouse(actor: actor, in: ctx)
        case .koko:    drawKokoRedPanda(actor: actor, in: ctx)
        case .zuzu:    drawZuzuDragon(actor: actor, in: ctx)
        case .boba:    drawBobaFrog(actor: actor, in: ctx)
        case .tiko:    drawTikoRobot(actor: actor, in: ctx)
        }

        // Gripping paws when hanging from letters/bars
        if actor.state == .hangingFromEdge {
            drawHangingPaws(in: ctx)
        }

        // Raised lifting arms when hoisting a wrestling buddy overhead!
        if actor.state == .liftingBuddy {
            drawLiftingArms(in: ctx)
        }

        // State-specific creative props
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
            drawDeepFishingRodProp(time: actor.animTime, caught: actor.hasCaughtFish, depthPt: CGFloat(actor.fishingLineDepth) / max(scale, 0.5), in: ctx)
        case .swimmingAcross:
            drawSwimGogglesProp(in: ctx)
        case .shootingParachute:
            drawPopBlasterProp(time: actor.animTime, in: ctx)
        case .sleeping:
            drawSleepCapProp(in: ctx)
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

    /// Draws thought bubbles cleanly in a dedicated anti-overlap pass (supports English & Gurmukhi Punjabi!).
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
            .font: NSFont.systemFont(ofSize: 11.0, weight: .semibold),
            .foregroundColor: NSColor(calibratedRed: 0.12, green: 0.15, blue: 0.22, alpha: clampedAlpha)
        ]
        let nsStr = text as NSString
        let textSize = nsStr.size(withAttributes: attrs)
        let padX: CGFloat = 10
        let padY: CGFloat = 5
        let bw = textSize.width + padX * 2
        let bh = textSize.height + padY * 2

        let bx = min(max(8, anchor.x - bw * 0.5), max(8, boundsWidth - bw - 8))
        var by = anchor.y

        var bubbleRect = CGRect(x: bx, y: by, width: bw, height: bh)
        for _ in 0..<5 {
            if let collider = placedRects.first(where: { $0.insetBy(dx: -4, dy: -4).intersects(bubbleRect) }) {
                by = collider.maxY + 6
                bubbleRect = CGRect(x: bx, y: by, width: bw, height: bh)
            } else {
                break
            }
        }
        placedRects.append(bubbleRect)

        ctx.saveGState()
        let path = CGPath(roundedRect: bubbleRect, cornerWidth: 11, cornerHeight: 11, transform: nil)
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.95 * clampedAlpha).cgColor)
        ctx.addPath(path); ctx.fillPath()
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.14 * clampedAlpha).cgColor)
        ctx.setLineWidth(1.0)
        ctx.addPath(path); ctx.strokePath()

        let dotX = min(max(bubbleRect.minX + 10, anchor.x), bubbleRect.maxX - 10)
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.94 * clampedAlpha).cgColor)
        ctx.fillEllipse(in: CGRect(x: dotX - 2.5, y: bubbleRect.minY - 5, width: 5, height: 5))
        ctx.fillEllipse(in: CGRect(x: dotX - 1.5, y: bubbleRect.minY - 9.5, width: 3, height: 3))

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        nsStr.draw(at: CGPoint(x: bubbleRect.minX + padX, y: bubbleRect.minY + padY), withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()
    }

    // MARK: - Helper for Glossy 2.5D Depth Shading

    private func drawDepthSheen(in rect: CGRect, ctx: CGContext) {
        // Subtle glossy top highlight + soft bottom crescent shadow for rich depth!
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.45).cgColor)
        ctx.fillEllipse(in: CGRect(x: rect.minX + rect.width * 0.22, y: rect.maxY - rect.height * 0.24, width: rect.width * 0.34, height: rect.height * 0.13))
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.08).cgColor)
        ctx.fillEllipse(in: CGRect(x: rect.minX + rect.width * 0.14, y: rect.minY + 1.5, width: rect.width * 0.72, height: rect.height * 0.18))
    }

    // MARK: - 1. Bloop (Original Glowing Mochi-Sprite)

    private func drawBloop(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 11.5)) * 4.2 : 0

        ctx.setFillColor(NSColor(calibratedRed: 0.42, green: 0.78, blue: 0.96, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 7, height: 5))
        ctx.fillEllipse(in: CGRect(x: 3 - stride, y: 0, width: 7, height: 5))

        ctx.setFillColor(NSColor(calibratedRed: 0.52, green: 0.88, blue: 1.0, alpha: 0.24).cgColor)
        ctx.fillEllipse(in: CGRect(x: -21, y: 1, width: 42, height: 37))

        let rect = CGRect(x: -17, y: 3, width: 34, height: 31)
        let body = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 15, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.97, blue: 1.0, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.34, green: 0.70, blue: 0.90, alpha: 0.95).cgColor)
        ctx.setLineWidth(1.7)
        ctx.addPath(body); ctx.strokePath()

        let sway = CGFloat(sin(t * 5.0)) * 2.5
        ctx.setStrokeColor(NSColor(calibratedRed: 0.34, green: 0.72, blue: 0.92, alpha: 1).cgColor)
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: 0, y: 34))
        ctx.addQuadCurve(to: CGPoint(x: sway, y: 41.5), control: CGPoint(x: sway * 0.5, y: 38))
        ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.32, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: sway - 3.6, y: 39, width: 7.2, height: 7.2))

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

    // MARK: - 2. Pebble (Penguin)

    private func drawPebblePenguin(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 11.5)) * 3.8 : 0

        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.18, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 8.5, height: 4.8))
        ctx.fillEllipse(in: CGRect(x: 2.5 - stride, y: 0, width: 8.5, height: 4.8))

        let flap = (actor.state == .waving || actor.state == .jumping || actor.state == .discoDancing || actor.state == .swimmingAcross)
            ? CGFloat(sin(t * 16)) * 5.0 : 0
        ctx.setFillColor(NSColor(calibratedRed: 0.21, green: 0.28, blue: 0.39, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -19.5, y: 11 + flap * 0.5, width: 7, height: 13))
        ctx.fillEllipse(in: CGRect(x: 12.5, y: 11 + flap, width: 7, height: 13))

        let rect = CGRect(x: -16.5, y: 3, width: 33, height: 35)
        let body = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 16, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.22, green: 0.29, blue: 0.40, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.11, green: 0.16, blue: 0.24, alpha: 0.95).cgColor)
        ctx.setLineWidth(1.7)
        ctx.addPath(body); ctx.strokePath()

        ctx.setFillColor(NSColor(calibratedRed: 0.97, green: 0.98, blue: 1.0, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -11.5, y: 4.5, width: 23, height: 22))
        ctx.fillEllipse(in: CGRect(x: -12, y: 20, width: 24, height: 14))

        let scarf = CGPath(roundedRect: CGRect(x: -13.5, y: 13, width: 27, height: 4.6), cornerWidth: 2.3, cornerHeight: 2.3, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.34, blue: 0.38, alpha: 1).cgColor)
        ctx.addPath(scarf); ctx.fillPath()
        ctx.fill(CGRect(x: 6, y: 8.5, width: 4.2, height: 6.0))

        drawCleanFace(actor: actor, eyeY: 27.5, cheekColor: NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.64, alpha: 0.6), mouthStyle: .beak, in: ctx)
    }

    // MARK: - 3. Mochi (Ginger Cat)

    private func drawMochiCat(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 12.0)) * 4.0 : 0
        let tailWag = CGFloat(sin(t * 5.0)) * 4.0

        ctx.setStrokeColor(NSColor(calibratedRed: 0.85, green: 0.56, blue: 0.28, alpha: 1).cgColor)
        ctx.setLineWidth(5.8); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -12, y: 11))
        ctx.addQuadCurve(to: CGPoint(x: -22, y: 23 + tailWag * 0.4), control: CGPoint(x: -23, y: 12))
        ctx.strokePath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.99, green: 0.78, blue: 0.48, alpha: 1).cgColor)
        ctx.setLineWidth(3.6)
        ctx.move(to: CGPoint(x: -12, y: 11))
        ctx.addQuadCurve(to: CGPoint(x: -22, y: 23 + tailWag * 0.4), control: CGPoint(x: -23, y: 12))
        ctx.strokePath()

        ctx.setFillColor(NSColor.white.cgColor)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.78, green: 0.50, blue: 0.24, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.2)
        for rx in [CGRect(x: -10 + stride, y: 0, width: 7, height: 4.8), CGRect(x: 3.5 - stride, y: 0, width: 7, height: 4.8)] {
            ctx.fillEllipse(in: rx); ctx.strokeEllipse(in: rx)
        }

        let catFill = NSColor(calibratedRed: 0.99, green: 0.80, blue: 0.52, alpha: 1).cgColor
        let catStroke = NSColor(calibratedRed: 0.78, green: 0.49, blue: 0.22, alpha: 0.95).cgColor
        for sign: CGFloat in [-1, 1] {
            ctx.beginPath()
            ctx.move(to: CGPoint(x: sign * 13.5, y: 26)); ctx.addLine(to: CGPoint(x: sign * 10.5, y: 39)); ctx.addLine(to: CGPoint(x: sign * 3.0, y: 32)); ctx.closePath()
            ctx.setFillColor(catFill); ctx.fillPath()
            ctx.setStrokeColor(catStroke); ctx.setLineWidth(1.6); ctx.strokePath()

            ctx.beginPath()
            ctx.move(to: CGPoint(x: sign * 11.4, y: 28.5)); ctx.addLine(to: CGPoint(x: sign * 10.0, y: 35.5)); ctx.addLine(to: CGPoint(x: sign * 5.2, y: 31.8)); ctx.closePath()
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.74, alpha: 1).cgColor); ctx.fillPath()
        }

        let rect = CGRect(x: -16.5, y: 3, width: 33, height: 31)
        let body = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 15, transform: nil)
        ctx.setFillColor(catFill); ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(catStroke); ctx.setLineWidth(1.7); ctx.addPath(body); ctx.strokePath()

        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.90, alpha: 0.96).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9, y: 4.5, width: 18, height: 11.5))

        ctx.setStrokeColor(NSColor(calibratedRed: 0.80, green: 0.50, blue: 0.22, alpha: 0.8).cgColor)
        ctx.setLineWidth(1.5)
        for dx: CGFloat in [-2.8, 0.2, 3.2] {
            ctx.move(to: CGPoint(x: dx, y: 33.5)); ctx.addLine(to: CGPoint(x: dx, y: 30.2))
        }
        ctx.strokePath()

        ctx.setStrokeColor(NSColor(calibratedRed: 0.55, green: 0.36, blue: 0.18, alpha: 0.65).cgColor)
        ctx.setLineWidth(1.1)
        ctx.move(to: CGPoint(x: -14, y: 19)); ctx.addLine(to: CGPoint(x: -20, y: 20))
        ctx.move(to: CGPoint(x: -14, y: 16.5)); ctx.addLine(to: CGPoint(x: -20, y: 15.5))
        ctx.move(to: CGPoint(x: 15, y: 19)); ctx.addLine(to: CGPoint(x: 21, y: 20))
        ctx.move(to: CGPoint(x: 15, y: 16.5)); ctx.addLine(to: CGPoint(x: 21, y: 15.5))
        ctx.strokePath()

        drawCleanFace(actor: actor, eyeY: 22.0, cheekColor: NSColor(calibratedRed: 1.0, green: 0.54, blue: 0.62, alpha: 0.58), mouthStyle: .catNose, in: ctx)
    }

    // MARK: - 4. Pip (Songbird)

    private func drawPipBird(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 14.0)) * 3.2 : 0
        let airborne = actor.state == .jumping || actor.state == .falling || actor.state == .parachuting || actor.state == .discoDancing || actor.state == .swimmingAcross
        let wingAngle = airborne ? CGFloat(sin(t * 24.0)) * 0.55 : CGFloat(sin(t * 4.0)) * 0.08

        ctx.setStrokeColor(NSColor(calibratedRed: 0.94, green: 0.58, blue: 0.16, alpha: 1).cgColor)
        ctx.setLineWidth(2.2); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -4.5 + stride, y: 6)); ctx.addLine(to: CGPoint(x: -4.5 + stride, y: 1))
        ctx.move(to: CGPoint(x: 4.5 - stride, y: 6)); ctx.addLine(to: CGPoint(x: 4.5 - stride, y: 1))
        ctx.strokePath()

        let birdStroke = NSColor(calibratedRed: 0.16, green: 0.48, blue: 0.78, alpha: 0.95).cgColor
        ctx.setFillColor(NSColor(calibratedRed: 0.25, green: 0.68, blue: 0.96, alpha: 1).cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -13, y: 14)); ctx.addLine(to: CGPoint(x: -22, y: 19)); ctx.addLine(to: CGPoint(x: -19, y: 11)); ctx.closePath()
        ctx.fillPath()

        let rect = CGRect(x: -15.5, y: 5, width: 31, height: 29)
        let body = CGPath(roundedRect: rect, cornerWidth: 15, cornerHeight: 14, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.42, green: 0.82, blue: 1.0, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(birdStroke); ctx.setLineWidth(1.7)
        ctx.addPath(body); ctx.strokePath()

        ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.98, blue: 0.90, alpha: 0.96).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9, y: 6.5, width: 19, height: 13))

        ctx.setFillColor(NSColor(calibratedRed: 0.28, green: 0.72, blue: 0.97, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -3, y: 33, width: 5, height: 7))
        ctx.fillEllipse(in: CGRect(x: 1, y: 32, width: 4.5, height: 6))

        ctx.saveGState()
        ctx.translateBy(x: -11, y: 17)
        ctx.rotate(by: wingAngle)
        ctx.setFillColor(NSColor(calibratedRed: 0.25, green: 0.66, blue: 0.94, alpha: 1).cgColor)
        ctx.setStrokeColor(birdStroke); ctx.setLineWidth(1.3)
        let wing = CGRect(x: -6, y: -4.5, width: 12, height: 8.5)
        ctx.fillEllipse(in: wing); ctx.strokeEllipse(in: wing)
        ctx.restoreGState()

        drawCleanFace(actor: actor, eyeY: 24.0, cheekColor: NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.66, alpha: 0.62), mouthStyle: .beak, in: ctx)
    }

    // MARK: - 5. Nibbles (Cheese Mouse)

    private func drawNibblesMouse(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 14.0)) * 3.8 : 0

        ctx.setStrokeColor(NSColor(calibratedRed: 0.96, green: 0.62, blue: 0.72, alpha: 1).cgColor)
        ctx.setLineWidth(2.6); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -13, y: 8))
        ctx.addQuadCurve(to: CGPoint(x: -24, y: 15 + CGFloat(sin(t * 7)) * 2.5), control: CGPoint(x: -22, y: 5))
        ctx.strokePath()

        let mouseStroke = NSColor(calibratedRed: 0.48, green: 0.50, blue: 0.58, alpha: 0.95).cgColor
        for ex: CGFloat in [-10.5, 10.5] {
            let outer = CGRect(x: ex - 7.5, y: 25, width: 15, height: 15)
            ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.87, blue: 0.91, alpha: 1).cgColor)
            ctx.fillEllipse(in: outer)
            ctx.setStrokeColor(mouseStroke); ctx.setLineWidth(1.6); ctx.strokeEllipse(in: outer)
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.80, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: ex - 4.5, y: 28, width: 9, height: 9))
        }

        ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.76, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9.5 + stride, y: 0, width: 7, height: 4.5))
        ctx.fillEllipse(in: CGRect(x: 2.5 - stride, y: 0, width: 7, height: 4.5))

        let rect = CGRect(x: -16.5, y: 3, width: 33, height: 29)
        let body = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 14, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.90, green: 0.91, blue: 0.94, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(mouseStroke); ctx.setLineWidth(1.7)
        ctx.addPath(body); ctx.strokePath()

        ctx.setFillColor(NSColor.white.withAlphaComponent(0.75).cgColor)
        ctx.fillEllipse(in: CGRect(x: -8.5, y: 4.5, width: 17, height: 10))

        drawCleanFace(actor: actor, eyeY: 21.0, cheekColor: NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.68, alpha: 0.58), mouthStyle: .mouseNose, in: ctx)
    }

    // MARK: - 6. Koko (Ninja Red Panda — NEW v2.0!)

    private func drawKokoRedPanda(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 13.0)) * 4.2 : 0
        let wag = CGFloat(sin(t * 5.5)) * 3.5

        // Fluffy striped red-panda tail
        ctx.setStrokeColor(NSColor(calibratedRed: 0.80, green: 0.34, blue: 0.18, alpha: 1).cgColor)
        ctx.setLineWidth(8.0); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -12, y: 10))
        ctx.addQuadCurve(to: CGPoint(x: -25, y: 21 + wag * 0.4), control: CGPoint(x: -24, y: 9))
        ctx.strokePath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.99, green: 0.88, blue: 0.72, alpha: 1).cgColor)
        ctx.setLineWidth(3.2)
        ctx.move(to: CGPoint(x: -19, y: 12)); ctx.addLine(to: CGPoint(x: -21, y: 16))
        ctx.strokePath()

        // Dark espresso paws
        ctx.setFillColor(NSColor(calibratedRed: 0.24, green: 0.16, blue: 0.14, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 7.5, height: 4.8))
        ctx.fillEllipse(in: CGRect(x: 3 - stride, y: 0, width: 7.5, height: 4.8))

        // White-rimmed rounded ears
        let rust = NSColor(calibratedRed: 0.86, green: 0.38, blue: 0.20, alpha: 1).cgColor
        let outline = NSColor(calibratedRed: 0.45, green: 0.18, blue: 0.10, alpha: 0.95).cgColor
        for ex: CGFloat in [-11.5, 11.5] {
            let eRect = CGRect(x: ex - 5.5, y: 26.5, width: 11, height: 11)
            ctx.setFillColor(NSColor.white.cgColor); ctx.fillEllipse(in: eRect)
            ctx.setStrokeColor(outline); ctx.setLineWidth(1.5); ctx.strokeEllipse(in: eRect)
            ctx.setFillColor(rust); ctx.fillEllipse(in: CGRect(x: ex - 3.2, y: 28.5, width: 6.4, height: 6.4))
        }

        let rect = CGRect(x: -16.5, y: 3, width: 33, height: 31)
        let body = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 15, transform: nil)
        ctx.setFillColor(rust); ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(outline); ctx.setLineWidth(1.7); ctx.addPath(body); ctx.strokePath()

        // Creamy cheeks/muzzle + white eyebrows
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.90, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -11, y: 12, width: 22, height: 11))
        ctx.fillEllipse(in: CGRect(x: -8.5, y: 25.5, width: 4.5, height: 2.8))
        ctx.fillEllipse(in: CGRect(x: 4.5, y: 25.5, width: 4.5, height: 2.8))

        // Cool crimson ninja headband!
        let band = CGPath(roundedRect: CGRect(x: -16.5, y: 28.5, width: 33, height: 4.2), cornerWidth: 2, cornerHeight: 2, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.18, blue: 0.28, alpha: 1).cgColor)
        ctx.addPath(band); ctx.fillPath()

        drawCleanFace(actor: actor, eyeY: 21.5, cheekColor: NSColor(calibratedRed: 1.0, green: 0.52, blue: 0.58, alpha: 0.6), mouthStyle: .catNose, in: ctx)
    }

    // MARK: - 7. Zuzu (Baby Spark Dragon — NEW v2.0!)

    private func drawZuzuDragon(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 11.0)) * 3.8 : 0
        let flap = CGFloat(sin(t * 16.0)) * 0.4

        // Cute dragon tail + warm tiny flame tip
        ctx.setStrokeColor(NSColor(calibratedRed: 0.22, green: 0.72, blue: 0.56, alpha: 1).cgColor)
        ctx.setLineWidth(5.0); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -12, y: 8))
        ctx.addQuadCurve(to: CGPoint(x: -23, y: 15), control: CGPoint(x: -20, y: 6))
        ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.16, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -27, y: 13, width: 6, height: 7))

        // Tiny emerald dragon wings behind body
        ctx.saveGState()
        ctx.translateBy(x: -14, y: 20); ctx.rotate(by: flap)
        ctx.setFillColor(NSColor(calibratedRed: 0.18, green: 0.62, blue: 0.50, alpha: 1).cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 0, y: 0)); ctx.addLine(to: CGPoint(x: -12, y: 9)); ctx.addLine(to: CGPoint(x: -7, y: -4)); ctx.closePath()
        ctx.fillPath()
        ctx.restoreGState()

        // Little cream horns on top
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.92, blue: 0.68, alpha: 1).cgColor)
        for sign: CGFloat in [-1, 1] {
            ctx.beginPath()
            ctx.move(to: CGPoint(x: sign * 10, y: 31)); ctx.addLine(to: CGPoint(x: sign * 8, y: 40)); ctx.addLine(to: CGPoint(x: sign * 3.5, y: 33)); ctx.closePath()
            ctx.fillPath()
        }

        // Feet
        ctx.setFillColor(NSColor(calibratedRed: 0.18, green: 0.62, blue: 0.48, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 7.5, height: 4.8))
        ctx.fillEllipse(in: CGRect(x: 3 - stride, y: 0, width: 7.5, height: 4.8))

        let rect = CGRect(x: -16.5, y: 3, width: 33, height: 31)
        let body = CGPath(roundedRect: rect, cornerWidth: 15.5, cornerHeight: 15, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.30, green: 0.82, blue: 0.64, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.12, green: 0.48, blue: 0.38, alpha: 0.95).cgColor)
        ctx.setLineWidth(1.7); ctx.addPath(body); ctx.strokePath()

        // Golden cream belly
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.76, alpha: 0.95).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9.5, y: 4.5, width: 19, height: 11.5))

        drawCleanFace(actor: actor, eyeY: 22.0, cheekColor: NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.52, alpha: 0.6), mouthStyle: .smile, in: ctx)
    }

    // MARK: - 8. Boba (Mega-Hop Froggy — NEW v2.0!)

    private func drawBobaFrog(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 11.0)) * 4.5 : 0

        let frogFill = NSColor(calibratedRed: 0.52, green: 0.86, blue: 0.36, alpha: 1).cgColor
        let frogStroke = NSColor(calibratedRed: 0.24, green: 0.54, blue: 0.18, alpha: 0.95).cgColor

        ctx.setFillColor(frogFill)
        ctx.fillEllipse(in: CGRect(x: -11 + stride, y: 0, width: 9, height: 4.8))
        ctx.fillEllipse(in: CGRect(x: 2.5 - stride, y: 0, width: 9, height: 4.8))

        // Top eye bumps!
        for ex: CGFloat in [-8.5, 9.5] {
            let bump = CGRect(x: ex - 6.0, y: 25, width: 12, height: 12)
            ctx.setFillColor(frogFill); ctx.fillEllipse(in: bump)
            ctx.setStrokeColor(frogStroke); ctx.setLineWidth(1.6); ctx.strokeEllipse(in: bump)
        }

        let rect = CGRect(x: -17.5, y: 3, width: 35, height: 28)
        let body = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 14, transform: nil)
        ctx.setFillColor(frogFill); ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(frogStroke); ctx.setLineWidth(1.7); ctx.addPath(body); ctx.strokePath()

        // Creamy lime belly
        ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.99, blue: 0.82, alpha: 0.96).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10.5, y: 4.5, width: 21, height: 11.5))

        // Cute tiny leaf hat right in center!
        ctx.setFillColor(NSColor(calibratedRed: 0.26, green: 0.72, blue: 0.28, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -5, y: 31, width: 11, height: 4.8))

        drawCleanFace(actor: actor, eyeY: 28.5, cheekColor: NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.64, alpha: 0.62), mouthStyle: .smile, in: ctx)
    }

    // MARK: - 9. Tiko (Retro Mini-Bot — NEW v2.0!)

    private func drawTikoRobot(actor: DesklingActor, in ctx: CGContext) {
        let t = actor.animTime
        let stride = (actor.state == .walking || actor.state == .chasingCursor) ? CGFloat(sin(t * 12.0)) * 3.8 : 0

        // Hover-boots
        ctx.setFillColor(NSColor(calibratedRed: 0.34, green: 0.42, blue: 0.56, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -10 + stride, y: 0, width: 7.5, height: 4.8))
        ctx.fillEllipse(in: CGRect(x: 3 - stride, y: 0, width: 7.5, height: 4.8))

        // Glowing bobbing radar antenna
        ctx.setStrokeColor(NSColor(calibratedRed: 0.36, green: 0.46, blue: 0.62, alpha: 1).cgColor)
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: 0, y: 34)); ctx.addLine(to: CGPoint(x: 0, y: 41)); ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 0.24, green: 0.92, blue: 0.78, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -3.5, y: 39, width: 7, height: 7))

        // Pearly-violet rounded-square retro chassis
        let rect = CGRect(x: -16.5, y: 3.5, width: 33, height: 30.5)
        let body = CGPath(roundedRect: rect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.91, blue: 0.99, alpha: 1).cgColor)
        ctx.addPath(body); ctx.fillPath()
        drawDepthSheen(in: rect, ctx: ctx)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.38, green: 0.46, blue: 0.72, alpha: 0.95).cgColor)
        ctx.setLineWidth(1.8); ctx.addPath(body); ctx.strokePath()

        // Dark glossy LED visor screen
        let visor = CGPath(roundedRect: CGRect(x: -12.5, y: 12.5, width: 25, height: 15.5), cornerWidth: 6, cornerHeight: 6, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.20, alpha: 1).cgColor)
        ctx.addPath(visor); ctx.fillPath()

        // Glowing cyan LED eyes inside visor!
        let glowColor = NSColor(calibratedRed: 0.30, green: 0.95, blue: 1.0, alpha: 1).cgColor
        ctx.setFillColor(glowColor); ctx.setStrokeColor(glowColor); ctx.setLineWidth(2.0); ctx.setLineCap(.round)
        if actor.state == .happyPet || actor.state == .discoDancing || actor.state == .waving {
            for ex: CGFloat in [-5.2, 6.2] {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: ex - 2.4, y: 20)); ctx.addQuadCurve(to: CGPoint(x: ex + 2.4, y: 20), control: CGPoint(x: ex, y: 23.8))
                ctx.strokePath()
            }
        } else if actor.isBlinking || actor.state == .sleeping {
            for ex: CGFloat in [-5.2, 6.2] {
                ctx.move(to: CGPoint(x: ex - 2.4, y: 20.5)); ctx.addLine(to: CGPoint(x: ex + 2.4, y: 20.5))
            }
            ctx.strokePath()
        } else {
            ctx.fillEllipse(in: CGRect(x: -7.5, y: 18.2, width: 4.5, height: 4.8))
            ctx.fillEllipse(in: CGRect(x: 4.0, y: 18.2, width: 4.5, height: 4.8))
        }
        // Tiny pixel smile
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -2.0, y: 16.0)); ctx.addQuadCurve(to: CGPoint(x: 3.0, y: 16.0), control: CGPoint(x: 0.5, y: 13.8))
        ctx.strokePath()

        // Cute glowing pink heart LED on chest
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.42, blue: 0.62, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -2.5, y: 6.2, width: 5, height: 4.2))
    }

    // MARK: - Unified Clean Non-Overlapping Face System

    private enum MouthStyle { case smile, beak, catNose, mouseNose }

    private func drawCleanFace(
        actor: DesklingActor,
        eyeY: CGFloat,
        cheekColor: NSColor,
        mouthStyle: MouthStyle,
        in ctx: CGContext
    ) {
        let leftX: CGFloat = -5.2
        let rightX: CGFloat = 7.2
        let midX: CGFloat = 1.0

        ctx.setFillColor(cheekColor.cgColor)
        ctx.fillEllipse(in: CGRect(x: leftX - 6.8, y: eyeY - 5.2, width: 5.4, height: 3.2))
        ctx.fillEllipse(in: CGRect(x: rightX + 1.4, y: eyeY - 5.2, width: 5.4, height: 3.2))

        let happyEyes = actor.state == .happyPet || actor.state == .bellySliding || actor.state == .barSliding
            || actor.state == .waving || actor.state == .discoDancing || actor.state == .sippingChai
            || actor.state == .buttonBouncing || actor.state == .huggingLogo || actor.state == .conversing
        let closedEyes = actor.isBlinking || actor.state == .sleeping
        let dizzyEyes = actor.state == .tripped || actor.state == .plummeting || actor.state == .bodySlammed
        let determinedEyes = actor.state == .wrestling || actor.state == .liftingBuddy || actor.state == .shootingParachute

        ctx.setStrokeColor(NSColor(calibratedRed: 0.13, green: 0.14, blue: 0.20, alpha: 1).cgColor)
        ctx.setLineWidth(1.85); ctx.setLineCap(.round)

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
            if determinedEyes {
                // Cute furrowed competitive eyebrows!
                ctx.move(to: CGPoint(x: leftX - 3, y: eyeY + 4.5)); ctx.addLine(to: CGPoint(x: leftX + 2.5, y: eyeY + 2.5))
                ctx.move(to: CGPoint(x: rightX + 3, y: eyeY + 4.5)); ctx.addLine(to: CGPoint(x: rightX - 2.5, y: eyeY + 2.5))
                ctx.strokePath()
            }
        }

        switch mouthStyle {
        case .beak:
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.16, alpha: 1).cgColor)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: midX - 2.6, y: eyeY - 1.5)); ctx.addLine(to: CGPoint(x: midX + 2.6, y: eyeY - 1.5)); ctx.addLine(to: CGPoint(x: midX, y: eyeY - 5.4)); ctx.closePath()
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
            } else if actor.state == .bathroom || actor.state == .plummeting {
                ctx.strokeEllipse(in: CGRect(x: midX - 1.8, y: eyeY - 6.2, width: 3.6, height: 3.6))
            } else {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: midX - 2.3, y: eyeY - 3.8))
                ctx.addQuadCurve(to: CGPoint(x: midX + 2.3, y: eyeY - 3.8), control: CGPoint(x: midX, y: eyeY - 6.4))
                ctx.strokePath()
            }
        }
    }

    // MARK: - Enhanced v2.0 Story Props

    private func drawWrestlingCloud(in ctx: CGContext, scale: CGFloat, time: Double) {
        ctx.saveGState()
        for i in 0..<6 {
            let ang = time * 4.5 + Double(i) * (Double.pi / 3.0)
            let cx = CGFloat(cos(ang)) * 18.0 * scale
            let cy = (18.0 + CGFloat(sin(ang)) * 11.0) * scale
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.32).cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - 12 * scale, y: cy - 10 * scale, width: 24 * scale, height: 20 * scale))
        }
        ctx.restoreGState()
    }

    private func drawLiftingArms(in ctx: CGContext) {
        ctx.setStrokeColor(NSColor(calibratedRed: 0.25, green: 0.30, blue: 0.40, alpha: 0.9).cgColor)
        ctx.setLineWidth(3.2); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -13, y: 18)); ctx.addLine(to: CGPoint(x: -11, y: 38))
        ctx.move(to: CGPoint(x: 13, y: 18)); ctx.addLine(to: CGPoint(x: 11, y: 38))
        ctx.strokePath()
    }

    private func drawSwimGogglesProp(in ctx: CGContext) {
        // Cute cyan swim goggles + bright yellow snorkel!
        ctx.setStrokeColor(NSColor(calibratedRed: 0.14, green: 0.56, blue: 0.94, alpha: 1).cgColor)
        ctx.setLineWidth(1.8)
        ctx.setFillColor(NSColor(calibratedRed: 0.55, green: 0.92, blue: 1.0, alpha: 0.55).cgColor)
        for rx in [CGRect(x: -9.5, y: 18.5, width: 7.5, height: 5.5), CGRect(x: 3.5, y: 18.5, width: 7.5, height: 5.5)] {
            ctx.fillEllipse(in: rx); ctx.strokeEllipse(in: rx)
        }
        ctx.setStrokeColor(NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.18, alpha: 1).cgColor)
        ctx.setLineWidth(2.4); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 4, y: 16)); ctx.addLine(to: CGPoint(x: 14, y: 16)); ctx.addLine(to: CGPoint(x: 14, y: 36))
        ctx.strokePath()
    }

    private func drawPopBlasterProp(time: Double, in ctx: CGContext) {
        // Cute cartoon bubble/pop-pellet launcher aimed upward!
        let recoil = abs(CGFloat(sin(time * 10.0))) * 2.5
        ctx.saveGState()
        ctx.translateBy(x: 15 - recoil, y: 18)
        ctx.rotate(by: 0.65)
        let barrel = CGPath(roundedRect: CGRect(x: -2, y: -3, width: 15, height: 6), cornerWidth: 3, cornerHeight: 3, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.42, blue: 0.28, alpha: 1).cgColor)
        ctx.addPath(barrel); ctx.fillPath()
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.28, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 11, y: -4, width: 5, height: 8))
        ctx.restoreGState()
    }

    private func drawSleepCapProp(in ctx: CGContext) {
        ctx.setFillColor(NSColor(calibratedRed: 0.42, green: 0.52, blue: 0.94, alpha: 0.95).cgColor)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -12, y: 32)); ctx.addLine(to: CGPoint(x: 10, y: 32)); ctx.addLine(to: CGPoint(x: -16, y: 44)); ctx.closePath()
        ctx.fillPath()
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: -19, y: 41, width: 6, height: 6))
    }

    /// Deep, highly visible cliff-edge fishing rod with long line reaching 105–240pt down + swimming fish silhouette!
    private func drawDeepFishingRodProp(time: Double, caught: Bool, depthPt: CGFloat, in ctx: CGContext) {
        let bob = CGFloat(sin(time * 4.0)) * 2.5
        let clampedDepth = min(max(depthPt, 90), 230)
        ctx.saveGState()

        // Long bamboo rod extending cleanly past the cliff edge
        ctx.setStrokeColor(NSColor(calibratedRed: 0.78, green: 0.54, blue: 0.24, alpha: 1).cgColor)
        ctx.setLineWidth(2.4); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 10, y: 12))
        ctx.addQuadCurve(to: CGPoint(x: 42, y: 32 + bob * 0.4), control: CGPoint(x: 28, y: 32))
        ctx.strokePath()

        // Deep, clearly visible taut fishing line dropping far down the display!
        let endY: CGFloat = caught ? (-clampedDepth * 0.22 + bob) : (-clampedDepth + bob)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.78, green: 0.95, blue: 1.0, alpha: 0.92).cgColor)
        ctx.setLineWidth(1.5)
        ctx.move(to: CGPoint(x: 42, y: 32 + bob * 0.4))
        ctx.addLine(to: CGPoint(x: 42, y: endY))
        ctx.strokePath()

        // Shimmering water-ripple rings around the bobber so it's crystal clear from afar!
        let ripple = 7.0 + CGFloat((time * 2.0).truncatingRemainder(dividingBy: 1.0)) * 12.0
        ctx.setStrokeColor(NSColor(calibratedRed: 0.46, green: 0.85, blue: 1.0, alpha: 0.55).cgColor)
        ctx.setLineWidth(1.3)
        ctx.strokeEllipse(in: CGRect(x: 42 - ripple, y: endY - 3, width: ripple * 2, height: 6))

        if caught {
            // Big shiny golden fish wiggling on the hook!
            let wiggle = CGFloat(sin(time * 18.0)) * 2.5
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.18, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 34, y: endY - 9, width: 16, height: 9.5))
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 49, y: endY - 4.2))
            ctx.addLine(to: CGPoint(x: 56, y: endY + 1 + wiggle))
            ctx.addLine(to: CGPoint(x: 56, y: endY - 9.5 + wiggle))
            ctx.closePath(); ctx.fillPath()
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: 37, y: endY - 5.5, width: 2.2, height: 2.2))
        } else {
            // Red-white bobber + approaching curious fish silhouette!
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.28, blue: 0.34, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 38.5, y: endY - 3.5, width: 7, height: 7))
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fillEllipse(in: CGRect(x: 38.5, y: endY - 3.5, width: 7, height: 3.5))

            let fishApproach = CGFloat(sin(time * 2.4)) * 14.0
            ctx.setFillColor(NSColor(calibratedRed: 0.34, green: 0.78, blue: 0.98, alpha: 0.75).cgColor)
            ctx.fillEllipse(in: CGRect(x: 48 + fishApproach, y: endY - 14, width: 12, height: 6.5))
        }
        ctx.restoreGState()
    }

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
        ctx.translateBy(x: 0, y: 50 * scale)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.7).cgColor)
        ctx.setLineWidth(1.2 * scale)
        ctx.move(to: CGPoint(x: 0, y: 8 * scale)); ctx.addLine(to: CGPoint(x: 0, y: 18 * scale)); ctx.strokePath()
        let r = 8.0 * scale
        ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.92, blue: 1.0, alpha: 0.96).cgColor)
        ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        let colors: [NSColor] = [
            NSColor(calibratedRed: 1.0, green: 0.42, blue: 0.72, alpha: 0.9),
            NSColor(calibratedRed: 0.36, green: 0.86, blue: 1.0, alpha: 0.9),
            NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.32, alpha: 0.9)
        ]
        for i in 0..<3 {
            let phase = CGFloat(sin(time * 8.0 + Double(i) * 2.1))
            ctx.setFillColor(colors[i].cgColor)
            ctx.fill(CGRect(x: phase * 4.2 * scale - 1.8 * scale, y: CGFloat(i - 1) * 3.2 * scale - 1.4 * scale, width: 3.4 * scale, height: 2.8 * scale))
        }
        ctx.restoreGState()
    }

    private func drawChaiCupProp(time: Double, in ctx: CGContext) {
        let sip = CGFloat(sin(time * 5.0)) * 1.6
        ctx.saveGState()
        ctx.translateBy(x: 15, y: 9 + sip)
        let cup = CGPath(roundedRect: CGRect(x: -4.5, y: -4, width: 9, height: 9.5), cornerWidth: 2, cornerHeight: 2, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.90, alpha: 1).cgColor)
        ctx.addPath(cup); ctx.fillPath()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.72, green: 0.45, blue: 0.24, alpha: 0.9).cgColor)
        ctx.setLineWidth(1.3); ctx.addPath(cup); ctx.strokePath()
        ctx.strokeEllipse(in: CGRect(x: 4, y: -1.5, width: 3.5, height: 5))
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
        ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.28, blue: 0.38, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -11, y: 33, width: 20, height: 6.5))
        ctx.fill(CGRect(x: -2, y: 38.5, width: 2.4, height: 3.0))
        let swish = CGFloat(sin(time * 10.0)) * 0.35
        ctx.saveGState()
        ctx.translateBy(x: 16, y: 13); ctx.rotate(by: swish)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.74, green: 0.52, blue: 0.26, alpha: 1).cgColor)
        ctx.setLineWidth(2.2); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -4, y: -4)); ctx.addLine(to: CGPoint(x: 6, y: 6)); ctx.strokePath()
        ctx.setFillColor(NSColor(calibratedRed: 0.34, green: 0.76, blue: 1.0, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 4.5, y: 4.5, width: 5, height: 5))
        ctx.restoreGState()
    }

    private func drawEatingProp(species: CharacterSpecies, time: Double, in ctx: CGContext) {
        let lift = CGFloat(sin(time * 10.0)) * 1.8
        ctx.saveGState()
        ctx.translateBy(x: 15, y: 9 + lift)
        switch species {
        case .bloop, .koko, .zuzu:
            ctx.setFillColor(NSColor(calibratedRed: 0.93, green: 0.78, blue: 0.48, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -6, y: -3, width: 12, height: 8))
            ctx.setFillColor(NSColor(calibratedRed: 0.76, green: 0.52, blue: 0.24, alpha: 0.7).cgColor)
            ctx.fillEllipse(in: CGRect(x: -2, y: 0, width: 3, height: 2))
        case .pebble, .mochi:
            ctx.setFillColor(NSColor(calibratedRed: 0.55, green: 0.82, blue: 0.98, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -6, y: -2, width: 10, height: 6))
        case .pip, .boba:
            ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.28, blue: 0.45, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: -3.5, y: -2.5, width: 7, height: 7))
        case .nibbles, .tiko:
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.24, alpha: 1).cgColor)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -5, y: -3)); ctx.addLine(to: CGPoint(x: 7, y: -3)); ctx.addLine(to: CGPoint(x: 1, y: 6)); ctx.closePath()
            ctx.fillPath()
        }
        ctx.restoreGState()
    }

    private func drawBathroomPrivacyCloud(time: Double, in ctx: CGContext) {
        let pulse = CGFloat(sin(time * 8.0)) * 1.2
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.90).cgColor)
        ctx.fillEllipse(in: CGRect(x: 10, y: 1 + pulse * 0.4, width: 12, height: 9))
        ctx.fillEllipse(in: CGRect(x: 16, y: 3 - pulse * 0.4, width: 10, height: 8))
        ctx.setStrokeColor(NSColor(calibratedRed: 0.46, green: 0.80, blue: 0.98, alpha: 0.88).cgColor)
        ctx.setLineWidth(1.6); ctx.setLineDash(phase: CGFloat(time * 24), lengths: [3, 3])
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 18, y: 5)); ctx.addQuadCurve(to: CGPoint(x: 28, y: -12), control: CGPoint(x: 27, y: 4))
        ctx.strokePath(); ctx.setLineDash(phase: 0, lengths: [])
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
            ctx.beginPath(); ctx.addArc(center: CGPoint(x: 0, y: 24 + beat), radius: 17, startAngle: 0.15, endAngle: .pi - 0.15, clockwise: false); ctx.strokePath()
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
        let deck = CGPath(roundedRect: CGRect(x: -16, y: 2.0, width: 32, height: 3.4), cornerWidth: 1.7, cornerHeight: 1.7, transform: nil)
        ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.44, blue: 0.36, alpha: 1).cgColor)
        ctx.addPath(deck); ctx.fillPath()
        ctx.setFillColor(NSColor(calibratedRed: 0.20, green: 0.24, blue: 0.32, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: -11, y: 0, width: 4.0, height: 3.5))
        ctx.fillEllipse(in: CGRect(x: 7, y: 0, width: 4.0, height: 3.5))
    }

    private func drawHangingPaws(in ctx: CGContext) {
        ctx.setFillColor(NSColor.white.withAlphaComponent(0.95).cgColor)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.22, green: 0.28, blue: 0.38, alpha: 0.85).cgColor)
        ctx.setLineWidth(1.4)
        for px: CGFloat in [-10, 4] {
            let paw = CGRect(x: px, y: 31.5, width: 6.5, height: 6.5)
            ctx.fillEllipse(in: paw); ctx.strokeEllipse(in: paw)
        }
    }
}
