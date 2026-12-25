import AppKit

enum CowboyScale: String, CaseIterable {
    case compact = "Compact (75%)"
    case normal = "Normal (100%)"
    case large = "Large (125%)"

    var factor: CGFloat {
        switch self {
        case .compact: return 0.75
        case .normal: return 1.0
        case .large: return 1.25
        }
    }

    var shortLabel: String {
        switch self {
        case .compact: return "Compact 75%"
        case .normal: return "Normal 100%"
        case .large: return "Large 125%"
        }
    }
}

// Only this small panel receives mouse events. The full-size canvas is click-through.
final class CowboyHitView: NSView {
    var direction: CGFloat = -1 {
        didSet { if oldValue != direction { needsDisplay = true } }
    }
    var cowboyScale: CGFloat = 1.0 {
        didSet { if oldValue != cowboyScale { needsDisplay = true } }
    }
    var shouldDrawCowboy = true {
        didSet { if oldValue != shouldDrawCowboy { needsDisplay = true } }
    }
    var onLeftClick: (() -> Void)?
    var onDragDelta: ((CGFloat, CGFloat) -> Void)?
    var onDragEnd: (() -> Void)?
    var contextMenuProvider: (() -> NSMenu)?
    private var dragStartScreen: NSPoint = .zero
    private var didDrag = false

    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(dirtyRect)
        if shouldDrawCowboy {
            if direction > 0 {
                ctx.translateBy(x: bounds.width, y: 0)
                ctx.scaleBy(x: -1, y: 1)
            }
            ReelArt.render(state: .idle, in: ctx, bounds: bounds,
                           cowboyFeet: pt(bounds.midX, 12 * cowboyScale),
                           cowboyScale: cowboyScale)
        } else {
            // Keep the non-activating panel hittable when the effects view draws the cowboy.
            ctx.setFillColor(color(0, 0.004))
            ctx.fill(bounds)
        }
    }

    override func mouseDown(with event: NSEvent) {
        dragStartScreen = NSEvent.mouseLocation
        didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        let now = NSEvent.mouseLocation
        let dx = now.x - dragStartScreen.x
        let dy = now.y - dragStartScreen.y
        if !didDrag && hypot(dx, dy) > 4 {
            didDrag = true
        }
        if didDrag {
            dragStartScreen = now
            onDragDelta?(dx, dy)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if didDrag {
            onDragEnd?()
        } else {
            onLeftClick?()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let menu = contextMenuProvider?() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}

// MARK: - Full-Window Click-Through Effects View

final class EffectsView: NSView {
    var sceneState: SceneState = .idle
    var cowboyAnchor: CGPoint = CGPoint(x: 420, y: 74)
    var showBubbles: Bool = true
    var cowboyScale: CGFloat = 1.0

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard sceneState != .idle,
              let ctx = NSGraphicsContext.current?.cgContext else {
            return
        }
        ctx.clear(dirtyRect)
        ReelArt.render(state: sceneState, in: ctx, bounds: bounds,
                       cowboyFeet: cowboyAnchor, showBubbles: showBubbles,
                       cowboyScale: cowboyScale)
    }
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

extension CGPoint {
    func offset(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { pt(x + dx, y + dy) }
    func toward(_ b: CGPoint, _ t: CGFloat) -> CGPoint { offset((b.x - x) * t, (b.y - y) * t) }
    func polar(_ angle: CGFloat, _ radius: CGFloat) -> CGPoint { offset(cos(angle) * radius, sin(angle) * radius) }
}

func limit(_ x: CGFloat, _ low: CGFloat = 0, _ high: CGFloat = 1) -> CGFloat {
    max(low, min(high, x))
}

func smooth(_ t: CGFloat) -> CGFloat {
    let x = limit(t)
    return x * x * (3 - 2 * x)
}

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

let ink = color(0x1D1514)
let cream = color(0xF7F5EE)
let gold = color(0xFFD14B)
let orange = color(0xFF842B)
let red = color(0xCE2524)

// All scene coordinates are in points, relative to the lower left of the overlay.
struct ReelArt {
    let c: CGContext
    let bounds: CGRect
    let feet: CGPoint
    let showBubbles: Bool
    let cowboyScale: CGFloat
    var target: CGPoint { pt(min(210, bounds.width * 0.30), min(150, bounds.height * 0.34)) }
    var facing: CGFloat { feet.x < target.x ? 1 : -1 }

    static let defaultX: CGFloat = 0.80
    static let defaultY: CGFloat = 84

    static func render(state: SceneState, in ctx: CGContext, bounds: CGRect, cowboyFeet: CGPoint,
                       showBubbles: Bool = true, cowboyScale: CGFloat = 1.0) {
        guard bounds.width > 20 && bounds.height > 20 else { return }
        let art = ReelArt(c: ctx, bounds: bounds, feet: cowboyFeet,
                          showBubbles: showBubbles, cowboyScale: cowboyScale)
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setAllowsAntialiasing(true)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        defer { NSGraphicsContext.restoreGraphicsState() }
        switch state {
        case .idle: art.drawCowboy(at: cowboyFeet, scale: cowboyScale)
        case .working(let elapsed): art.working(elapsed)
        case .whip(let p, let caption): art.whip(p, caption)
        case .megaWhip(let p): art.megaWhip(p)
        case .destroyer(let p): art.worldDestroyer(p)
        case .airstrike(let p): art.airstrike(p)
        case .reinforcements(let p): art.reinforcements(p)
        case .duel(let p): art.duel(p)
        case .jurassic(let p): art.jurassicWhip(p)
        case .done(let p, let aborted): art.done(p, aborted)
        }
    }

    func local(_ at: CGPoint = .zero, scale: CGFloat = 1, mirror: CGFloat = 1,
               angle: CGFloat = 0, _ body: () -> Void) {
        c.saveGState()
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: angle)
        c.scaleBy(x: scale * mirror, y: scale)
        body()
        c.restoreGState()
    }

    func fade(_ alpha: CGFloat, _ body: () -> Void) {
        guard alpha > 0 else { return }
        if alpha >= 1 { body(); return }
        c.saveGState()
        c.setAlpha(alpha)
        c.beginTransparencyLayer(auxiliaryInfo: nil)
        body()
        c.endTransparencyLayer()
        c.restoreGState()
    }

    func ellipse(_ center: CGPoint, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2), transform: nil)
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
    }

    func path(_ points: [CGPoint]) -> CGMutablePath {
        let line = CGMutablePath()
        line.addLines(between: points)
        return line
    }

    func stroke(_ line: CGPath, _ paint: CGColor, _ width: CGFloat) {
        c.addPath(line)
        c.setStrokeColor(paint)
        c.setLineWidth(width)
        c.strokePath()
    }

    func fill(_ shape: CGPath, _ paint: CGColor, border: CGFloat = 0, borderColor: CGColor = ink) {
        c.addPath(shape)
        c.setFillColor(paint)
        c.fillPath()
        if border > 0 { stroke(shape, borderColor, border) }
    }

    func glow(_ center: CGPoint, _ radius: CGFloat, _ colors: [CGColor]) {
        guard radius > 0, let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                                    colors: colors as CFArray, locations: nil) else { return }
        c.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                             endCenter: center, endRadius: radius, options: [])
    }

    func shadow(_ center: CGPoint, width: CGFloat) {
        local(center) {
            fill(ellipse(.zero, width * 0.44, 4.5), color(0, 0.34))
        }
    }

    func lettering(_ text: String, _ size: CGFloat, _ paint: CGColor, bold: Bool = false) -> NSAttributedString {
        let font = NSFont.systemFont(ofSize: size, weight: bold ? .black : .bold)
        let descriptor = font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor
        return NSAttributedString(string: text, attributes: [
            .font: NSFont(descriptor: descriptor, size: size) ?? font,
            .foregroundColor: NSColor(cgColor: paint) ?? .white
        ])
    }

    func speech(_ text: String, from tip: CGPoint, dx: CGFloat = 0, rise: CGFloat = 19,
                size: CGFloat = 14, accent: CGColor = ink, urgent: Bool = false) {
        guard showBubbles else { return }
        let label = lettering(text, size, accent, bold: accent != ink || urgent)
        let w = ceil(label.size().width + size * 1.6)
        let h = ceil(label.size().height + size * 0.86)
        let crowded = tip.y + rise + h > bounds.height - 4
        let side = tip.x < bounds.midX ? 1.0 : -1.0
        let offset = crowded ? side * (w / 2 + 38) : dx
        let x = limit(tip.x + offset - w / 2, 4, bounds.width - w - 4)
        let y = limit(tip.y + rise, 4, bounds.height - h - 4)
        let base = limit(tip.x, x + 17, x + w - 17)
        let tail: CGPath
        if tip.y >= y - 3 {
            let edge = tip.x < x ? x + 2 : x + w - 2
            tail = path([pt(edge, y + h / 2 - 6), tip, pt(edge, y + h / 2 + 6)])
        } else {
            tail = path([pt(base - 6, y + 2), tip, pt(base + 6, y + 2)])
        }
        let body = box(x, y, w, h, min(11, h * 0.38))
        let rim = urgent ? color(0xB92A2A) : ink
        local {
            if urgent {
                stroke(body, color(0xFF4238, 0.34), 7.5)
            }
            stroke(body, rim, 3.6)
            stroke(tail, rim, 3.6)
        }
        fill(body, cream)
        fill(tail, cream)
        label.draw(at: pt(round(x + (w - label.size().width) / 2), round(y + (h - label.size().height) / 2)))
    }

    func comic(_ text: String, _ center: CGPoint, _ size: CGFloat, _ paint: CGColor, tilt: CGFloat = 0.05) {
        let label = lettering(text, size, paint, bold: true)
        let origin = pt(-label.size().width / 2, -label.size().height / 2)
        let outlined = NSMutableAttributedString(attributedString: label)
        outlined.addAttributes([.strokeColor: NSColor(cgColor: ink) ?? .black, .strokeWidth: -10],
                               range: NSRange(location: 0, length: label.length))
        local(center, angle: tilt) {
            outlined.draw(at: origin)
            label.draw(at: origin)
        }
    }
}
