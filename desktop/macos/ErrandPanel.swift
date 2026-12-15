import AppKit
import ApplicationServices

// 「帮我办事」beside her: a small writing panel drawn like her speech balloons (white, inked outline,
// a tail toward her). Presentation and wiring only; what may be done to Skydive is decided in Errand.swift.

/// Where the panel sits: beside her, never over her, the task-status card or Skydive's own window.
struct ErrandLayout {
    /// Which side of her the panel is on; its tail is on the opposite edge, pointing back at her.
    enum Side: String { case left, right }
    static let size = NSSize(width: 340, height: 250)
    let frame: NSRect
    let side: Side
    /// Height of the tail's tip inside the panel.
    let tipY: CGFloat

    init(pet: NSRect, screen: NSRect, avoid: [NSRect]) {
        let size = Self.size, gap: CGFloat = 2
        let roomRight = screen.maxX - pet.maxX, roomLeft = pet.minX - screen.minX
        var side: Side = roomRight >= roomLeft ? .right : .left
        if side == .right && roomRight < size.width + gap && roomLeft >= size.width + gap { side = .left }
        if side == .left && roomLeft < size.width + gap && roomRight >= size.width + gap { side = .right }
        var x = side == .right ? pet.maxX + gap : pet.minX - gap - size.width
        x = min(max(x, screen.minX), screen.maxX - size.width)
        func clamp(_ y: CGFloat) -> CGFloat { min(max(y, screen.minY + 4), screen.maxY - size.height - 4) }
        var y = clamp(pet.midY - size.height / 2)
        // Step out of the way of anything that must stay reachable, toward whichever side keeps it nearer to her.
        for _ in 0..<4 {
            let here = NSRect(x: x, y: y, width: size.width, height: size.height)
            guard let hit = avoid.first(where: { $0.intersects(here) }) else { break }
            let below = hit.minY - size.height - 6, above = hit.maxY + 6
            let options = [below, above].filter { $0 >= screen.minY + 4 && $0 <= screen.maxY - size.height - 4 }
            guard let next = options.min(by: { abs($0 - y) < abs($1 - y) }) else { break }
            y = next
        }
        frame = NSRect(x: x, y: y, width: size.width, height: size.height)
        self.side = side
        tipY = min(max(pet.midY + 0.12 * pet.height - y, 34), size.height - 34)
    }
}

