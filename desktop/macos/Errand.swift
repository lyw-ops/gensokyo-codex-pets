import Foundation

// 「帮我办事」: the rules for handing one instruction to Skydive. Pure logic, no AppKit and no
// accessibility calls, so every branch runs offline against a scripted door (test_errand.swift).
//
// The boundaries, all enforced here:
//  - Her part ends when the words are in Skydive's own input field. Sending stays with the user.
//  - A field that already holds text, a voice session or a running task is never touched.
//  - Nothing is claimed that was not observed. A visible window, a live process or elapsed time
//    never counts as a task having succeeded.

/// What can be seen of Skydive at one moment. Each field is an observation, not a guess.
struct SkydiveSight: Equatable {
    /// The app bundle exists on this Mac (or the app is running).
    var installed = true
    var running = false
    /// This process may use the accessibility API. Without it only `installed` and `running` are known.
    var trusted = false
    /// The Session menu was found with the items the rules below rely on.
    var menuReadable = false
    /// The Session menu does not offer "Start Voice": a voice session is on, or its state is unknown.
    var voice = false
    /// Session ▸ Stop Skydive is enabled: Skydive has a session open. Measured on this Mac: that is already so
    /// while Skydive is in front with a draft in its field, and for about five seconds after the draft is
    /// cleared. So on its own it is not a running task; only a session that stays open without a draft says more.
    var stoppable = false
    /// The Instructions field is on screen.
    var composer = false
    /// What the Instructions field holds; nil when the field is not on screen or cannot be read.
    var draft: String? = nil
    var writable = false
}

enum HandoffBlock: String { case voice, busy, draft }
enum ManualReason: String { case noPermission, cannotLocate, notInstalled, launchFailed, writeFailed }

enum HandoffOutcome: Equatable {
    /// Her words are in Skydive's field and were read back from it.
    case placed
    /// Something of the user's is in the way. Nothing was written.
    case blocked(HandoffBlock)
    /// She could not put the words there. `summoned`: Skydive was asked to come forward for a manual paste.
    case manual(ManualReason, summoned: Bool)

    var name: String {
        switch self {
        case .placed: return "placed"
        case .blocked(let why): return "blocked_" + why.rawValue
        case .manual(let why, _): return "manual_" + why.rawValue
        }
    }
}

/// Everything the handoff may do to Skydive. The real door is SkydiveAX; tests script a fake one.
protocol SkydiveDoor: AnyObject {
    func look() -> SkydiveSight
    /// Opens Skydive the way a Dock click does; its input field comes up. Needs no permission.
    func summon() -> Bool
    /// Session ▸ Show Composer. Needs the accessibility permission.
    func showComposer() -> Bool
    /// Writes into the Instructions field only while that field is empty.
    func write(_ text: String) -> Bool
    /// Empties the Instructions field only while it holds exactly `expecting`.
    func erase(expecting: String) -> Bool
    /// Brings Skydive's field forward so the user's Return goes to it.
    func focus()
    func wait(_ seconds: Double)
}

enum Handoff {
    private static func waitFor(_ door: SkydiveDoor, upTo seconds: Double, _ ready: (SkydiveSight) -> Bool) -> SkydiveSight {
        var sight = door.look(), waited = 0.0
        while !ready(sight) && waited < seconds {
            door.wait(0.25); waited += 0.25
            sight = door.look()
        }
        return sight
    }

