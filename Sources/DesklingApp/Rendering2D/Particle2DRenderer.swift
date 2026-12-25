import AppKit
import CoreGraphics
import DesklingCore

/// Renders playful 2D particles (hearts, food crumbs, Zzz, music notes, sparkles, dust, bathroom mist).
final class Particle2DRenderer {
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

            case .sparkle:
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.42, alpha: alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))

            case .bathroomMist:
                ctx.setFillColor(NSColor(calibratedRed: 0.55, green: 0.85, blue: 1.0, alpha: alpha * 0.75).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.5, y: y - s * 0.5, width: s, height: s))

            case .popcorn:
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.72, alpha: alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - s * 0.4, y: y - s * 0.4, width: s * 0.8, height: s * 0.8))

            case .dustPuff, .sweat:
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
        if let color {
            attrs[.foregroundColor] = color
        }
        ctx.setAlpha(alpha)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        (glyph as NSString).draw(at: point, withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()
    }
}
