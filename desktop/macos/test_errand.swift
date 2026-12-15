import Foundation

// Offline: the handoff rules and the watcher against a scripted Skydive. No app, no accessibility call,
// no pasteboard. Run by test_errand.py.

var passed = 0
func check(_ condition: @autoclosure () -> Bool, _ name: String, line: UInt = #line) {
    guard condition() else { FileHandle.standardError.write(Data("FAILED (line \(line)): \(name)\n".utf8)); exit(1) }
    passed += 1
}
let words = "帮我打开计算器"

// 文字交接: the field comes up empty, the words go in, are read back, and the field is brought forward.
do {
    let door = ScriptedDoor.ready()
    check(Handoff.run(words, door: door) == .placed, "placed into an empty field")
    check(door.sight.draft == words, "the field holds exactly the words")
    check(door.calls.contains("show") && !door.calls.contains("summon"), "composer asked for through the Session menu, not by relaunching")
    check(door.calls.last == "focus", "Skydive's field is brought forward last")
    check(door.calls.filter { $0 == "write" }.count == 1, "one write")
}
// The field is already on screen and empty.
do {
    let door = ScriptedDoor.ready(); door.sight.composer = true; door.sight.draft = ""; door.sight.writable = true
    check(Handoff.run(words, door: door) == .placed && !door.calls.contains("show") && !door.calls.contains("summon"),
          "a visible empty field is used as it is")
}
// Handing the same words twice never doubles or rewrites them (a relaunch after a crash).
do {
    let door = ScriptedDoor.ready(); door.sight.composer = true; door.sight.draft = words; door.sight.writable = true
    check(Handoff.run(words, door: door) == .placed && !door.touched, "the same words already there: nothing is written again")
}
// 权限缺失: nothing is read or written; Skydive is only brought forward for a manual paste.
do {
    let door = ScriptedDoor.ready(); door.sight.trusted = false; door.sight.menuReadable = false
    check(Handoff.run(words, door: door) == .manual(.noPermission, summoned: true), "no permission: manual, Skydive summoned")
    check(door.calls == ["look", "summon"] && !door.touched, "no permission: one look, one summon, no write")
    door.summonWorks = false
    check(Handoff.run(words, door: door) == .manual(.launchFailed, summoned: false), "no permission and it cannot be opened")
}
// 无法定位: not installed; cannot be started; menu not as expected; field never appears; field not readable or writable.
do {
    let missing = ScriptedDoor(SkydiveSight(installed: false))
    check(Handoff.run(words, door: missing) == .manual(.notInstalled, summoned: false) && missing.calls == ["look"], "not installed")
    let dead = ScriptedDoor(SkydiveSight(installed: true, running: false, trusted: true)); dead.summonWorks = false
    check(Handoff.run(words, door: dead) == .manual(.launchFailed, summoned: false) && !dead.touched, "cannot be started")
    let odd = ScriptedDoor.ready(); odd.sight.menuReadable = false
    check(Handoff.run(words, door: odd) == .manual(.cannotLocate, summoned: true) && !odd.touched, "Session menu not found: nothing written")
    let hidden = ScriptedDoor.ready(); hidden.composerWorks = false; hidden.summonWorks = false
    check(Handoff.run(words, door: hidden) == .manual(.cannotLocate, summoned: true) && !hidden.touched, "the field never appears")
    check(hidden.waits == 12, "the field is waited for three seconds, no longer")
    let opaque = ScriptedDoor.ready(); opaque.sight.composer = true; opaque.sight.draft = nil
    check(Handoff.run(words, door: opaque) == .manual(.cannotLocate, summoned: true) && !opaque.touched, "a field that cannot be read is not written")
    let locked = ScriptedDoor.ready(); locked.sight.composer = true; locked.sight.draft = ""; locked.sight.writable = false
    check(Handoff.run(words, door: locked) == .manual(.writeFailed, summoned: true) && !locked.touched, "a field that cannot be set is not written")
}
// Skydive is not running: it is started, waited for, and then treated like any other time.
do {
    let door = ScriptedDoor(SkydiveSight(installed: true, running: false, trusted: true))
    check(Handoff.run(words, door: door) == .placed && door.calls.contains("summon"), "started, then placed")
}
// 已有草稿: the user's text stays exactly as it was, blank characters included.
do {
    for theirs in ["写了一半的话", " ", "\n"] {
        let door = ScriptedDoor.ready(); door.sight.composer = true; door.sight.draft = theirs; door.sight.writable = true
        check(Handoff.run(words, door: door) == .blocked(.draft) && door.sight.draft == theirs && !door.touched, "an existing draft is not overwritten")
        check(!door.calls.contains("focus"), "and nothing is brought forward over it")
    }
    // A draft hidden with the field: it shows up only once the field is asked for, and is still left alone.
    let hidden = ScriptedDoor.ready(); hidden.sight.draft = "藏起来的草稿"
    check(Handoff.run(words, door: hidden) == .blocked(.draft) && hidden.sight.draft == "藏起来的草稿" && !hidden.touched, "a draft revealed with the field is left alone")
    // The user types into the field between her look and her write.
    let race = ScriptedDoor.ready(); race.sight.composer = true; race.sight.draft = ""; race.sight.writable = true
    race.writeWorks = false
    var outcome = Handoff.run(words, door: race)
    check(outcome == .manual(.writeFailed, summoned: true) && race.sight.draft == "", "a refused write changes nothing")
    race.sight.draft = "刚打的字"
    outcome = Handoff.run(words, door: race)
    check(outcome == .blocked(.draft) && race.sight.draft == "刚打的字", "typed in the gap: theirs wins")
}
// 语音或忙碌中: never interrupted, the field is not even asked for.
do {
    let voice = ScriptedDoor.ready(); voice.sight.voice = true
    check(Handoff.run(words, door: voice) == .blocked(.voice) && voice.calls == ["look"], "voice session: one look, nothing else")
    let busy = ScriptedDoor.ready(); busy.sight.stoppable = true
    check(Handoff.run(words, door: busy) == .blocked(.busy) && busy.calls == ["look"], "an open session with no field: one look, nothing else")
    // As measured on this Mac: a draft in front already opens Skydive's session. That is a draft, not a task.
    let drafting = ScriptedDoor.ready(); drafting.sight.composer = true; drafting.sight.draft = "写了一半的话"; drafting.sight.writable = true; drafting.sight.stoppable = true
    check(Handoff.run(words, door: drafting) == .blocked(.draft) && !drafting.touched, "a draft with its session open is named a draft")
    // An empty field whose session is still open (a task, or a draft cleared seconds ago) is left alone too.
    let lingering = ScriptedDoor.ready(); lingering.sight.composer = true; lingering.sight.draft = ""; lingering.sight.writable = true; lingering.sight.stoppable = true
    check(Handoff.run(words, door: lingering) == .blocked(.busy) && !lingering.touched, "an empty field with an open session is not written")
    // Voice starts while the field is coming up.
    let late = ScriptedDoor.ready(); late.composerWorks = false; late.summonWorks = false
    late.onWait = { count in if count == 2 { late.sight.composer = true; late.sight.draft = ""; late.sight.writable = true; late.sight.voice = true } }
    check(Handoff.run(words, door: late) == .blocked(.voice) && !late.touched, "voice that starts meanwhile still blocks")
    let lateBusy = ScriptedDoor.ready(); lateBusy.composerWorks = false; lateBusy.summonWorks = false
    lateBusy.onWait = { count in if count == 1 { lateBusy.sight.composer = true; lateBusy.sight.draft = ""; lateBusy.sight.writable = true; lateBusy.sight.stoppable = true } }
    check(Handoff.run(words, door: lateBusy) == .blocked(.busy) && !lateBusy.touched, "a task that starts meanwhile still blocks")
}
// A field that does not keep the words as written is not called placed.
do {
    let door = ScriptedDoor.ready(); door.onWrite = { String($0.prefix(3)) }
    check(Handoff.run(words, door: door) == .manual(.writeFailed, summoned: true) && !door.calls.contains("focus"), "a mangled write is reported, not confirmed")
}
// 取消: cancelled before the write, nothing is written; her own draft can be taken back, anyone else's cannot.
do {
    let door = ScriptedDoor.ready()
    check(Handoff.run(words, door: door, cancelled: { true }) != .placed && !door.touched && door.sight.draft == "", "cancelled before the write")
    let placed = ScriptedDoor.ready(); _ = Handoff.run(words, door: placed)
    check(placed.erase(expecting: words) && placed.sight.draft == "", "her own draft is taken back")
    placed.sight.draft = "用户改过的话"
    check(!placed.erase(expecting: words) && placed.sight.draft == "用户改过的话", "an edited draft is not erased")
    check(!placed.erase(expecting: ""), "an empty expectation erases nothing")
}

