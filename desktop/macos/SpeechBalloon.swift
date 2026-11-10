import AppKit

// Manga-style speech balloons. Presentation only: the words and the tone come from
// PetBehavior; nothing here decides what she says or when.

/// Where a balloon sits relative to the pet, in screen coordinates. Pure geometry.
struct SpeechBalloonLayout {
    enum Side: String { case above, right, left, below }
    /// The balloon window.
    let frame: NSRect
    /// The balloon body and the point its tail reaches for, both in screen coordinates.
    let body: NSRect
    let tip: NSPoint
    let side: Side
    /// Room around the body for the outline, the accent ticks and the thought circles.
    static let padding: CGFloat = 10

    /// Above her head when there is room; otherwise beside her face, then below.
    /// `pet` is the rectangle the drawn character really occupies, not her whole window, so
    /// the tail reaches her whether she stands or sits low at the table.
    /// `avoid` is the task-status card, which the balloon never covers.
    init(body size: NSSize, pet: NSRect, screen: NSRect, avoid: NSRect? = nil) {
        let tail = max(12, size.height * 0.34)
        func candidate(_ side: Side) -> (NSRect, NSPoint) {
            switch side {
            case .above:
                let tip = NSPoint(x: pet.midX + 0.08 * pet.width, y: pet.maxY - 0.04 * pet.height)
                var x = pet.midX + min(0.30 * pet.width, 0.22 * size.width) - size.width / 2
                x = min(max(x, screen.minX + Self.padding), screen.maxX - Self.padding - size.width)
                return (NSRect(x: x, y: tip.y + tail, width: size.width, height: size.height), tip)
            case .below:
                let tip = NSPoint(x: pet.midX, y: pet.minY + 0.04 * pet.height)
                var x = pet.midX - size.width / 2
                x = min(max(x, screen.minX + Self.padding), screen.maxX - Self.padding - size.width)
                return (NSRect(x: x, y: tip.y - tail - size.height, width: size.width, height: size.height), tip)
            case .right:
                let tip = NSPoint(x: pet.midX + 0.36 * pet.width, y: pet.maxY - 0.27 * pet.height)
                return (NSRect(x: tip.x + tail, y: tip.y + 0.06 * pet.height - size.height / 2,
                               width: size.width, height: size.height), tip)
            case .left:
                let tip = NSPoint(x: pet.midX - 0.36 * pet.width, y: pet.maxY - 0.27 * pet.height)
                return (NSRect(x: tip.x - tail - size.width, y: tip.y + 0.06 * pet.height - size.height / 2,
                               width: size.width, height: size.height), tip)
            }
        }
        func window(_ body: NSRect, _ tip: NSPoint) -> NSRect {
            body.union(NSRect(x: tip.x, y: tip.y, width: 0, height: 0)).insetBy(dx: -Self.padding, dy: -Self.padding)
        }
        // The roomier side first, so a pet parked at a screen edge speaks toward the middle.
        let sides: [Side] = pet.midX - screen.minX > screen.maxX - pet.midX
            ? [.above, .left, .right, .below] : [.above, .right, .left, .below]
        var chosen: (Side, NSRect, NSPoint)?
        for side in sides {
            let (body, tip) = candidate(side)
            let frame = window(body, tip)
            if screen.contains(frame) && !(avoid.map { $0.intersects(frame) } ?? false) {
                chosen = (side, body, tip); break
            }
        }
        if chosen == nil {
            // Nothing fits cleanly: stay above and slide back onto the screen.
            var (body, tip) = candidate(.above)
            let frame = window(body, tip)
            let dy = min(0, screen.maxY - frame.maxY) + max(0, screen.minY - frame.minY)
            body.origin.y += dy; tip.y += dy
            chosen = (.above, body, tip)
        }
        side = chosen!.0; body = chosen!.1; tip = chosen!.2
        frame = window(body, tip)
    }
}

enum SpeechBalloonArt {
    static func font(size: CGFloat) -> NSFont {
        NSFont(name: "HannotateSC-W7", size: size) ?? NSFont(name: "STYuanti-SC-Bold", size: size)
            ?? .boldSystemFont(ofSize: size)
    }
    /// 12 pt at the smallest pet size, growing a little with the pet.
    static func fontSize(petWidth: CGFloat) -> CGFloat { min(16, max(12, 12 + (petWidth - 160) / 40)) }