    /// One attempt. `cancelled` is asked right before the only write.
    static func run(_ text: String, door: SkydiveDoor, cancelled: () -> Bool = { false }) -> HandoffOutcome {
        var sight = door.look()
        guard sight.installed else { return .manual(.notInstalled, summoned: false) }
        guard sight.trusted else {
            // Blind: whether a draft, a voice session or a task is there cannot be known, so nothing is typed.
            // Skydive is only brought forward, exactly as a Dock click would, for the user to paste.
            let came = door.summon()
            return .manual(came ? .noPermission : .launchFailed, summoned: came)
        }
        if !sight.running {
            guard door.summon() else { return .manual(.launchFailed, summoned: false) }
            sight = waitFor(door, upTo: 8) { $0.running && $0.menuReadable }
            guard sight.running else { return .manual(.launchFailed, summoned: false) }
        }
        guard sight.menuReadable else { return .manual(.cannotLocate, summoned: door.summon()) }
        if sight.voice { return .blocked(.voice) }
        if !sight.composer {
            // A session with no field on screen: something of the user's is under way. The field is not even asked for.
            if sight.stoppable { return .blocked(.busy) }
            if !door.showComposer() { _ = door.summon() }
            sight = waitFor(door, upTo: 3) { $0.composer }
            guard sight.composer else { return .manual(.cannotLocate, summoned: sight.running) }
            // Showing the field may have changed the mode; look again before touching anything.
            guard sight.menuReadable else { return .manual(.cannotLocate, summoned: true) }
            if sight.voice { return .blocked(.voice) }
        }
        guard let draft = sight.draft else { return .manual(.cannotLocate, summoned: true) }
        if draft == text { door.focus(); return .placed }
        // Anything already there is the user's, blank characters included.
        guard draft.isEmpty else { return .blocked(.draft) }
        // An empty field with a session still open: a task, or a draft cleared a moment ago. Either way, not now.
        if sight.stoppable { return .blocked(.busy) }
        guard sight.writable else { return .manual(.writeFailed, summoned: true) }
        if cancelled() { return .manual(.writeFailed, summoned: true) }
        guard door.write(text) else {
            // The field may have been typed into in the meantime; say which it was.
            if let now = door.look().draft, !now.isEmpty, now != text { return .blocked(.draft) }
            return .manual(.writeFailed, summoned: true)
        }
        door.wait(0.3)
        guard door.look().draft == text else { return .manual(.writeFailed, summoned: true) }
        door.focus()
        return .placed
    }
}

enum UnclearReason: String { case draftGone, skydiveGone, cannotWatch, cannotTell }

enum ErrandPhase: Equatable {
    case idle
    /// 等你吩咐: the panel is open and waits for words.
    case composing
    case handing
    /// 等你确认: her words are in Skydive's field. `edited`: the field now holds something else.
    case awaitingConfirm(edited: Bool)
    case blocked(HandoffBlock)
    case manual(ManualReason, summoned: Bool, copied: Bool)
    /// Her draft has just left the field; whether Skydive took it up is not known yet.
    case leaving
    /// 正在办事: her draft left the field and Skydive's session has stayed open without it for `ErrandWatch.takenUpAfter` looks.
    case running
    /// 停下: that session is no longer reported. Says nothing about how it went.
    case stopped
    /// 去看看结果吧: it can no longer be told what happened.
    case unclear(UnclearReason)

    var name: String {
        switch self {
        case .idle: return "idle"
        case .composing: return "composing"
        case .handing: return "handing"
        case .awaitingConfirm(let edited): return edited ? "awaiting_confirm_edited" : "awaiting_confirm"
        case .blocked(let why): return "blocked_" + why.rawValue
        case .manual(let why, _, let copied): return "manual_" + why.rawValue + (copied ? "_copied" : "")
        case .leaving: return "leaving"
        case .running: return "running"
        case .stopped: return "stopped"
        case .unclear(let why): return "unclear_" + why.rawValue
        }
    }
    /// The words in the panel can be changed.
    var editable: Bool {
        switch self {
        case .idle, .composing, .blocked, .manual: return true
        default: return false
        }
    }
    /// Skydive is looked at once a second only in these phases.
    var watched: Bool {
        switch self {
        case .awaitingConfirm, .leaving, .running: return true
        default: return false
        }
    }
    /// She waits for the user: chin in her hands, like any other request waiting for an answer.
    var waitsForUser: Bool {
        switch self {
        case .awaitingConfirm, .blocked, .manual: return true
        default: return false
        }
    }
    /// Nothing more will be observed; the notice stays until it is put away.
    var settled: Bool {
        switch self {
        case .stopped, .unclear: return true
        default: return false
        }
    }
}