final class ErrandWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// The balloon body. Its outline is the one pen line the speech balloons use.
final class ErrandCard: NSView {
    var side = ErrandLayout.Side.right { didSet { needsDisplay = true } }
    var tipY: CGFloat = 120 { didSet { needsDisplay = true } }
    /// The rounded box the words are written in, drawn here so it shares the ink.
    var fieldRect = NSRect.zero { didSet { needsDisplay = true } }
    static let tail: CGFloat = 14, margin: CGFloat = 6
    static let ink = NSColor(white: 0.07, alpha: 1)
    override var isOpaque: Bool { false }
    var body: NSRect {
        NSRect(x: side == .right ? Self.tail : Self.margin, y: Self.margin,
               width: bounds.width - Self.tail - Self.margin, height: bounds.height - 2 * Self.margin)
    }
    func outline() -> NSBezierPath {
        let r = body, radius: CGFloat = 16, half: CGFloat = 8
        let ty = min(max(tipY, r.minY + radius + half + 2), r.maxY - radius - half - 2)
        let path = NSBezierPath()
        path.move(to: NSPoint(x: r.minX + radius, y: r.minY))
        path.line(to: NSPoint(x: r.maxX - radius, y: r.minY))
        path.appendArc(withCenter: NSPoint(x: r.maxX - radius, y: r.minY + radius), radius: radius, startAngle: 270, endAngle: 360)
        if side == .left {
            path.line(to: NSPoint(x: r.maxX, y: ty - half)); path.line(to: NSPoint(x: bounds.maxX - 1, y: ty + 3))
            path.line(to: NSPoint(x: r.maxX, y: ty + half))
        }
        path.line(to: NSPoint(x: r.maxX, y: r.maxY - radius))
        path.appendArc(withCenter: NSPoint(x: r.maxX - radius, y: r.maxY - radius), radius: radius, startAngle: 0, endAngle: 90)
        path.line(to: NSPoint(x: r.minX + radius, y: r.maxY))
        path.appendArc(withCenter: NSPoint(x: r.minX + radius, y: r.maxY - radius), radius: radius, startAngle: 90, endAngle: 180)
        if side == .right {
            path.line(to: NSPoint(x: r.minX, y: ty + half)); path.line(to: NSPoint(x: 1, y: ty + 3))
            path.line(to: NSPoint(x: r.minX, y: ty - half))
        }
        path.line(to: NSPoint(x: r.minX, y: r.minY + radius))
        path.appendArc(withCenter: NSPoint(x: r.minX + radius, y: r.minY + radius), radius: radius, startAngle: 180, endAngle: 270)
        path.close()
        return path
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill(); dirtyRect.fill(using: .copy)
        let path = outline(), r = body
        path.lineJoinStyle = .round
        NSColor.white.setFill(); path.fill()
        // The fainter second contour of her balloons.
        if let echo = path.copy() as? NSBezierPath {
            var transform = AffineTransform(translationByX: r.midX, byY: r.midY)
            transform.scale(x: 1 - 6 / r.width, y: 1 - 6 / r.height)
            transform.translate(x: -r.midX, y: -r.midY)
            echo.transform(using: transform); echo.lineWidth = 0.6
            NSGraphicsContext.saveGraphicsState(); path.addClip()
            NSColor(white: 0.07, alpha: 0.28).setStroke(); echo.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
        Self.ink.setStroke(); path.lineWidth = 1.8; path.stroke()
        if !fieldRect.isEmpty {
            let box = NSBezierPath(roundedRect: fieldRect.insetBy(dx: -4, dy: -3), xRadius: 9, yRadius: 9)
            NSColor(white: 0.965, alpha: 1).setFill(); box.fill()
            NSColor(white: 0.07, alpha: 0.55).setStroke(); box.lineWidth = 1.1; box.stroke()
        }
    }
    // The panel can be dragged nowhere: it follows her.
    override var mouseDownCanMoveWindow: Bool { false }
}

final class InkButton: NSButton {
    var primary = false { didSet { needsDisplay = true } }
    var link = false
    /// The small cross that puts the panel away.
    var cross = false
    override var isOpaque: Bool { false }
    override var intrinsicContentSize: NSSize {
        let width = (title as NSString).size(withAttributes: [.font: labelFont]).width
        return NSSize(width: ceil(width) + (link ? 4 : 24), height: link ? 18 : 28)
    }
    private var labelFont: NSFont { link ? .systemFont(ofSize: 11) : SpeechBalloonArt.font(size: 12.5) }
    override func draw(_ dirtyRect: NSRect) {
        let fade: CGFloat = isEnabled ? 1 : 0.34
        var color = ErrandCard.ink.withAlphaComponent(fade)
        if link {
            color = NSColor(calibratedRed: 0.62, green: 0.10, blue: 0.10, alpha: fade)
        } else {
            let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 9, yRadius: 9)
            if primary {
                ErrandCard.ink.withAlphaComponent(isHighlighted ? 0.72 : fade).setFill(); shape.fill()
                color = .white
            } else {
                NSColor(white: isHighlighted ? 0.90 : 1, alpha: 1).setFill(); shape.fill()
                color.setStroke(); shape.lineWidth = 1.3; shape.stroke()
            }
        }
        var attributes: [NSAttributedString.Key: Any] = [.font: labelFont, .foregroundColor: color]
        if cross {
            attributes = [.font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor(white: isHighlighted ? 0.1 : 0.45, alpha: 1)]
        } else if link { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        let size = (title as NSString).size(withAttributes: attributes)
        (title as NSString).draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2 + (isFlipped ? 0 : 0.5)),
                                 withAttributes: attributes)
    }
    override func resetCursorRects() { if isEnabled { addCursorRect(bounds, cursor: .pointingHand) } }
}

final class ErrandTextView: NSTextView {
    var placeholder = ""
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !hasMarkedText() else { return }
        let origin = NSPoint(x: textContainerOrigin.x + (textContainer?.lineFragmentPadding ?? 5), y: textContainerOrigin.y)
        (placeholder as NSString).draw(at: origin, withAttributes: [.font: font ?? .systemFont(ofSize: 13),
                                                                    .foregroundColor: NSColor(white: 0.60, alpha: 1)])
    }
    override func didChangeText() { super.didChangeText(); needsDisplay = true }
}

final class ErrandController: NSObject, NSTextViewDelegate {
    weak var owner: PetApp?
    var door: SkydiveDoor
    let preferences: UserDefaults
    let window: ErrandWindow
    let card = ErrandCard(frame: NSRect(origin: .zero, size: ErrandLayout.size))
    let titleLabel = NSTextField(labelWithString: "")
    let detailLabel = NSTextField(wrappingLabelWithString: "")
    let scroll = NSScrollView()
    let textView: ErrandTextView
    let leading = InkButton(), copyButton = InkButton(), primary = InkButton(), closeButton = InkButton(), settingsButton = InkButton()
    private(set) var phase = ErrandPhase.idle
    private(set) var layout: ErrandLayout?
    private var watch = ErrandWatch()
    private(set) var placedText = ""
    /// A one-off line that replaces the small print until the phase changes.
    private(set) var note: String?
    private let queue = DispatchQueue(label: "reimu.errand.skydive", qos: .userInitiated)
    private var ticket = 0, looking = false
    private var settledAt: Double?
    /// Skydive's own window, when it has been seen; the panel keeps clear of it.
    private(set) var launcher: NSRect?
    /// The only way anything reaches the pasteboard, and only from the 复制指令 button.
    var copyOut: (String) -> Void = {
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString($0, forType: .string)
    }
    /// Self-tests run the door on the calling thread and never take the keyboard.
    var inline = false
    private var firstTime: Bool