    private static func attributes(_ size: CGFloat) -> [NSAttributedString.Key: Any] {
        [.font: font(size: size), .foregroundColor: NSColor(white: 0.08, alpha: 1)]
    }
    static func textSize(_ lines: [String], fontSize: CGFloat) -> NSSize {
        let sizes = lines.map { ($0 as NSString).size(withAttributes: attributes(fontSize)) }
        return NSSize(width: ceil(sizes.map(\.width).max() ?? 0),
                      height: ceil(sizes.reduce(0) { $0 + $1.height }))
    }
    /// The outer size each shape needs so the words sit inside its drawn outline.
    static func bodySize(_ lines: [String], style: BalloonStyle, fontSize: CGFloat) -> NSSize {
        let text = textSize(lines, fontSize: fontSize), k = fontSize / 12
        switch style {
        case .speech: return NSSize(width: text.width * 1.25 + 14 * k, height: text.height * 1.75 + 10 * k)
        case .shout: return NSSize(width: (text.width * 1.2 + 12 * k) / 0.70, height: (text.height * 1.5 + 12 * k) / 0.70)
        case .thought: // the words sit inside the ring of cusps; the bumps add `cloudBulge` all round
            return NSSize(width: text.width * 1.3 + (10 + 2 * cloudBulge) * k, height: text.height * 1.6 + (8 + 2 * cloudBulge) * k)
        case .flat: return NSSize(width: text.width + 34 * k, height: text.height + 28 * k)
        }
    }

    /// How far a cloud bump rises above the cusps on either side of it, at 12 pt.
    static let cloudBulge: CGFloat = 9

    private static func ellipse(_ r: NSRect, _ angle: CGFloat, _ factor: CGFloat = 1) -> NSPoint {
        NSPoint(x: r.midX + r.width / 2 * factor * cos(angle), y: r.midY + r.height / 2 * factor * sin(angle))
    }
    private static func tailAngle(_ r: NSRect, _ tip: NSPoint) -> CGFloat {
        atan2((tip.y - r.midY) / (r.height / 2), (tip.x - r.midX) / (r.width / 2))
    }