/// Follows one placed draft. It only ever moves on what a look shows.
struct ErrandWatch: Equatable {
    /// A session left open by a cleared draft ended after about five looks on this Mac (one measurement); a session
    /// that outlives its draft by this many is taken as Skydive having taken the instruction up.
    static let takenUpAfter = 8
    var phase = ErrandPhase.idle
    var text = ""
    /// Consecutive looks that contradict the phase; one odd look alone decides nothing.
    var misses = 0
    /// Consecutive looks, since the draft left, in which Skydive's session was open.
    var held = 0
    /// Consecutive looks in which the Session menu could not be read.
    var blind = 0

    init() {}
    init(placed text: String) { phase = .awaitingConfirm(edited: false); self.text = text }

    mutating func see(_ sight: SkydiveSight) {
        guard phase.watched else { return }
        guard sight.trusted else { phase = .unclear(.cannotWatch); return }
        guard sight.running else { phase = .unclear(.skydiveGone); return }
        if phase != .running, let draft = sight.draft, !draft.isEmpty {
            // In the field, or back in it: still the user's to send. An open session means nothing while a draft is there.
            misses = 0; held = 0; blind = 0
            phase = .awaitingConfirm(edited: draft != text)
            return
        }
        guard sight.menuReadable else {
            blind += 1
            if blind >= 5 { phase = .unclear(.cannotWatch) }
            return
        }
        blind = 0
        switch phase {
        case .awaitingConfirm, .leaving:
            // Her draft is no longer in the field: sent, cleared, or put away with the field.
            phase = .leaving
            if sight.voice { phase = .unclear(.cannotTell); return }
            if sight.stoppable {
                held += 1; misses = 0
                if held >= Self.takenUpAfter { misses = 0; phase = .running }
            } else if held > 0 {
                phase = .unclear(.draftGone)   // the session closed within seconds: nothing to follow
            } else {
                misses += 1
                if misses >= 3 { phase = .unclear(.draftGone) }
            }
        default:
            if sight.stoppable { misses = 0; return }
            misses += 1
            if misses >= 2 { phase = .stopped }
        }
    }
}

/// Her words and the panel's wording for each phase. Short, in her voice; nothing here claims a result.
enum ErrandWords {
    static let menuTitle = "帮我办事…"
    static let example = "帮我打开计算器"
    static let placeholder = "例如：" + example
    static let firstHint = "右键点我，有「帮我办事」"
    static let boundary = "我只把字递给 Skydive，发送由你在那边回车。收起这个面板不会停任务，要停请用 Skydive 自己的 Stop。"
    static let closedWhileRunning = "面板收了，任务没停"

    /// The balloon over her head; nil leaves the balloon to whatever else she has to say.
    static func line(_ phase: ErrandPhase) -> String? {
        switch phase {
        case .idle: return nil
        case .composing: return "说吧，要办什么？"
        case .handing: return "等等，我去叫它…"
        case .awaitingConfirm(let edited): return edited ? "你在改？慢慢来…" : "写好了，去那边回车"
        case .blocked(.voice): return "它在听你说话，不插嘴"
        case .blocked(.busy): return "它那边还开着，不打断"
        case .blocked(.draft): return "那边有草稿，我不盖"
        case .manual(_, _, true): return "复制好了，去贴上回车"
        case .manual(.noPermission, _, _): return "够不着输入框，你来贴"
        case .manual(.cannotLocate, _, _): return "找不到它的输入框…"
        case .manual(.notInstalled, _, _): return "这里没有 Skydive…"
        case .manual(.launchFailed, _, _): return "叫不醒它…"
        case .manual(.writeFailed, _, _): return "没写稳，你核对一下"
        case .leaving: return "嗯，递出去了…"
        case .running: return "它接手了，我盯着"
        case .stopped: return "它停手了，去看看结果吧"
        case .unclear(.draftGone): return "没见它接着办，去看看吧"
        case .unclear(.skydiveGone): return "它不见了…去看看吧"
        case .unclear(.cannotWatch): return "我看不到那边了，去看看吧"
        case .unclear(.cannotTell): return "分不清是哪件事，去看看吧"
        }
    }