    var text: String { textView.string.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isOpen: Bool { window.isVisible }
    /// What she says over her head for this errand; nil when it has nothing to say.
    var notice: String? {
        if phase == .composing && !isOpen { return nil }
        return ErrandWords.line(phase)
    }

    init(owner: PetApp, door: SkydiveDoor, preferences: UserDefaults) {
        self.owner = owner; self.door = door; self.preferences = preferences
        firstTime = !preferences.bool(forKey: "errandUsed")
        window = ErrandWindow(contentRect: NSRect(origin: .zero, size: ErrandLayout.size),
                              styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        textView = ErrandTextView(frame: NSRect(x: 0, y: 0, width: 280, height: 54))
        super.init()
        window.title = "帮我办事 · 灵梦"
        window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = false
        window.level = .floating; window.hidesOnDeactivate = false; window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // Her balloons are ink on white in both appearances; so is this one.
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = card
        card.setAccessibilityLabel("帮我办事")

        titleLabel.font = SpeechBalloonArt.font(size: 15); titleLabel.textColor = ErrandCard.ink
        detailLabel.font = .systemFont(ofSize: 11); detailLabel.textColor = NSColor(white: 0.30, alpha: 1)
        detailLabel.maximumNumberOfLines = 5; detailLabel.isSelectable = false
        textView.placeholder = ErrandWords.placeholder
        textView.font = .systemFont(ofSize: 13); textView.textColor = ErrandCard.ink
        textView.insertionPointColor = ErrandCard.ink
        textView.drawsBackground = false; textView.isRichText = false; textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false; textView.isAutomaticDashSubstitutionEnabled = false
        textView.isVerticallyResizable = true; textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainerInset = NSSize(width: 0, height: 2)
        textView.delegate = self
        textView.setAccessibilityLabel("要办的事")
        scroll.documentView = textView; scroll.drawsBackground = false; scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.scrollerStyle = .overlay

        for (button, action) in [(leading, #selector(leadingAction)), (copyButton, #selector(copyAction)),
                                 (primary, #selector(primaryAction)), (closeButton, #selector(closeAction)),
                                 (settingsButton, #selector(settingsAction))] {
            button.title = ""; button.isBordered = false; button.setButtonType(.momentaryChange)
            button.target = self; button.action = action
        }
        primary.primary = true
        copyButton.title = "复制指令"
        copyButton.toolTip = "把这句话放进剪贴板，由你自己粘贴。只有点这里才会动剪贴板。"
        closeButton.title = "×"; closeButton.link = true; closeButton.cross = true
        closeButton.toolTip = "收起面板（不会停止任务，也不会丢掉这句话）"
        closeButton.setAccessibilityLabel("收起面板")
        settingsButton.title = "辅助功能设置…"; settingsButton.link = true
        settingsButton.toolTip = "打开系统设置的「隐私与安全性 › 辅助功能」，由你决定是否允许灵梦桌宠读写 Skydive 的输入框"
        for view in [titleLabel, scroll, detailLabel, settingsButton, leading, copyButton, primary, closeButton] as [NSView] {
            card.addSubview(view)
        }
        if let kept = preferences.string(forKey: "errandDraft"), !kept.isEmpty { textView.string = kept }
        render()
    }

    // MARK: Layout

    func place() {
        guard let owner, let pet = owner.panel?.frame else { return }
        var avoid = [NSRect]()
        if let bubble = owner.statusBubble?.panel.frame, bubble.width > 0 { avoid.append(bubble) }
        if let launcher { avoid.append(launcher.insetBy(dx: -6, dy: -6)) }
        let placed = ErrandLayout(pet: pet, screen: owner.visibleScreen(for: pet), avoid: avoid)
        layout = placed
        card.side = placed.side; card.tipY = placed.tipY
        if window.frame != placed.frame { window.setFrame(placed.frame, display: true) }
        arrange()
    }
    private func arrange() {
        let body = card.body.insetBy(dx: 14, dy: 12)
        var top = body.maxY
        titleLabel.frame = NSRect(x: body.minX, y: top - 22, width: body.width - 24, height: 22)
        closeButton.frame = NSRect(x: body.maxX - 18, y: top - 20, width: 18, height: 18)
        top -= 22 + 9
        scroll.frame = NSRect(x: body.minX + 2, y: top - 54, width: body.width - 4, height: 54)
        card.fieldRect = scroll.frame
        top -= 54 + 10
        let buttonY = body.minY
        let linkY = buttonY + 28 + 5
        settingsButton.frame = NSRect(x: body.minX, y: linkY, width: settingsButton.intrinsicContentSize.width, height: 18)
        let detailBottom = settingsButton.isHidden ? buttonY + 28 + 6 : linkY + 18 + 2
        detailLabel.frame = NSRect(x: body.minX, y: detailBottom, width: body.width, height: max(0, top - detailBottom))
        var x = body.maxX
        for button in [primary, copyButton] where !button.isHidden {
            let width = button.intrinsicContentSize.width
            x -= width; button.frame = NSRect(x: x, y: buttonY, width: width, height: 28); x -= 8
        }
        leading.frame = NSRect(x: body.minX, y: buttonY, width: leading.intrinsicContentSize.width, height: 28)
        card.needsDisplay = true
    }

    private func render() {
        let buttons = ErrandWords.buttons(phase, hasText: !text.isEmpty)
        titleLabel.stringValue = ErrandWords.title(phase)
        detailLabel.stringValue = note ?? ErrandWords.detail(phase, firstTime: firstTime)
        leading.title = buttons.leading
        leading.toolTip = buttons.leading == "取消" ? "不办了：清掉这句话并收起面板" :
            (buttons.leading == "撤回草稿" ? "只有 Skydive 输入框里还是我递的那句话时才清掉它；不会发送" : "收起面板（不会停止任务）")
        copyButton.isHidden = !buttons.copy
        primary.title = buttons.primary; primary.isEnabled = buttons.primaryEnabled
        primary.toolTip = buttons.primary == "交给灵梦" ? "把这句话写进 Skydive 的输入框。不会替你发送。" :
            (buttons.primary == "去 Skydive" ? "把 Skydive 的输入框叫到前面，由你按回车" : nil)
        if case .manual(.noPermission, _, _) = phase { settingsButton.isHidden = false } else { settingsButton.isHidden = true }
        textView.isEditable = phase.editable
        textView.textColor = phase.editable ? ErrandCard.ink : NSColor(white: 0.38, alpha: 1)
        for button in [leading, copyButton, primary, settingsButton, closeButton] {
            button.invalidateIntrinsicContentSize(); button.needsDisplay = true
            window.invalidateCursorRects(for: button)
        }
        arrange()
    }

    // MARK: Phases

    private func set(_ next: ErrandPhase, note: String? = nil) {
        let old = phase
        phase = next; self.note = note
        settledAt = next.settled ? (owner?.now ?? 0) : nil
        render()
        if old != next { owner?.errandChanged(from: old, to: next) }
    }
    private func run(_ work: @escaping () -> Void) { if inline { work() } else { queue.async(execute: work) } }
    private func onMain(_ work: @escaping () -> Void) {
        if inline { work() } else { RunLoop.main.perform(inModes: [.common], block: work) }
    }

    func open() {
        let was = phase
        if phase == .idle { phase = .composing; note = nil }
        place(); render()
        if inline { window.orderFrontRegardless() } else {
            // A non-activating panel: it takes the keyboard without pulling the pet's app in front of the user's.
            window.makeKeyAndOrderFront(nil)
            if phase.editable { window.makeFirstResponder(textView) }
        }
        // Reopening the panel changes no phase; it only brings her words for it back.
        owner?.errandChanged(from: was == .idle ? .idle : phase, to: phase)
    }
    /// Puts the panel away. Never stops a task, never touches Skydive, keeps the words.
    func close() {
        let wasRunning = phase == .running || phase == .leaving
        window.orderOut(nil)
        if phase == .composing || phase.settled { set(.idle) } else { owner?.errandChanged(from: phase, to: phase) }
        if wasRunning { owner?.errandSay(ErrandWords.closedWhileRunning) }
    }

    func handOff() {
        let words = text
        guard !words.isEmpty, phase.editable else { return }
        if firstTime { firstTime = false; preferences.set(true, forKey: "errandUsed") }
        placedText = words
        ticket += 1
        let mine = ticket, door = self.door
        set(.handing)
        run { [weak self] in
            let outcome = Handoff.run(words, door: door) { [weak self] in self?.ticket != mine }
            let seen = (door as? SkydiveAX)?.launcherFrame()
            self?.onMain {
                guard let self else { return }
                guard self.ticket == mine else {
                    // Cancelled while it was on its way: take back only what was just put there.
                    if outcome == .placed { self.run { _ = door.erase(expecting: words) } }
                    return
                }
                if let seen { self.launcher = seen; self.place() }
                self.owner?.log("errand", ["event": "handoff", "outcome": outcome.name, "chars": String(words.count)])
                switch outcome {
                case .placed: self.watch = ErrandWatch(placed: words); self.set(.awaitingConfirm(edited: false))
                case .blocked(let why): self.set(.blocked(why))
                case .manual(let why, let summoned): self.set(.manual(why, summoned: summoned, copied: false))
                }
            }
        }
    }

    /// Takes her own draft back out of Skydive's field, only while that field still holds exactly it.
    func retract() {
        guard case .awaitingConfirm = phase else { return }
        let words = placedText, door = self.door
        ticket += 1
        let mine = ticket
        run { [weak self] in
            let erased = door.erase(expecting: words)
            self?.onMain {
                guard let self, self.ticket == mine else { return }
                self.owner?.log("errand", ["event": "retract", "erased": String(erased)])
                if erased { self.set(.composing, note: "已从 Skydive 的输入框撤回，没有发送。改好了可以再交给我。") }
                else { self.note = "那边的字已经不是我递的那句（或者已经不在了），我没有动它。"; self.render() }
            }
        }
    }

    /// Once a second from the pet's timer. Skydive is looked at only while a placed draft is being followed.
    func tick(now: Double) {
        if phase.watched && !looking {
            looking = true
            let mine = ticket, door = self.door
            run { [weak self] in
                let sight = door.look()
                let seen = (door as? SkydiveAX)?.launcherFrame()
                self?.onMain {
                    guard let self else { return }
                    self.looking = false
                    guard self.ticket == mine, self.phase.watched else { return }
                    if let seen, seen != self.launcher { self.launcher = seen; if self.isOpen { self.place() } }
                    self.watch.see(sight)
                    if self.watch.phase != self.phase { self.set(self.watch.phase) }
                }
            }
        }
        // A settled notice with the panel away is put down after two minutes; it was never a result anyway.
        if let settledAt, !isOpen, now - settledAt > 120 { set(.idle) }
    }

    // MARK: Buttons and keys

    @objc func primaryAction() {
        switch phase {
        case .idle, .composing, .blocked, .manual: handOff()
        case .awaitingConfirm: let door = self.door; run { door.focus() }
        case .stopped, .unclear:
            textView.string = ""; preferences.removeObject(forKey: "errandDraft")
            set(.composing)
            if !inline { window.makeKeyAndOrderFront(nil); window.makeFirstResponder(textView) }
        case .handing, .leaving, .running: break
        }
    }
    @objc func leadingAction() {
        switch phase {
        case .awaitingConfirm: retract()
        case .leaving, .running, .stopped, .unclear: close()
        case .idle, .composing, .handing, .blocked, .manual:
            // 取消: this errand is off. An attempt still on its way is ignored and, if it lands, taken back.
            ticket += 1
            textView.string = ""; preferences.removeObject(forKey: "errandDraft")
            owner?.log("errand", ["event": "cancel", "phase": phase.name])
            window.orderOut(nil)
            set(.idle)
        }
    }
    @objc func closeAction() { close() }
    @objc func copyAction() {
        let words = phase.editable ? text : placedText
        guard !words.isEmpty else { return }
        copyOut(words)
        owner?.log("errand", ["event": "copy", "chars": String(words.count)])
        if case .manual(let why, let summoned, _) = phase { set(.manual(why, summoned: summoned, copied: true)) }
        else { note = "已复制到剪贴板。"; render() }
    }
    @objc func settingsAction() {
        // The system's own request sheet; turning the switch on stays with the user.
        let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(prompt)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        owner?.log("errand", ["event": "open_accessibility_settings"])
    }
    func textDidChange(_ notification: Notification) {
        let words = textView.string
        if words.isEmpty { preferences.removeObject(forKey: "errandDraft") } else { preferences.set(words, forKey: "errandDraft") }
        if note != nil { note = nil }
        render()
    }
    func textView(_ view: NSTextView, doCommandBy selector: Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)) {
            if NSApp.currentEvent?.modifierFlags.contains(.shift) == true { view.insertNewlineIgnoringFieldEditor(nil); return true }
            if primary.isEnabled { primaryAction() }
            return true
        }
        if selector == #selector(NSResponder.cancelOperation(_:)) { close(); return true }
        return false
    }
}

extension PetApp {
    func errandController() -> ErrandController {
        if let errand { return errand }
        let made = ErrandController(owner: self, door: SkydiveAX(), preferences: preferences)
        errand = made
        return made
    }
    @objc func showErrand() {
        let controller = errandController()
        controller.open()
        log("errand", ["event": "panel", "phase": controller.phase.name])
    }
    /// Her side of an errand: the balloon, the waiting pose, and one raise of the gohei when Skydive starts.
    /// Observed work is untouched: an errand is never counted as a task, and no task as an errand.
    func errandChanged(from old: ErrandPhase, to next: ErrandPhase) {
        behavior.errandWaiting = next.waitsForUser
        syncDotNotice()
        if old != next {
            if next == .running, let line = ErrandWords.line(.running) { behavior.alert(line, level: 1, now: now, source: "errand") }
            log("errand", ["event": "phase", "from": old.name, "to": next.name])
        }
        positionBalloon(); syncPlayback()
    }
    func errandSay(_ line: String) { behavior.alert(line, level: 0, now: now, source: "errand"); syncPlayback() }
    /// Launch: one short hint the first time, and `--open-errand` opens the empty panel.
    func errandLaunch() {
        let open = CommandLine.arguments.contains("--open-errand") || option("--errand-live-check") != nil
        // One short line after her greeting, until 「帮我办事」 has been used once. An open panel says it itself.
        if !preferences.bool(forKey: "errandUsed") && !open {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                guard let self, self.errand?.isOpen != true else { return }
                self.errandSay(ErrandWords.firstHint)
            }
        }
        if CommandLine.arguments.contains("--open-errand") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.showErrand() } }
        log("errand", ["event": "launch", "accessibility": String(SkydiveAX.trusted)])
        if let path = option("--errand-live-check") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.errandLiveCheck(report: path) }
        }
    }

    /// `--errand-live-check REPORT.json`: one real handoff of a harmless sentence through the real panel and the real
    /// door, on this Mac, then her own draft is taken back. Nothing is sent and nobody else's text is touched: the
    /// handoff itself refuses a field that is not empty. The report holds lengths and states, never any text.
    func errandLiveCheck(report path: String) {
        let controller = errandController(), words = "灵梦预览试填，马上撤回"
        var report: [String: Any] = ["bundle": appID, "pid": Int(ProcessInfo.processInfo.processIdentifier),
                                     "accessibility": SkydiveAX.trusted, "before": SkydiveAX.report()]
        func rect(_ r: NSRect) -> String { NSStringFromRect(r) }
        func finish() {
            report["final_phase"] = controller.phase.name
            controller.leadingAction()
            if controller.phase != .idle { controller.leadingAction() }
            report["after_cancel_phase"] = controller.phase.name
            report["end"] = SkydiveAX.report()
            try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: path))
            if CommandLine.arguments.contains("--errand-live-quit") { NSApp.terminate(nil) }
        }
        showErrand()
        report["menu_has_errand"] = makeMenu().items.contains { $0.action == #selector(showErrand) && $0.isEnabled }
        report["menu_bar_has_errand"] = status.menu.map { menuNeedsUpdate($0); return $0.items.contains { $0.action == #selector(showErrand) } } ?? false
        report["panel_is_key"] = controller.window.isKeyWindow
        report["first_responder_is_field"] = controller.window.firstResponder === controller.textView
        report["pet_app_is_active"] = NSApp.isActive
        // Through the same path as the keyboard: the text system's insert, then its Return command.
        controller.textView.insertText(words, replacementRange: NSRange(location: NSNotFound, length: 0))
        report["first_time_small_print"] = controller.detailLabel.stringValue.hasPrefix("第一次用")
        report["panel"] = rect(controller.window.frame); report["pet"] = rect(panel.frame)
        report["status_card"] = rect(statusBubble.panel.frame); report["screen"] = rect(visibleScreen(for: panel.frame))
        report["panel_clear_of_pet_and_card"] = !controller.window.frame.intersects(panel.frame) && !controller.window.frame.intersects(statusBubble.panel.frame)
        controller.textView.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        let started = now
        Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            guard controller.phase != .handing || self.now - started > 25 else { return }
            timer.invalidate()
            report["handoff_seconds"] = ((self.now - started) * 100).rounded() / 100
            report["phase_after_handoff"] = controller.phase.name
            report["after_handoff"] = SkydiveAX.report()
            report["frontmost_after_handoff"] = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
            report["balloon"] = self.reactionCaption; report["node"] = self.behaviorNode
            guard case .awaitingConfirm = controller.phase else { finish(); return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                // Three one-second looks later the untouched draft must still simply be waiting.
                report["phase_after_three_looks"] = controller.phase.name
                report["panel_after_handoff"] = rect(controller.window.frame)
                report["launcher"] = controller.launcher.map(rect) ?? "unknown"
                report["panel_clear_of_skydive"] = controller.launcher.map { !$0.intersects(controller.window.frame) } ?? false
                report["balloon_waiting"] = self.reactionCaption; report["node_waiting"] = self.behaviorNode
                controller.retract()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    report["phase_after_retract"] = controller.phase.name
                    report["after_retract"] = SkydiveAX.report()
                    finish()
                }
            }
        }
    }
}