    /// The outline of the balloon body with its tail, plus the detached pieces that are filled
    /// and stroked the same way (thought circles) and the accent strokes that are only drawn.
    static func shapes(style: BalloonStyle, body r: NSRect, tip: NSPoint, scale k: CGFloat)
        -> (outline: NSBezierPath, pieces: [NSBezierPath], accents: NSBezierPath?) {
        let path = NSBezierPath(), toward = tailAngle(r, tip)
        switch style {
        case .speech:
            // An oval whose outline opens into a tail that hooks slightly to one side.
            let half: CGFloat = 0.20, steps = 64
            let start = toward + half, sweep = 2 * CGFloat.pi - 2 * half
            path.move(to: ellipse(r, start))
            for i in 1...steps { path.line(to: ellipse(r, start + sweep * CGFloat(i) / CGFloat(steps))) }
            let a = ellipse(r, start), b = ellipse(r, start + sweep)
            let dx = tip.x - r.midX, dy = tip.y - r.midY, length = max(1, hypot(dx, dy))
            let hook = NSPoint(x: -dy / length * 4 * k, y: dx / length * 4 * k)
            func bend(_ p: NSPoint) -> NSPoint { NSPoint(x: (p.x + tip.x) / 2 + hook.x, y: (p.y + tip.y) / 2 + hook.y) }
            path.curve(to: tip, controlPoint1: bend(b), controlPoint2: bend(b))
            path.curve(to: a, controlPoint1: bend(a), controlPoint2: bend(a))
            path.close()
            return (path, [], nil)
        case .shout:
            // A burst: uneven spikes joined by scooped edges, one spike stretched into the tail.
            let reach: [CGFloat] = [1.0, 0.9, 1.04, 0.88, 1.0, 0.93, 1.05, 0.9, 0.98, 0.92, 1.03, 0.89]
            let lean: [CGFloat] = [0.05, -0.04, 0.03, 0.06, -0.05, 0.02, -0.03, 0.05, -0.02, 0.04, -0.06, 0.01]
            let n = reach.count
            let angles = (0..<n).map { 2 * CGFloat.pi * CGFloat($0) / CGFloat(n) + lean[$0] }
            func distance(_ a: CGFloat) -> CGFloat { abs(atan2(sin(a - toward), cos(a - toward))) }
            let tailSpike = (0..<n).min { distance(angles[$0]) < distance(angles[$1]) }!
            let points = (0..<n).map { $0 == tailSpike ? tip : ellipse(r, angles[$0], reach[$0]) }
            path.move(to: points[0])
            for i in 0..<n {
                let next = (i + 1) % n
                var mid = (angles[i] + angles[next]) / 2
                if next == 0 { mid += .pi }
                let control = ellipse(r, mid, 0.60)
                path.curve(to: points[next], controlPoint1: control, controlPoint2: control)
            }
            path.close()
            // Three short emphasis ticks at the upper corner, away from the tail.
            let accents = NSBezierPath(), corner: CGFloat = tip.x > r.midX ? 2.36 : 0.78
            for offset in [-0.16, 0, 0.16] as [CGFloat] {
                accents.move(to: ellipse(r, corner + offset, 1.02))
                accents.line(to: ellipse(r, corner + offset * 1.25, 1.02 + (offset == 0 ? 0.22 : 0.16)))
            }
            return (path, [], accents)
        case .thought:
            // A cloud: round bumps of uneven width, spaced by distance along the outline so the
            // ends are as soft as the top; small circles drift toward her instead of a tail.
            let inner = r.insetBy(dx: cloudBulge * k, dy: cloudBulge * k), samples = 360
            let ring = (0...samples).map { ellipse(inner, 2 * CGFloat.pi * CGFloat($0) / CGFloat(samples)) }
            var travelled: [CGFloat] = [0]
            for i in 1...samples { travelled.append(travelled[i - 1] + hypot(ring[i].x - ring[i - 1].x, ring[i].y - ring[i - 1].y)) }
            let count = max(7, Int((travelled[samples] / (22 * k)).rounded()))
            let vary: [CGFloat] = [0.18, -0.18, 0.07, -0.11, 0.14, -0.05]
            let widths = (0..<count).map { 1 + vary[$0 % vary.count] }, total = widths.reduce(0, +)
            func point(at fraction: CGFloat) -> NSPoint {
                let target = (fraction - floor(fraction)) * travelled[samples]
                return ring[travelled.firstIndex { $0 >= target } ?? samples]
            }
            var along: CGFloat = 0.04
            var from = point(at: along)
            path.move(to: from)
            for width in widths {
                along += width / total
                let to = point(at: along), chord = NSPoint(x: to.x - from.x, y: to.y - from.y)
                let length = max(1, hypot(chord.x, chord.y))
                var out = NSPoint(x: chord.y / length, y: -chord.x / length)
                let mid = NSPoint(x: (from.x + to.x) / 2 - r.midX, y: (from.y + to.y) / 2 - r.midY)
                if out.x * mid.x + out.y * mid.y < 0 { out = NSPoint(x: -out.x, y: -out.y) }
                let rise = 0.55 * length
                path.curve(to: to, controlPoint1: NSPoint(x: from.x + out.x * rise, y: from.y + out.y * rise),
                           controlPoint2: NSPoint(x: to.x + out.x * rise, y: to.y + out.y * rise))
                from = to
            }
            path.close()
            let edge = ellipse(r, toward, 1.0)
            let pieces = [(0.26, 4.4), (0.62, 3.1), (0.93, 2.0)].map { (t, radius) -> NSBezierPath in
                let c = NSPoint(x: edge.x + (tip.x - edge.x) * CGFloat(t), y: edge.y + (tip.y - edge.y) * CGFloat(t))
                let rr = CGFloat(radius) * k
                return NSBezierPath(ovalIn: NSRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2))
            }
            return (path, pieces, nil)
        case .flat:
            // A hard-edged panel balloon with a small pointed tail on the side that faces her.
            let corners: [(CGFloat, CGFloat)] = [(0.0, 0.72), (0.58, 1.0), (1.0, 0.70), (0.94, 0.14), (0.22, 0.0), (0.02, 0.10)]
            var points = corners.map { NSPoint(x: r.minX + $0.0 * r.width, y: r.minY + $0.1 * r.height) }
            let center = NSPoint(x: r.midX, y: r.midY), ray = NSPoint(x: tip.x - center.x, y: tip.y - center.y)
            for i in 0..<points.count {
                let a = points[i], b = points[(i + 1) % points.count]
                let edge = NSPoint(x: b.x - a.x, y: b.y - a.y), cross = ray.x * edge.y - ray.y * edge.x
                guard abs(cross) > 0.0001 else { continue }
                let t = ((a.x - center.x) * edge.y - (a.y - center.y) * edge.x) / cross
                let u = ((a.x - center.x) * ray.y - (a.y - center.y) * ray.x) / cross
                guard t > 0, u >= 0, u <= 1 else { continue }
                let length = max(1, hypot(edge.x, edge.y)), halfBase = min(6 * k, length * 0.2)
                let along = min(max(u * length, halfBase + 2), length - halfBase - 2)
                func on(_ d: CGFloat) -> NSPoint { NSPoint(x: a.x + edge.x * d / length, y: a.y + edge.y * d / length) }
                points.insert(contentsOf: [on(along - halfBase), tip, on(along + halfBase)], at: i + 1)
                break
            }
            path.move(to: points[0]); points.dropFirst().forEach { path.line(to: $0) }; path.close()
            return (path, [], nil)
        }
    }

    /// Draws one balloon into the current graphics context.
    static func draw(_ lines: [String], style: BalloonStyle, body: NSRect, tip: NSPoint, fontSize: CGFloat) {
        let (outline, pieces, accents) = shapes(style: style, body: body, tip: tip, scale: fontSize / 12)
        let ink = NSColor(white: 0.07, alpha: 1), weight = 1.7 * fontSize / 12
        let rounded = style == .speech || style == .thought
        for path in [outline] + pieces {
            path.lineJoinStyle = rounded ? .round : .miter; path.miterLimit = 6
            NSColor.white.setFill(); path.fill()
        }
        // A fainter second contour just inside the first, like a pen line gone over twice.
        if let echo = outline.copy() as? NSBezierPath {
            var transform = AffineTransform(translationByX: body.midX, byY: body.midY)
            transform.scale(x: 1 - 5 / body.width, y: 1 - 5 / body.height)
            transform.translate(x: -body.midX, y: -body.midY)
            echo.transform(using: transform); echo.lineWidth = 0.6
            NSGraphicsContext.saveGraphicsState(); outline.addClip()
            NSColor(white: 0.07, alpha: 0.32).setStroke(); echo.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
        ink.setStroke()
        for path in [outline] + pieces { path.lineWidth = weight; path.stroke() }
        if let accents { accents.lineWidth = weight * 1.25; accents.lineCapStyle = .round; accents.stroke() }
        let attributes = attributes(style == .shout ? fontSize + 1 : fontSize)
        let sizes = lines.map { ($0 as NSString).size(withAttributes: attributes) }
        let height = sizes.reduce(0) { $0 + $1.height }
        // The flat panel's upper edge slants, so its words sit a little below the middle.
        var y = body.midY + height / 2 - (style == .flat ? body.height * 0.05 : 0)
        for (line, size) in zip(lines, sizes) {
            y -= size.height
            (line as NSString).draw(at: NSPoint(x: body.midX - size.width / 2, y: y), withAttributes: attributes)
        }
    }
}