    static func title(_ phase: ErrandPhase) -> String {
        switch phase {
        case .idle, .composing: return "要办什么？写在这儿"
        case .handing: return "正在叫 Skydive…"
        case .awaitingConfirm: return "等你确认"
        case .blocked: return "先不打扰它"
        case .manual: return "这回得你自己贴"
        case .leaving: return "递出去了"
        case .running: return "它接手了"
        case .stopped: return "它停下了"
        case .unclear: return "去看看结果吧"
        }
    }

    /// The small print under the words: what was seen, and what the user can do next.
    static func detail(_ phase: ErrandPhase, firstTime: Bool = false) -> String {
        switch phase {
        case .idle, .composing:
            return firstTime ? "第一次用：写一句话，点「交给灵梦」。" + boundary
                             : "回车交给灵梦，Shift+回车换行，Esc 收起。" + boundary
        case .handing: return "只在它空着的输入框里写字；有草稿、在听你说话或在办事时都不碰。"
        case .awaitingConfirm(false): return "字已写进 Skydive 的输入框并核对过，去那边按回车才会发送。Skydive 从有草稿起就算开了会话；不想办了点「撤回草稿」。"
        case .awaitingConfirm(true): return "输入框里的字已经和我递的不一样了，以你改的为准。在那边按回车才会开始。"
        case .blocked(.voice): return "Skydive 的语音会话开着（或看不出它的状态），我没有动它，也没有开麦克风。结束语音后点「重试」，或复制指令自己贴。"
        case .blocked(.busy): return "Skydive 还开着一个会话（它的 Stop Skydive 可用）：可能在办别的事，也可能刚清掉草稿。我没有动它。过一会儿点「重试」，或复制指令自己贴。"
        case .blocked(.draft): return "Skydive 的输入框里已经有字，我没有覆盖。处理掉那份草稿后点「重试」，或复制指令自己贴。"
        case .manual(_, _, true): return "指令已在剪贴板。到 Skydive 的输入框粘贴、回车。之后的事我看不到，办完了点「收起」。"
        case .manual(.noPermission, let summoned, _):
            return "这个预览没有「辅助功能」权限，看不到也写不了 Skydive 的输入框" + (summoned ? "；已把它叫到前面。" : "。")
                + "点「复制指令」后自己粘贴，或点下面的「辅助功能设置」授权后重试。"
        case .manual(.cannotLocate, _, _): return "没找到 Skydive 的 Session 菜单或 Instructions 输入框（它的界面可能变了）。点「复制指令」后自己粘贴。"
        case .manual(.notInstalled, _, _): return "这台 Mac 上没找到 Skydive（com.openai.sky.dive）。装好后点「重试」；指令还留在这儿。"
        case .manual(.launchFailed, _, _): return "没能打开 Skydive。请自己打开它，再点「重试」或复制指令粘贴。"
        case .manual(.writeFailed, _, _): return "写进去的字没能核对上，可能没写进去或不完整。请到 Skydive 核对，或复制指令自己贴。"
        case .leaving: return "草稿已离开 Skydive 的输入框。正在看它的会话是不是一直开着。"
        case .running: return "草稿离开输入框后，Skydive 的会话一直开着。办到哪一步请看屏幕；要停请用 Skydive 自己的 Stop（或一秒内连按两次 Esc），授权和确认也在它那边。"
        case .stopped: return "Skydive 的会话结束了。这不代表办成了，结果请到屏幕上确认。"
        case .unclear(.draftGone): return "草稿已不在输入框里，Skydive 的会话也没有一直开着：可能没发送，可能被清掉，也可能很快就办完了。"
        case .unclear(.skydiveGone): return "Skydive 退出了。没法知道它办到哪一步；指令还留在这儿。"
        case .unclear(.cannotWatch): return "读不到 Skydive 的状态了（权限或界面变化）。之后的事我看不到。"
        case .unclear(.cannotTell): return "Skydive 进了语音会话，分不清它在办哪件事。"
        }
    }

