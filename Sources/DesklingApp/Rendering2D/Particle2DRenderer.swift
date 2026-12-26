import AppKit
import CoreGraphics
import DesklingCore

/// Renders glowing magic portals and all playful 2D/3D-overlay particles
/// (hearts, crumbs, bubbles, pop-pellets, parachute scraps, POW! bursts, fire sparks, rainbow stars).
final class Particle2DRenderer {
    private let rainbowPalette: [NSColor] = [
        NSColor(calibratedRed: 1.0, green: 0.42, blue: 0.62, alpha: 1),
        NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.24, alpha: 1),
        NSColor(calibratedRed: 0.34, green: 0.86, blue: 0.62, alpha: 1),
        NSColor(calibratedRed: 0.34, green: 0.74, blue: 1.0, alpha: 1),
        NSColor(calibratedRed: 0.74, green: 0.52, blue: 1.0, alpha: 1),
        NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.32, alpha: 1)
    ]

    /// Renders swirling glowing teleport portals for `portalDive` warps!
    func drawPortals(_ portals: [ActivePortal], in ctx: CGContext) {
        for portal in portals {
            let progress = min(max(portal.age / max(portal.lifetime, 0.01), 0), 1)
            let pop = sin(.pi * progress)
            let rx = CGFloat(22.0 * pop)
            let ry = CGFloat(34.0 * pop)
            guard rx > 1 else { continue }

            let cx = CGFloat(portal.position.x)
            let cy = CGFloat(portal.position.y)

            ctx.saveGState()
            let outerColor = portal.isExit
                ? NSColor(calibratedRed: 0.74, green: 0.42, blue: 1.0, alpha: CGFloat(pop * 0.85))
                : NSColor(calibratedRed: 0.22, green: 0.86, blue: 1.0, alpha: CGFloat(pop * 0.85))
            ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.28, alpha: CGFloat(pop * 0.85)).cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))

            ctx.setStrokeColor(outerColor.cgColor)
            ctx.setLineWidth(3.5)
            ctx.strokeEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))

            ctx.setStrokeColor(NSColor.white.withAlphaComponent(CGFloat(pop * 0.75)).cgColor)
            ctx.setLineWidth(1.5)
            ctx.setLineDash(phase: CGFloat(portal.age * 36), lengths: [6, 5])
            ctx.strokeEllipse(in: CGRect(x: cx - rx * 0.72, y: cy - ry * 0.72, width: rx * 1.44, height: ry * 1.44))
            ctx.restoreGState()
        }
    }

    func draw(particles: [Particle], in ctx: CGContext) {
        for p in particles {
            let alpha = CGFloat(max(0, 1.0 - p.progress))
            let x = CGFloat(p.position.x)
            let y = CGFloat(p.position.y)
            let s = CGFloat(p.size)

            ctx.saveGState()
            switch p.kind {
            case .crumb:
                ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.68, blue: 0.34, alpha: alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s * 0.8))

            case .heart:
                drawGlyph("❤️", at: CGPoint(x: x, y: y), size: s + 2, alpha: alpha, in: ctx)

            case .zzz:
                drawGlyph("Z", at: CGPoint(x: x, y: y), size: s + CGFloat(p.progress) * 4, alpha: alpha, color: NSColor(calibratedRed: 0.45, green: 0.62, blue: 0.96, alpha: alpha), in: ctx)

            case .musicNote:
                drawGlyph("♪", at: CGPoint(x: x, y: y), size: s + 4, alpha: alpha, color: NSColor(calibratedRed: 0.96, green: 0.38, blue: 0.54, alpha: alpha), in: ctx)

            case .rainbowStar:
                let c = rainbowPalette[abs(p.colorIndex) % rainbowPalette.count].withAlphaComponent(alpha)
                drawGlyph("✦", at: CGPoint(x: x, y: y), size: s + 3, alpha: alpha, color: c, in: ctx)

            case .dizzyStar:
                drawGlyph("★", at: CGPoint(x: x, y: y), size: s + 2, alpha: alpha, color: NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.25, alpha: alpha), in: ctx)

            case .powBurst:
                let word = (p.colorIndex % 2 == 0) ? "POW!" : "BONK!"
                let c = rainbowPalette[abs(p.colorIndex) % rainbowPalette.count].withAlphaComponent(alpha)
                drawGlyph(word, at: CGPoint(x: x - 14, y: y), size: s + 1, alpha: alpha, color: c, in: ctx)

            case .popPellet:
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.24, alpha: alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))
                ctx.setStrokeColor(NSColor(calibratedRed: 1.0, green: 0.36, blue: 0.24, alpha: alpha).cgColor)
                ctx.setLineWidth(1.5)
                ctx.strokeEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))

            case .parachuteScrap:
                let scrapColor = (p.colorIndex % 2 == 0)
                    ? NSColor(calibratedRed: 1.0, green: 0.48, blue: 0.56, alpha: alpha)
                    : NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.42, alpha: alpha)
                ctx.setFillColor(scrapColor.cgColor)
                ctx.fill(CGRect(x: x - s * 0.5, y: y - s * 0.3, width: s, height: s * 0.6))

            case .bubble:
                ctx.setFillColor(NSColor(calibratedRed: 0.72, green: 0.94, blue: 1.0, alpha: alpha * 0.35).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))
                ctx.setStrokeColor(NSColor(calibratedRed: 0.82, green: 0.97, blue: 1.0, alpha: alpha * 0.9).cgColor)
                ctx.setLineWidth(1.2)
                ctx.strokeEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))

            case .portalRing:
                ctx.setStrokeColor(NSColor(calibratedRed: 0.52, green: 0.78, blue: 1.0, alpha: alpha).cgColor)
                ctx.setLineWidth(1.8)
                ctx.strokeEllipse(in: CGRect(x: x - s * 0.6, y: y - s * 0.6, width: s * 1.2, height: s * 1.2))

            case .fireSpark:
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.16, alpha: alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))

            case .paintDot:
                let c = rainbowPalette[abs(p.colorIndex) % rainbowPalette.count].withAlphaComponent(alpha)
                ctx.setFillColor(c.cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))

            case .steam:
                ctx.setFillColor(NSColor.white.withAlphaComponent(alpha * 0.55).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s * 1.1, height: s * 1.1))

            case .sparkle:
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.42, alpha: alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))

            case .bathroomMist, .fishSplash:
                ctx.setFillColor(NSColor(calibratedRed: 0.52, green: 0.85, blue: 1.0, alpha: alpha * 0.85).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))

            case .popcorn:
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.72, alpha: alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.4, y: y - s * 0.4, width: s * 0.8, height: s * 0.8))

            case .sweat:
                ctx.setFillColor(NSColor(calibratedRed: 0.46, green: 0.82, blue: 1.0, alpha: alpha * 0.88).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.35, y: y - s * 0.5, width: s * 0.7, height: s * 1.1))

            case .dustPuff:
                ctx.setFillColor(NSColor.white.withAlphaComponent(alpha * 0.65).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s * 1.2, height: s * 0.9))
            }
            ctx.restoreGState()
        }
    }

    private func drawGlyph(
        _ glyph: String,
        at point: CGPoint,
        size: CGFloat,
        alpha: CGFloat,
        color: NSColor? = nil,
        in ctx: CGContext
    ) {
        var attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: .bold)
        ]
        if let color { attrs[.foregroundColor] = color }
        ctx.setAlpha(alpha)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        (glyph as NSString).draw(at: point, withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()
    }
}