extension PetApp {
    /// Native self-test: the real panel and the real pet wiring against a scripted Skydive.
    /// Nothing here reaches the real Skydive, the pasteboard or the observed work.
    func testErrand() throws {
        let oldErrand = errand, oldStatus = workStatus
        let suite = "local.reimu.errand.selftest.\(UUID().uuidString)"
        let scratch = UserDefaults(suiteName: suite)!
        defer {
            errand?.window.orderOut(nil); errand = oldErrand
            behavior.errandWaiting = false; syncDotNotice()
            scratch.removePersistentDomain(forName: suite)
        }
        let door = ScriptedDoor.ready()
        let controller = ErrandController(owner: self, door: door, preferences: scratch)
        controller.inline = true
        var copied = [String]()
        controller.copyOut = { copied.append($0) }
        errand = controller
        try require(makeMenu().items.contains { $0.action == #selector(showErrand) } == (errandEnabled && !qa), "菜单入口条件不对")

        // 等你吩咐: beside her, on screen, clear of her and of the status card.
        controller.open()
        let screen = visibleScreen(for: panel.frame)
        guard let layout = controller.layout else { throw AssetFailure(message: "办事面板没有布局") }
        try require(controller.isOpen && controller.phase == .composing && behavior.standingNotice == ErrandWords.line(.composing),
                    "打开面板后应等你吩咐")
        try require(screen.contains(layout.frame) && !layout.frame.intersects(panel.frame) &&
                    !layout.frame.intersects(statusBubble.panel.frame), "办事面板挡住了灵梦或状态框")
        try require(!controller.primary.isEnabled && door.calls.isEmpty && copied.isEmpty, "空面板不应有任何动作")
        // Geometry on its own: both sides, a Skydive window in the way, a pet in each corner.
        let area = NSRect(x: 0, y: 0, width: 1440, height: 900)
        for pet in [NSRect(x: 1256, y: 12, width: 160, height: 160), NSRect(x: 12, y: 700, width: 240, height: 240).intersection(area),
                    NSRect(x: 640, y: 330, width: 160, height: 160), NSRect(x: 1200, y: 730, width: 160, height: 160)] {
            let launcher = NSRect(x: 466, y: 779, width: 509, height: 116)
            let card = NSRect(x: pet.midX - 104, y: pet.minY - 104, width: 208, height: 96)
            let placed = ErrandLayout(pet: pet, screen: area, avoid: [card, launcher])
            try require(area.contains(placed.frame) && !placed.frame.intersects(pet) && !placed.frame.intersects(launcher) &&
                        !placed.frame.intersects(card), "办事面板布局越界或遮挡")
            try require((placed.side == .right) == (placed.frame.minX >= pet.maxX), "气泡尾巴没有朝向灵梦")
        }

        // 文字交接 → 等你确认: the words are in the scripted field, she waits chin in hands, nothing else changed.
        controller.textView.string = ErrandWords.example; controller.textDidChange(Notification(name: NSText.didChangeNotification))
        try require(controller.primary.isEnabled && scratch.string(forKey: "errandDraft") == ErrandWords.example, "草稿应留存以防异常退出")
        controller.primaryAction()
        try require(controller.phase == .awaitingConfirm(edited: false) && door.sight.draft == ErrandWords.example &&
                    behavior.errandWaiting && behavior.standingNotice == ErrandWords.line(.awaitingConfirm(edited: false)) &&
                    !controller.textView.isEditable, "交接后应等你确认")
        try require(workStatus == oldStatus && copied.isEmpty, "办事不得改动观察到的任务或剪贴板")
        if slouchAvailable {
            behavior.setBase("idle", now: now)
            let waiting = behavior.presentation(now: now + 30, waitSlouchAllowed: true)
            try require(waiting.artwork == .slouch && waiting.node == "errand_waiting", "等你确认时应托腮")
        }
        // 撤回: only her own words.
        door.sight.draft = "用户改过的话"; controller.leadingAction()
        try require(controller.phase.watched && door.sight.draft == "用户改过的话" && controller.note != nil, "改过的草稿不能被撤回")
        door.sight.draft = ErrandWords.example; controller.leadingAction()
        try require(controller.phase == .composing && door.sight.draft == "" && !behavior.errandWaiting, "撤回后应回到等你吩咐")
        // 正在办事 → 停下: only on what the door reports.
        controller.primaryAction()
        door.sight.stoppable = true   // as measured: Skydive opens its session as soon as a draft is in front
        for _ in 0..<20 { controller.tick(now: now) }
        try require(controller.phase == .awaitingConfirm(edited: false), "草稿还在就只是等，会话开着也不算办事")
        door.sight.draft = ""; controller.tick(now: now)
        try require(controller.phase == .leaving && !behavior.errandWaiting, "草稿刚离开时不能就说在办事")
        for _ in 1..<ErrandWatch.takenUpAfter { controller.tick(now: now) }
        try require(controller.phase == .running && !behavior.errandWaiting && !controller.primary.isEnabled &&
                    controller.leading.title == "收起", "会话在草稿离开后一直开着才算接手，且面板不提供停止")
        controller.close()
        try require(!controller.isOpen && controller.phase == .running && door.sight.stoppable, "收起面板不能停止任务")
        door.sight.stoppable = false; controller.tick(now: now); controller.tick(now: now)
        try require(controller.phase == .stopped && behavior.standingNotice == ErrandWords.line(.stopped), "应显示停下并提示去看结果")
        controller.tick(now: now + 121)
        try require(controller.phase == .idle && behavior.standingNotice == nil, "收起的结束提示应自己放下")

        // 已有草稿、语音、忙碌: the words stay in the panel, the field is not touched, retry and copy are offered.
        controller.open(); controller.textView.string = ErrandWords.example
        for (block, arrange) in [(HandoffBlock.draft, { door.sight.draft = "写了一半" }), (.voice, { door.sight.draft = ""; door.sight.voice = true }),
                                 (.busy, { door.sight.voice = false; door.sight.stoppable = true })] as [(HandoffBlock, () -> Void)] {
            door.sight.stoppable = false
            arrange(); let before = door.sight.draft, writes = door.calls.filter { $0 == "write" }.count
            controller.primaryAction()
            try require(controller.phase == .blocked(block) && door.sight.draft == before && controller.text == ErrandWords.example &&
                        door.calls.filter { $0 == "write" }.count == writes && controller.primary.title == "重试" && !controller.copyButton.isHidden,
                        "被挡住时不能动 Skydive：" + block.rawValue)
        }
        door.sight.stoppable = false
        // 权限缺失 → 手动交接: nothing copied until asked.
        door.sight.trusted = false
        controller.primaryAction()
        try require(controller.phase == .manual(.noPermission, summoned: true, copied: false) && !controller.settingsButton.isHidden &&
                    copied.isEmpty && behavior.errandWaiting, "缺权限时应给出手动交接")
        controller.copyAction()
        try require(copied == [ErrandWords.example] && controller.phase == .manual(.noPermission, summoned: true, copied: true),
                    "只有点复制指令才动剪贴板")
        // 取消: the words and the errand are gone, Skydive untouched.
        let calls = door.calls.count
        controller.leadingAction()
        try require(!controller.isOpen && controller.phase == .idle && controller.text.isEmpty && door.calls.count == calls &&
                    scratch.string(forKey: "errandDraft") == nil && behavior.standingNotice == nil, "取消应清掉这句话并收起")
        try require(workStatus == oldStatus, "办事不得改动观察到的任务")

        if let path = option("--qa-report") {
            // Review images of the real panel in four phases.
            door.sight = ScriptedDoor.ready().sight
            let shots: [(String, () -> Void)] = [
                ("errand-empty", { controller.open() }),
                ("errand-awaiting", { controller.textView.string = ErrandWords.example; controller.primaryAction() }),
                ("errand-running", { door.sight.draft = ""; door.sight.stoppable = true
                    for _ in 0..<ErrandWatch.takenUpAfter { controller.tick(now: self.now) } }),
                ("errand-stopped", { door.sight.stoppable = false; controller.tick(now: self.now); controller.tick(now: self.now) }),
                ("errand-no-permission", { controller.primaryAction(); door.sight = ScriptedDoor.ready().sight; door.sight.trusted = false
                    controller.textView.string = ErrandWords.example; controller.primaryAction() }),
                ("errand-draft-present", { door.sight = ScriptedDoor.ready().sight; door.sight.composer = true; door.sight.draft = "写了一半"
                    controller.primaryAction() })]
            for (name, arrange) in shots {
                arrange()
                controller.card.layoutSubtreeIfNeeded(); controller.card.display()
                guard let rep = controller.card.bitmapImageRepForCachingDisplay(in: controller.card.bounds) else { continue }
                controller.card.cacheDisplay(in: controller.card.bounds, to: rep)
                let file = URL(fileURLWithPath: path).deletingLastPathComponent().appendingPathComponent(name + ".png")
                try rep.representation(using: .png, properties: [:])?.write(to: file)
            }
            controller.leadingAction()
        }
    }
}