    struct Buttons: Equatable {
        var leading: String
        var copy: Bool
        var primary: String
        var primaryEnabled: Bool
    }
    static func buttons(_ phase: ErrandPhase, hasText: Bool) -> Buttons {
        switch phase {
        case .idle, .composing: return Buttons(leading: "取消", copy: hasText, primary: "交给灵梦", primaryEnabled: hasText)
        case .handing: return Buttons(leading: "取消", copy: false, primary: "稍等…", primaryEnabled: false)
        case .awaitingConfirm: return Buttons(leading: "撤回草稿", copy: true, primary: "去 Skydive", primaryEnabled: true)
        case .blocked, .manual: return Buttons(leading: "取消", copy: hasText, primary: "重试", primaryEnabled: hasText)
        case .leaving, .running: return Buttons(leading: "收起", copy: false, primary: "盯着呢", primaryEnabled: false)
        case .stopped, .unclear: return Buttons(leading: "收起", copy: hasText, primary: "再办一件", primaryEnabled: true)
        }
    }
}

/// A stand-in Skydive for the offline tests and the native self-test. It behaves like the door seen on this
/// Mac unless a test says otherwise, and it records every call so a test can prove what was not done.
final class ScriptedDoor: SkydiveDoor {
    var sight: SkydiveSight
    var summonWorks = true, composerWorks = true, writeWorks = true
    /// What a write really leaves in the field (a field that mangles text, or a user typing in the gap).
    var onWrite: ((String) -> String)?
    /// Called on every wait, with the count so far: lets a test change the world while the handoff waits.
    var onWait: ((Int) -> Void)?
    private(set) var calls = [String]()
    private(set) var waits = 0
    var touched: Bool { calls.contains { $0 == "write" || $0 == "erase" } }

    init(_ sight: SkydiveSight) { self.sight = sight }
    /// Skydive as it was found: running, readable, no voice, no task, no field on screen.
    static func ready() -> ScriptedDoor {
        ScriptedDoor(SkydiveSight(installed: true, running: true, trusted: true, menuReadable: true, voice: false,
                                  stoppable: false, composer: false, draft: nil, writable: false))
    }
    private func bringUp() {
        sight.running = true
        guard sight.trusted else { return }
        sight.composer = true; sight.writable = true
        if sight.draft == nil { sight.draft = "" }
    }
    func look() -> SkydiveSight { calls.append("look"); return sight }
    func summon() -> Bool {
        calls.append("summon")
        guard summonWorks, sight.installed else { return false }
        if sight.trusted { sight.menuReadable = true }
        bringUp(); return true
    }
    func showComposer() -> Bool {
        calls.append("show")
        guard composerWorks, sight.running, sight.trusted else { return false }
        bringUp(); return true
    }
    func write(_ text: String) -> Bool {
        calls.append("write")
        guard writeWorks, sight.composer, sight.draft == "" else { return false }
        sight.draft = onWrite?(text) ?? text
        return true
    }
    func erase(expecting: String) -> Bool {
        calls.append("erase")
        guard sight.composer, sight.draft == expecting, !expecting.isEmpty else { return false }
        sight.draft = ""
        return true
    }
    func focus() { calls.append("focus") }
    func wait(_ seconds: Double) { waits += 1; onWait?(waits) }
}