final class SpeechBalloonView: NSView {
    var lines = [String](), style = BalloonStyle.speech
    var body = NSRect.zero, tip = NSPoint.zero, fontSize: CGFloat = 12
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill(); dirtyRect.fill(using: .copy)
        guard !lines.isEmpty else { return }
        SpeechBalloonArt.draw(lines, style: style, body: body, tip: tip, fontSize: fontSize)
    }
}

/// A click-through window that floats the balloon next to the pet.
final class SpeechBalloonController {
    let panel: PetPanel
    let view = SpeechBalloonView(frame: .zero)
    private(set) var layout: SpeechBalloonLayout?
    private var shown: (String, BalloonStyle, NSRect, NSRect?)?
    init() {
        panel = PetPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "灵梦对话框"
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
        panel.level = .floating; panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = true
        panel.contentView = view
    }
    /// Shows `text`, or hides the balloon when it is empty.
    func update(text: String, style: BalloonStyle, pet: NSRect, petSize: CGFloat, screen: NSRect, avoid: NSRect?) {
        guard !text.isEmpty else {
            if shown != nil { shown = nil; layout = nil; panel.orderOut(nil) }
            return
        }
        if let shown, shown.0 == text, shown.1 == style, shown.2 == pet, shown.3 == avoid { return }
        let lines = BalloonStyle.wrap(text), size = SpeechBalloonArt.fontSize(petWidth: petSize)
        let placed = SpeechBalloonLayout(body: SpeechBalloonArt.bodySize(lines, style: style, fontSize: size),
                                         pet: pet, screen: screen, avoid: avoid)
        layout = placed; shown = (text, style, pet, avoid)
        view.lines = lines; view.style = style; view.fontSize = size
        view.body = placed.body.offsetBy(dx: -placed.frame.minX, dy: -placed.frame.minY)
        view.tip = NSPoint(x: placed.tip.x - placed.frame.minX, y: placed.tip.y - placed.frame.minY)
        panel.setFrame(placed.frame, display: false)
        view.needsDisplay = true
        panel.orderFrontRegardless()
    }
}