// The watcher: 等你确认 → 正在办事 → 停下, each step only on what was seen.
func seen(draft: String?, stoppable: Bool = false, voice: Bool = false, running: Bool = true, trusted: Bool = true, menu: Bool = true) -> SkydiveSight {
    SkydiveSight(installed: true, running: running, trusted: trusted, menuReadable: menu, voice: voice, stoppable: stoppable,
                 composer: draft != nil, draft: draft, writable: draft != nil)
}
do {
    var watch = ErrandWatch(placed: words)
    // As measured: the session is open the whole time the draft sits in front. That is still only waiting.
    for _ in 0..<600 { watch.see(seen(draft: words, stoppable: true)) }
    check(watch.phase == .awaitingConfirm(edited: false), "ten minutes with the draft and its session open is still waiting, never running")
    watch.see(seen(draft: "帮我打开计算器，再算 1+1", stoppable: true))
    check(watch.phase == .awaitingConfirm(edited: true), "the user's edit is noticed")
    watch.see(seen(draft: words)); check(watch.phase == .awaitingConfirm(edited: false), "and its undoing")
    watch.see(seen(draft: "", stoppable: true))
    check(watch.phase == .leaving, "the draft left: not yet called running")
    for _ in 2..<ErrandWatch.takenUpAfter { watch.see(seen(draft: "", stoppable: true)) }
    check(watch.phase == .leaving, "seven looks are not enough: a cleared draft keeps the session open about five")
    watch.see(seen(draft: nil, stoppable: true))
    check(watch.phase == .running, "a session that outlives its draft by eight looks: taken up")
    for _ in 0..<300 { watch.see(seen(draft: nil, stoppable: true)) }
    check(watch.phase == .running, "for as long as the session is reported")
    watch.see(seen(draft: "", stoppable: false)); check(watch.phase == .running, "one look without it decides nothing")
    watch.see(seen(draft: "", stoppable: true)); watch.see(seen(draft: "", stoppable: false))
    check(watch.phase == .running, "the count starts over")
    watch.see(seen(draft: "", stoppable: false))
    check(watch.phase == .stopped && watch.phase.settled, "two looks in a row: stopped, which is not a result")
    watch.see(seen(draft: "", stoppable: true)); check(watch.phase == .stopped, "a settled errand does not come back to life on someone else's task")
}
do {
    // The user deletes the draft instead of sending it: the session lingers about five looks, then closes.
    var watch = ErrandWatch(placed: words)
    watch.see(seen(draft: words, stoppable: true))
    for _ in 0..<5 { watch.see(seen(draft: "", stoppable: true)) }
    check(watch.phase == .leaving, "a lingering session is not a running task")
    watch.see(seen(draft: "", stoppable: false))
    check(watch.phase == .unclear(.draftGone), "it closes within seconds: go and look, nothing claimed")
    // The draft disappears and no session is open at all: cleared, or the field was put away.
    watch = ErrandWatch(placed: words)
    watch.see(seen(draft: "")); watch.see(seen(draft: nil)); check(watch.phase == .leaving, "two looks of grace")
    watch.see(seen(draft: "")); check(watch.phase == .unclear(.draftGone), "then: go and look")
    // The field was only put away and comes back with her draft: waiting again, as if nothing happened.
    watch = ErrandWatch(placed: words)
    watch.see(seen(draft: nil)); watch.see(seen(draft: words, stoppable: true))
    check(watch.phase == .awaitingConfirm(edited: false), "a draft that comes back is waited on again")
    // The user starts typing something new while her draft is being followed out: theirs, and still unsent.
    watch = ErrandWatch(placed: words)
    watch.see(seen(draft: "", stoppable: true)); watch.see(seen(draft: "别的话", stoppable: true))
    check(watch.phase == .awaitingConfirm(edited: true), "new text in the field is a draft, not progress")
    // The window alone proves nothing.
    watch = ErrandWatch(placed: words)
    for _ in 0..<3 { watch.see(seen(draft: "", stoppable: false)) }
    check(watch.phase != .running && watch.phase != .stopped, "a visible field and a live process are not a running task")
    // A voice session after the handoff is not her errand.
    watch = ErrandWatch(placed: words)
    watch.see(seen(draft: "", stoppable: true, voice: true))
    check(watch.phase == .unclear(.cannotTell), "a voice session is not counted as the errand")
}
func takenUp() -> ErrandWatch {
    var watch = ErrandWatch(placed: words)
    for _ in 0..<ErrandWatch.takenUpAfter { watch.see(seen(draft: "", stoppable: true)) }
    return watch
}
do {
    // 异常退出 and lost sight.
    var watch = ErrandWatch(placed: words)
    watch.see(seen(draft: nil, running: false)); check(watch.phase == .unclear(.skydiveGone), "Skydive quits while waiting")
    watch = takenUp(); check(watch.phase == .running, "taken up")
    watch.see(seen(draft: nil, running: false))
    check(watch.phase == .unclear(.skydiveGone), "Skydive quits while running: not called stopped, not called done")
    watch = ErrandWatch(placed: words); watch.see(seen(draft: nil, trusted: false)); check(watch.phase == .unclear(.cannotWatch), "permission taken away")
    watch = takenUp()
    for _ in 0..<4 { watch.see(seen(draft: nil, menu: false)) }
    check(watch.phase == .running, "an unreadable menu is not read as stopped")
    watch.see(seen(draft: nil, menu: false)); check(watch.phase == .unclear(.cannotWatch), "five unreadable looks: she says she cannot see")
    var idle = ErrandWatch(); idle.see(seen(draft: "", stoppable: true)); check(idle.phase == .idle, "nothing placed, nothing followed: other tasks are never hers")
}
// Wording: every phase has words, none of them claims an outcome, and what can be done fits the phase.
do {
    let phases: [ErrandPhase] = [.composing, .handing, .awaitingConfirm(edited: false), .awaitingConfirm(edited: true),
        .blocked(.voice), .blocked(.busy), .blocked(.draft), .manual(.noPermission, summoned: true, copied: false),
        .manual(.noPermission, summoned: true, copied: true), .manual(.cannotLocate, summoned: true, copied: false),
        .manual(.notInstalled, summoned: false, copied: false), .manual(.launchFailed, summoned: false, copied: false),
        .manual(.writeFailed, summoned: true, copied: false), .leaving, .running, .stopped, .unclear(.draftGone), .unclear(.skydiveGone),
        .unclear(.cannotWatch), .unclear(.cannotTell)]
    for phase in phases {
        guard let line = ErrandWords.line(phase) else { check(false, "no line for \(phase.name)"); continue }
        check(line.count <= 14, "a short line for \(phase.name)")
        for claim in ["成功", "办好了", "办完了", "完成了", "搞定"] {
            check(!line.contains(claim) && !ErrandWords.title(phase).contains(claim), "no claim of success in \(phase.name)")
        }
        check(!ErrandWords.detail(phase).isEmpty && !ErrandWords.title(phase).isEmpty, "small print for \(phase.name)")
    }
    check(ErrandWords.line(.idle) == nil, "idle says nothing")
    check(ErrandWords.line(.stopped)!.contains("去看看结果吧") && ErrandWords.detail(.stopped).contains("不代表办成"), "stopped sends the user to look")
    check(ErrandWords.detail(.running).contains("Stop") && ErrandWords.boundary.contains("不会停任务"), "stopping is Skydive's own, closing the panel is not stopping")
    check(!ErrandWords.buttons(.composing, hasText: false).primaryEnabled && ErrandWords.buttons(.composing, hasText: true).primaryEnabled, "nothing to hand over without words")
    check(ErrandWords.buttons(.awaitingConfirm(edited: false), hasText: true).leading == "撤回草稿", "a placed draft can be taken back")
    check(ErrandWords.buttons(.blocked(.draft), hasText: true).primary == "重试" && ErrandWords.buttons(.blocked(.draft), hasText: true).copy, "blocked: retry or copy")
    check(!ErrandWords.buttons(.running, hasText: true).primaryEnabled && ErrandWords.buttons(.running, hasText: true).leading == "收起", "running: the panel offers no stop of its own")
    check([ErrandPhase.awaitingConfirm(edited: false), .blocked(.busy), .manual(.cannotLocate, summoned: true, copied: false)].allSatisfy(\.waitsForUser)
          && ![ErrandPhase.composing, .leaving, .running, .stopped, .idle].contains(where: \.waitsForUser), "the waiting pose only while it really waits on the user")
    check([ErrandPhase.awaitingConfirm(edited: true), .leaving, .running].allSatisfy(\.watched) && !ErrandPhase.composing.watched && !ErrandPhase.stopped.watched
          && !ErrandPhase.manual(.noPermission, summoned: true, copied: true).watched, "Skydive is looked at only while a placed draft is followed")
}
print("errand offline: \(passed) checks passed")
