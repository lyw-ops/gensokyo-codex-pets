import Foundation

// Behavior owns only timing/input arbitration. Work observation and food tiers stay outside.
enum PetArtwork: String { case standing, eating, workEatingTier1, workEatingTier2, workEatingTier3, workEatingTier4, workEatingTier5, slouch, sleeping, teaBreak, yawn, droop, gohei, float, sweep, sit, stretch, kotatsu, delight, breakDango, breakIce, breakPotato, omikuji, rebattle, breakSake, orbs, guestMarisa, workInterlude, execution }

/// Frame selection is data, not code. A new action declares the program it plays
/// instead of adding another branch to the presentation switch.
enum FramePlan {
    /// One held drawing for the whole action.
    case still(Int)
    /// Explicit per-frame selections; the last entry holds if the action outlives the table.
    case table([Int], fps: Double)
    /// Plays forward once and holds the final frame.
    case ramp(fps: Double, limit: Int)
    /// Repeats a whole clip for as long as the action runs.
    case loop(fps: Double, count: Int)

    func index(at elapsed: Double) -> Int {
        let tick = max(0, Int(max(0, elapsed) * rate))
        switch self {
        case .still(let frame): return frame
        case .table(let frames, _): return frames[min(frames.count - 1, tick)]
        case .ramp(_, let limit): return min(limit, tick)
        case .loop(_, let count): return count > 0 ? tick % count : 0
        }
    }

    private var rate: Double {
        switch self {
        case .still: return 0
        case .table(_, let fps), .ramp(let fps, _), .loop(let fps, _): return fps
        }
    }
}

/// Everything the arbitration loop needs to know about one action.
/// Adding an action is one enum case plus one row of this table.
struct ActionSpec {
    /// `nil` holds the action until something interrupts it or `maxHold` elapses.
    let duration: Double?
    let maxHold: Double?
    let priority: Int
    let caption: String
    let artwork: PetArtwork
    /// Seconds this action rests before it may be chosen again.
    let cooldown: Double
    /// Seconds the whole pool rests after this action — the pacing floor between any two
    /// self-started behaviors. Kept separate from `cooldown` so a cheap frequent beat can
    /// rest briefly for everyone while still waiting a long time for its own repeat.
    let globalRest: Double
    /// A locked action refuses every peer, not just lower priorities.
    let locked: Bool
    let usesReactionArt: Bool
    let frames: FramePlan
    /// Default continuation when this action completes; a pool entry may override it.
    let then: PetAction?

    init(duration: Double?, maxHold: Double? = nil, priority: Int, caption: String = "",
         artwork: PetArtwork = .standing, cooldown: Double = 0, globalRest: Double = 0,
         locked: Bool = false, usesReactionArt: Bool = false, frames: FramePlan,
         then: PetAction? = nil) {
        self.duration = duration; self.maxHold = maxHold; self.priority = priority
        self.caption = caption; self.artwork = artwork; self.cooldown = cooldown
        self.globalRest = globalRest; self.locked = locked; self.usesReactionArt = usesReactionArt
        self.frames = frames; self.then = then
    }
}

enum PetAction: String, CaseIterable {
    case notice = "react_notice", poke = "react_poke", annoyed = "react_annoyed"
    case stare = "react_stare"
    case yawn = "react_yawn"
    case feed = "eat_onigiri", idleMeal = "idle_meal", landing = "drag_land"
    case pauseChew = "pause_chew"
    /// Idle, at the end of a meal: the onigiri frown, as if she caught you eyeing her food.
    case mealFrown = "idle_meal_frown"
    case tableSlouch = "idle_table_slouch"
    case sleepPreview = "sleep_table_preview"
    case sleepChainPreview = "sleep_chain_preview"
    case nightSleep = "night_sleep", nightWake = "night_wake"
    case gohei = "react_gohei"
    case sweep = "idle_sweep"
    case stretch = "idle_stretch"
    case sleepyYawn = "idle_sleepy_yawn"
    case delight = "idle_delight"
    case omikuji = "react_omikuji"
    case selfOmikuji = "idle_self_omikuji"
    case rebattle = "work_rebattle"
    /// Poked past her patience: now and then the fourth quick click ends in the Fantasy Seal instead of the gohei.
    case execution = "react_execution"
    /// Light work, now and then: she puts the food down and writes talismans, counts the offerings, or nods off.
    case workTalisman = "work_talisman", workCoins = "work_coins", workDoze = "work_doze"
    static let interludes: [PetAction] = [.workTalisman, .workCoins, .workDoze]

    /// Frame numbers index the packaged clip that the action's artwork names.
    /// Standing 96-100 are the approved eyelid poses; eating 4-7 are the chew pulse and
    /// 27/31 the half-lidded drift, so no action invents a drawing that is not shipped.
    // Compressed editorial preview only. Production sleep scheduling is deliberately absent.
    static let sleepPreviewFrames = Array(repeating:1,count:5) + Array(repeating:2,count:5)
        + Array(repeating:3,count:5) + Array(repeating:0,count:5) + Array(repeating:3,count:3)
        + Array(repeating:0,count:22) + Array(repeating:3,count:5) + Array(repeating:1,count:10)
    /// Seconds the falling-asleep poses take before the sleep drawing is simply held.
    static let sleepSettles = 4.8
    /// Seconds from one breath in to the next while she sleeps.
    static let breathCycle = 4.0
    static let production: [PetAction: ActionSpec] = [
        // Night sleep at the low table. Frames index the sleep clip's pose table (0 asleep,
        // 1 awake, 2 yawning, 3 drowsy, 4 asleep at the top of a breath). She sits down awake, yawns, droops, nods off once and
        // then sleeps until something wakes her; the last table entry is held for as long as it takes.
        .nightSleep: ActionSpec(duration: nil, priority: 20, artwork: .sleeping,
                                frames: .table(Array(repeating: 1, count: 5) + Array(repeating: 2, count: 6)
                                               + Array(repeating: 3, count: 6) + [0, 0, 0, 3, 3, 3, 3, 0], fps: 5)),
        // Waking: drowsy, a yawn, eyes open — then the base takes over and she stands up.
        // It outranks every click reaction, so a second click cannot cut it short.
        .nightWake: ActionSpec(duration: 2.4, priority: 75, artwork: .sleeping,
                               frames: .table(Array(repeating: 3, count: 3) + Array(repeating: 2, count: 5)
                                              + Array(repeating: 1, count: 4), fps: 5)),
        .sleepChainPreview: ActionSpec(duration: 12, priority: 20, artwork: .sleeping,
                                       frames: .table(sleepPreviewFrames,fps:5)),
        .sleepPreview: ActionSpec(duration: 60, priority: 20, artwork: .sleeping, frames: .still(0)),
        .tableSlouch: ActionSpec(duration: 14, priority: 20, artwork: .slouch, cooldown: 900, globalRest: 180, frames: .loop(fps:20,count:140)),
        .notice: ActionSpec(duration: 0.55, priority: 70, caption: "嗯？",
                            frames: .table([96, 97, 98, 99, 100, 0], fps: 20)),
        .poke: ActionSpec(duration: 0.85, priority: 71, caption: "戳到啦",
                          frames: .table([96, 97, 98, 99, 100, 0, 0, 0, 96, 97, 98, 99, 100, 0], fps: 20)),
        // The third quick click: she stops blinking and looks at you from under half-closed
        // lids. One shipped eyelid drawing held for a second; nothing new was authored.
        .stare: ActionSpec(duration: 1.1, priority: 72, caption: "……",
                           frames: .table(Array(repeating: 96, count: 20) + [0, 0], fps: 20)),
        // A standing yawn: the hand rises, covers her mouth for a long breath, and drops again.
        // Frames index the yawn clip's pose table (0 standing, 1 hand rising, 2 hand under her chin,
        // 3 hand over mouth).
        // Any click outranks it, so a yawn never makes her deaf to the user.
        .yawn: ActionSpec(duration: 2.3, priority: 40, artwork: .yawn,
                          frames: .table([0, 1, 1, 2, 2] + Array(repeating: 3, count: 12) + [2, 1, 1, 0, 0, 0], fps: 10)),
        // The fourth click on her standing pose: she draws her gohei and brandishes it. Frames index
        // the gohei clip's pose table (0 standing, 1 wand drawn, 2 wand upright at her shoulder,
        // 3 wand raised). It stands in for the
        // seated onigiri frown, which only fits when she really is eating.
        .gohei: ActionSpec(duration: 1.4, priority: 73, artwork: .gohei, locked: true,
                           frames: .table([1, 1, 2, 2] + Array(repeating: 3, count: 8) + [2, 1], fps: 10)),
        // Poked past her patience: the gohei comes up as usual, then the Fantasy Seal — six orbs around her —
        // bursts at the viewer, and she stands there pleased with herself. Frames index the execution clip's pose table
        // (0 standing, 1–3 the approved gohei poses, 4 the spell, 5 the burst, 6 job done, 7 standing).
        .execution: ActionSpec(duration: PetBehavior.executionBeats.done + 1.6, priority: 74, artwork: .execution, locked: true,
                               frames: .table([1, 1, 2, 2] + Array(repeating: 3, count: 6) + Array(repeating: 4, count: 10)
                                              + Array(repeating: 5, count: 5) + Array(repeating: 6, count: 14) + [0, 0], fps: 10)),
        // Sweeping the shrine grounds: four two-beat strokes (0 standing, 1 broom to one side,
        // 2 broom to the other). Self-started only when idle activities are switched on, or as
        // the morning greeting.
        .sweep: ActionSpec(duration: 3.4, priority: 29, artwork: .sweep, cooldown: 600, globalRest: 180,
                           frames: .table([0] + Array(repeating: [1, 1, 1, 1, 2, 2, 2, 2], count: 4).flatMap { $0 } + [0], fps: 10)),
        // Back on her feet after a round of real work she stretches once. Frames index the stretch
        // clip's pose table (0 standing, 1 fists at her shoulders, 2 arms half way up, 3 arms out in
        // a wide V with her eyes shut). The first 0.8 s are the standing still, so the display
        // bridge that brings her up from the table has finished before the arms move. Any click
        // outranks it.
        .stretch: ActionSpec(duration: 3.1, priority: 35, artwork: .stretch,
                             frames: .table(Array(repeating: 0, count: 8) + [1, 1, 2, 2] + Array(repeating: 3, count: 14)
                                            + [2, 2, 1, 1, 0], fps: 10)),
        // Back on her feet after a long sitting in the small hours, sometimes a yawn instead of the stretch: the same
        // 0.8 s on the standing still for the bridge, then the yawn clip's table held a little longer than a clicked yawn.
        .sleepyYawn: ActionSpec(duration: 3.0, priority: 35, artwork: .yawn,
                                frames: .table(Array(repeating: 0, count: 8) + [1, 1, 2, 2] + Array(repeating: 3, count: 14) + [2, 1, 1, 0], fps: 10)),
        // A milestone visitor of the day: back on her feet she lights up. Frames index the delight
        // clip's pose table (0 standing, 1 eyes wide with her hands coming together, 2 half way,
        // 3 eyes sparkling with her hands clasped at her chest). Like the stretch it waits out the
        // stand-up bridge on the standing still, and any click outranks it.
        .delight: ActionSpec(duration: 3.0, priority: 35, artwork: .delight,
                             frames: .table(Array(repeating: 0, count: 8) + [1, 1, 2, 2] + Array(repeating: 3, count: 14)
                                            + [2, 2, 1, 0], fps: 10)),
        // The day's fortune: she shakes the box (poses 1 and 2 alternating for 1.2 s), then holds
        // out the slip (pose 3). Frames index the omikuji clip's pose table (0 standing, 1 box upright,
        // 2 box tilted mid-shake, 3 slip shown). Locked, so the result is always seen.
        .omikuji: ActionSpec(duration: 3.2, priority: 74, artwork: .omikuji, locked: true,
                             frames: .table(Array(repeating: [1, 1, 2, 2], count: 3).flatMap { $0 } + Array(repeating: 3, count: 18)
                                            + [1, 0], fps: 10)),
        // Nobody drew today's slip, so back on her feet after work she draws it herself: the same poses after the
        // 0.8 s on the standing still that every stand-up keeps for the bridge. Not locked; the slip is drawn at the start.
        .selfOmikuji: ActionSpec(duration: 4.0, priority: 35, artwork: .omikuji,
                                 frames: .table(Array(repeating: 0, count: 8) + Array(repeating: [1, 1, 2, 2], count: 3).flatMap { $0 }
                                                + Array(repeating: 3, count: 18) + [1, 0], fps: 10)),
        // Interludes in light work, six seconds each. Frames index the work-interlude clip's pose table (0 and 10 the base,
        // 1-2 writing a talisman with the brush and 3 holding it up; 4-5 shaking the offering box over the table and
        // 6 one coin held up, unimpressed; 7 nodding off with a snot bubble, 8 further down, 9 jolted awake).
        .workTalisman: ActionSpec(duration: 6.0, priority: 34, artwork: .workInterlude,
                                  frames: .table(Array(repeating: [1, 1, 1, 1, 2, 2, 2, 2], count: 4).flatMap { $0 } + Array(repeating: 3, count: 28), fps: 10)),
        .workCoins: ActionSpec(duration: 6.0, priority: 34, artwork: .workInterlude,
                               frames: .table(Array(repeating: [4, 4, 5, 5], count: 6).flatMap { $0 } + Array(repeating: 6, count: 36), fps: 10)),
        .workDoze: ActionSpec(duration: 6.0, priority: 34, artwork: .workInterlude,
                              frames: .table(Array(repeating: 7, count: 20) + Array(repeating: 8, count: 16) + Array(repeating: 9, count: 24), fps: 10)),
        // Work starts again soon after a failure: before she sits down she draws her talismans.
        // Frames index the rebattle clip's pose table (0 standing, 1 talismans drawn at her chest,
        // 2 arm half way out, 3 talismans fanned at arm's length). Locked: it is short, and it is
        // the answer to the failure, so a click does not cut it.
        .rebattle: ActionSpec(duration: 1.8, priority: 60, artwork: .rebattle, locked: true,
                              frames: .table([1, 1, 2, 2] + Array(repeating: 3, count: 12) + [2, 1], fps: 10)),
        .annoyed: ActionSpec(duration: 1.2, priority: 73, caption: "先让我吃完！", artwork: .eating,
                             locked: true, usesReactionArt: true, frames: .still(0)),
        .landing: ActionSpec(duration: 0.3, priority: 60, caption: "站好了",
                             locked: true, frames: .still(0)),
        .feed: ActionSpec(duration: 4, priority: 30, caption: "供品我收下了", artwork: .eating,
                          cooldown: 180, globalRest: 180, frames: .ramp(fps: 10, limit: 39)),
        .idleMeal: ActionSpec(duration: 8, priority: 29, artwork: .eating, cooldown: 180,
                              globalRest: 180, frames: .loop(fps: 10, count: 40)),
        // Chewing slows to two pulses, the gaze drifts behind half-lidded eyes, then she
        // looks up again. Retimed shipped drawings only; nothing new was authored for it.
        .pauseChew: ActionSpec(duration: 2, priority: 28, artwork: .eating, cooldown: 180,
                               globalRest: 180, frames: .table([4, 4, 5, 5, 6, 6, 7, 7,
                                               27, 27, 27, 27, 27, 27,
                                               31, 31, 0, 0, 0, 0], fps: 10)),
        // The approved onigiri frown, held after an idle meal. It used to answer the fourth click at the work
        // table, where it cut away from her bowl; it belongs with the onigiri, so it lives here now.
        .mealFrown: ActionSpec(duration: 2.4, priority: 28, artwork: .eating, cooldown: 180,
                               globalRest: 180, usesReactionArt: true, frames: .still(0)),
    ]
}

/// The break after a round of work has a form for each season: flower-viewing dumplings in spring,
/// shaved ice in summer, a roasted sweet potato in autumn and the kotatsu in winter. Each is the
/// tea break's scene redrawn, and each is only sometimes chosen over the plain cup of tea.
enum SeasonalBreak: String, CaseIterable {
    case dango, ice, potato, kotatsu
    /// Not a season: the evening drink, a flask of sake at the tea table, from seven until midnight in any month.
    case sake
    var months: Set<Int> {
        switch self {
        case .dango: return [3, 4, 5]
        case .ice: return [6, 7, 8]
        case .potato: return [9, 10, 11]
        case .kotatsu: return [12, 1, 2]
        case .sake: return []
        }
    }
    var artwork: PetArtwork {
        switch self {
        case .dango: return .breakDango
        case .ice: return .breakIce
        case .potato: return .breakPotato
        case .kotatsu: return .kotatsu
        case .sake: return .breakSake
        }
    }
    var node: String { rawValue + "_break" }
    /// How often the season's own break is chosen over the tea when a round ends. The cold keeps
    /// her in the kotatsu more often than the dumplings keep her from her tea.
    var chance: Double {
        switch self {
        case .kotatsu: return 0.7
        case .ice: return 0.6
        case .dango, .potato: return 0.5
        case .sake: return 0.4
        }
    }
    static func inSeason(_ clock: PetClock) -> SeasonalBreak? { allCases.first { $0.months.contains(clock.month) } }
}

/// The paper fortune a visitor draws at the shrine, once a day.
enum Fortune: String, CaseIterable {
    case daikichi, chukichi, shokichi, suekichi, kyo
    var name: String {
        switch self {
        case .daikichi: return "大吉"
        case .chukichi: return "中吉"
        case .shokichi: return "小吉"
        case .suekichi: return "末吉"
        case .kyo: return "凶"
        }
    }
    /// Chances in the order of `allCases`. Over the New Year the box is kinder, as shrine boxes are.
    static func weights(newYear: Bool) -> [Double] { newYear ? [0.25, 0.30, 0.25, 0.15, 0.05] : [0.12, 0.25, 0.30, 0.20, 0.13] }
    static func draw(roll: Double, newYear: Bool) -> Fortune {
        var cumulative = 0.0
        for (fortune, weight) in zip(allCases, weights(newYear: newYear)) {
            cumulative += weight
            if roll < cumulative { return fortune }
        }
        return .kyo
    }
}

/// Every chance she takes outside the idle pool, in one table. Each is rolled once, at one moment, from its own
/// injectable source, and traced with the probability it really had. The pleasant surprises — the season's break,
/// the evening sake and a guest — lean on the day's fortune: more likely on a 大吉 day, less on a 凶 day, as if the
/// slip meant it. Setbacks and the orbs keep their figures whatever the slip says. The idle pool keeps its own
/// weights and single draw (`PoolEntry`), and the slip itself is drawn by `Fortune`.
enum Chance: String, CaseIterable {
    /// When a round ends: the season's own break instead of the tea (its figure is `SeasonalBreak.chance`).
    case season
    /// When a round ends in the evening: the sake first (`SeasonalBreak.sake.chance`).
    case sake
    /// When the work grows to four tasks: the yin-yang orbs come out (`PetBehavior.orbChance`; five tasks are certain).
    case orbs
    /// When work restarts soon after one setback: the talismans (`PetBehavior.rebattleChance`; two in a row are certain).
    case rebattle
    /// When a break begins, by day, once a day: Marisa drops by (`PetBehavior.guestChance`).
    case guest
    /// When she stands up after a long sitting in the small hours: a yawn instead of the stretch (`PetBehavior.sleepyStandUpChance`).
    case sleepyStandUp
    var followsLuck: Bool { [.season, .sake, .guest].contains(self) }
    /// How much the day's slip leans on the pleasant surprises. No slip drawn today is an ordinary day.
    static func luck(_ fortune: Fortune?) -> Double {
        switch fortune {
        case .daikichi: return 1.4
        case .chukichi: return 1.2
        case .suekichi: return 0.9
        case .kyo: return 0.7
        case .shokichi, nil: return 1.0
        }
    }
    /// The probability this chance really has today; never certain, so even a 大吉 day keeps some surprise.
    func probability(_ base: Double, fortune: Fortune?) -> Double { followsLuck ? min(0.95, base * Chance.luck(fortune)) : base }
}

/// What Reimu is visibly doing at the moment she is clicked. A reaction's words are chosen
/// from this, so she never says "let me finish eating" while standing, or cuts away from
/// her bowl to answer a poke.
enum PetScene: Hashable {
    case idle, working, waiting, meal, slouch
    /// The cup of tea at the low table after a round of work.
    case tea
    /// The same break in its seasonal form (in winter: tucked into the kotatsu with a mandarin orange).
    case seasonal(SeasonalBreak)
    static let kotatsu = PetScene.seasonal(.kotatsu)
    case tier(Int)

    var isEating: Bool {
        if case .tier = self { return true }
        return self == .meal
    }
    /// The seated work-eating clip this scene keeps on screen during a light reaction.
    var heldArtwork: PetArtwork? {
        if self == .tea { return .teaBreak }
        if case .seasonal(let kind) = self { return kind.artwork }
        guard case .tier(let tier) = self else { return nil }
        return [1: .workEatingTier1, 2: .workEatingTier2, 3: .workEatingTier3,
                4: .workEatingTier4, 5: .workEatingTier5][tier]
    }
    var heldFrameCount: Int {
        if case .tier(2) = self { return 16 }
        if self == .tea { return 48 }
        if case .seasonal = self { return 48 }
        return 24
    }
}

/// Wall-clock facts a line may depend on. The host supplies them; pure logic tests leave
/// the clock out and get the season-free lines.
struct PetClock {
    let hour: Int, month: Int, day: Int
    var isNewYear: Bool { month == 1 && day <= 3 }
    /// Late night and early morning, when she would rather be asleep.
    var isSleepy: Bool { hour >= 23 || hour <= 7 }
    /// December to February: the break after work moves from the tea table into the kotatsu.
    var isWinter: Bool { month == 12 || month <= 2 }
    /// From seven until midnight: the hours of the evening drink.
    var isEvening: Bool { hour >= 19 }
}

/// Something that really happened to the observed work, which she remarks on once.
enum PetEvent: String {
    case greeting, workStarted, workGrew, workPeak, workEased
    case roundEnded, needsInput, failed, interrupted, longWork
    /// The yin-yang orbs have just come out beside her: the work has grown to four tasks or more.
    case orbs
    /// The observed work has been waiting for the user for a while, and for a long while.
    case waitNag, waitLong
}

/// Reaction lines per scene. Several lines rotate in order; no random draw is consumed, so
/// the autonomy pool's sampling sequence is untouched.
enum PetLines {
    // Written in Hakurei Reimu's voice: an easygoing shrine maiden who would rather drink tea
    // than work, counts every donation, and treats incident-solving as a chore with a meal
    // at the end. Lines are original and at most nine characters so the bubble fits 160 px.
    static let notice: [PetScene: [String]] = [
        .idle: ["嗯？来参拜的？", "赛钱箱在那边哦", "今天也没人参拜", "有事？没事喝茶",
                "要退治妖怪吗？", "直觉说你很闲"],
        .working: ["异变处理中，别吵", "忙着呢，等会儿", "退治完再说"],
        .waiting: ["那边等你确认哦", "你不点头我不动", "快去看看啦"],
        .meal: ["嗯？供品还没吃完", "吃饭时别搭话"],
        .slouch: ["偷个懒，别声张", "巫女也要休息"],
        .tea: ["嗯？喝茶呢", "要来一杯吗？", "茶是刚泡的"],
        .kotatsu: ["嗯？剥蜜柑呢", "被炉里最暖和", "要来一瓣吗？"],
        .seasonal(.dango): ["嗯？吃团子呢", "花见团子，三色的", "要来一串吗？"],
        .seasonal(.ice): ["嗯？吃刨冰呢", "草莓味的", "要来一口吗？"],
        .seasonal(.potato): ["嗯？吃红薯呢", "落叶烤的，香吧", "要掰一半吗？"],
        .seasonal(.sake): ["嗯？喝酒呢", "这酒是别人送的", "你也喝一杯？"],
        .tier(1): ["就一个饭团…唉", "香火钱要是多点", "省着点吃吧"],
        .tier(2): ["嗯？等我咽下去", "饭团是自己捏的", "梅干馅的，不给"],
        .tier(3): ["有饭吃就是好日子", "配茶刚刚好", "白饭最实在"],
        .tier(4): ["吸溜…嗯？", "这面是别人请的", "汤也要喝完"],
        .tier(5): ["这顿算异变报酬", "好吃！嗯？", "天天吃肉倒不错"],
    ]
    static let poke: [PetScene: [String]] = [
        .idle: ["戳我可不灵验哦", "先投香火钱再戳", "我可不是许愿池", "戳一下，一百日元"],
        .working: ["别闹，正忙着呢", "想被一起退治？"],
        .waiting: ["先去确认啦", "戳我也没用哦"],
        .meal: ["别戳，会噎到", "供品不分你"],
        .slouch: ["我还没歇够呢"],
        .tea: ["茶要洒了啦", "别碰，烫"],
        .kotatsu: ["别掀被子，冷", "蜜柑不分你"],
        .seasonal(.dango): ["别碰，团子要掉", "这串不给"],
        .seasonal(.ice): ["别碰，要化了", "嘶…冰得头疼"],
        .seasonal(.potato): ["烫！别碰", "红薯不分你"],
        .seasonal(.sake): ["酒要洒了啦", "这壶不分你"],
        .tier(1): ["别戳，饭团就一个", "掉了你赔啊"],
        .tier(2): ["饭团要掉啦", "别晃，海苔要掉"],
        .tier(3): ["别戳，饭要洒了", "别闹，筷子要掉"],
        .tier(4): ["面汤要洒了！", "汤要溅到衣服上了"],
        .tier(5): ["别抢我的肉！", "这顿没你的份"],
    ]
    /// The third click. While she eats the words stay with the meal, whatever is in the bowl.
    static let stare: [PetScene: [String]] = [
        .idle: ["……你很闲吗", "盯——", "再戳要收钱了"],
        .working: ["……说了在忙"],
        .waiting: ["……先去确认"],
        .meal: ["……让我好好吃", "……吃饭最大"],
        .slouch: ["……别吵我偷懒"],
        .tea: ["……让我喝完"],
        .kotatsu: ["……不想出来"],
        .seasonal(.dango): ["……比起花更想吃"],
        .seasonal(.ice): ["……化了你赔"],
        .seasonal(.potato): ["……让我吃完"],
        .seasonal(.sake): ["……没醉，别看"],
    ]
    /// The annoyed drawing is the seated onigiri frown, so its eating line is kept only
    /// where she really was eating.
    static let annoyed: [PetScene: [String]] = [.idle: ["啧，再闹就退治你", "再闹就梦想封印"]]
    static let annoyedEating = ["先让我吃完！", "吃饭都不安生"]
    /// The onigiri frown at the end of an idle meal: nobody clicked, she just caught someone looking.
    static let mealFrown = ["看什么看，没你的", "饭团里没梅干？", "别盯着我吃饭"]
    /// MacOps news, by kind, for the levels info, warn and critical. A kind MacOps adds later falls back to `macopsByLevel`.
    static let macops: [String: [String]] = [
        "quota": ["额度用了不少了", "额度快用完了！", "额度见底了！"],
        "disk": ["磁盘有点挤了", "磁盘快满了！", "磁盘要满了！快！"],
        "session_over": ["有对话该换了", "该换个对话框了", "对话撑不住了！"],
        // Still running, but one task has run the context past the emergency line: finish this step, then wrap up.
        "session_emergency": ["对话快撑满了", "这步做完就收尾！", "对话要爆了！"],
    ]
    static let macopsByLevel = ["有条新消息", "有事要你看看", "出事了！快看！"]
    /// Several at once: one line for the lot.
    static func macopsBatch(_ count: Int, critical: Bool) -> String {
        count > 9 ? (critical ? "好多提醒，有急的！" : "攒了好多提醒！") : (critical ? "\(count)条提醒，有急的！" : "攒了\(count)条提醒")
    }
    /// Dot, the user's cloud agent in the Codex app, left a message: for the levels info, warn and critical. She only
    /// announces it; Dot's own words are in the panel.
    static let dot = ["Dot捎话来了", "Dot有事找你", "Dot说有急事！"]
    static func dotBatch(_ count: Int, critical: Bool) -> String {
        count > 9 ? (critical ? "一堆话，有急的！" : "Dot留了一堆话") : (critical ? "\(count)条话，有急的！" : "Dot留了\(count)条话")
    }
    /// The execution: her last warning while the gohei comes up, the spell's name, and the verdict afterwards.
    static let executionDraw = ["事不过三", "你自找的", "说了别闹"]
    static let executionSpell = "灵符！梦想封印！"
    static let executionDone = ["退治完毕", "这下老实了吧", "哼，收工"]

    // She can fly, so being carried is an indignity rather than a ride.
    static let drag = ["喂，要带我去哪", "我自己会飞啦", "轻点，别晃", "放我下来啦"]
    static let landing = ["站好了", "就这儿吧", "这里风水不错", "新神社选址？"]
    static let feed = ["供品我收下了", "谢了，正好饿了", "下次带点茶来", "香火钱也欢迎"]
    /// Clicked after standing undisturbed for a long while: she had dozed off on her feet.
    static let yawn = ["哈啊…嗯？", "呼啊…有事？", "嗯…睡着了"]
    /// While she sweeps the grounds on her own, and the morning greeting with the broom in hand.
    static let sweep = ["扫完再喝茶", "神社得自己扫", "参道要扫干净"]
    static let sweepGreeting = "早，正扫地呢"
    /// Said as she settles at the table for the night, when a click wakes her, and at daybreak.
    static let nightDoze = ["困了…睡会儿", "夜深了…呼啊", "今天就到这…"]
    static let nightWake = ["嗯…谁啊", "唔…赛钱呢？", "…再睡五分钟"]
    static let morningWake = ["呼啊…天亮了"]
    static let asleep = "呼…"
    /// Standing up from the table after a round of real work, with the stretch.
    static let stretch = ["嗯——舒服", "坐久了，腰酸", "茶也喝完了"]
    /// Standing up after a long sitting in the small hours, she sometimes yawns instead of stretching.
    static let sleepyStandUp = ["呼啊…坐太久了", "困死了…收工", "哈啊…该睡了"]
    /// The winter counterparts, when the break was spent in the kotatsu: the round-end remark and the stretch.
    static let roundEndedSeasonal: [SeasonalBreak: [String]] = [
        .dango: ["收工，赏花去", "告一段落，吃团子", "花开得正好"],
        .ice: ["收工，吃刨冰去", "热死了，先吃冰", "先凉快一下"],
        .potato: ["收工，吃红薯去", "红薯还热着呢", "趁热吃一个"],
        .kotatsu: ["收工，钻被炉", "告一段落，吃蜜柑", "先暖和一会儿"],
        .sake: ["收工，喝一杯", "晚上就该喝酒", "今晚月色不错"],
    ]
    /// The stretch's third line names what she has just finished.
    static let stretchSeasonal: [SeasonalBreak: String] = [
        .dango: "团子吃完了", .ice: "凉快多了", .potato: "红薯吃完了", .kotatsu: "真不想出被炉", .sake: "酒也喝完了",
    ]
    static func stretchLines(after kind: SeasonalBreak?) -> [String] {
        guard let kind else { return stretch }
        return Array(stretch.prefix(2)) + [stretchSeasonal[kind]!]
    }
    static var roundEndedWinter: [String] { roundEndedSeasonal[.kotatsu]! }
    static var stretchWinter: [String] { stretchLines(after: .kotatsu) }
    /// Work restarting soon after a failure: once, and after failing twice or more in a row.
    static let rebattle = ["啧，再来一次", "重来，这次小心", "哼，再战"]
    static let rebattleSerious = ["这次认真了", "梦想封印伺候", "啧，还挺难缠"]
    /// Marisa dropping in on her tea after work. Reimu's word when the guest who never comes in by the gate sits down,
    /// what Marisa asks for, Reimu pouring anyway, Marisa's verdict, and Reimu's word after she has flown off.
    static let guest = ["魔理沙？又来蹭茶", "走正门啊，魔理沙", "我可没备你的份", "又来借东西了？", "来了就坐会儿"]
    static let guestAsks = ["给我满上！", "我的那杯呢？", "路过，顺便喝茶"]
    static let guestPours = ["就这一杯啊", "真拿你没办法", "喝完记得投赛钱"]
    static let guestThanks = ["嗯～这茶不错", "好喝！谢啦", "还是这里的茶香"]
    static let guestBye = ["下次带赛钱来", "来去一阵风", "杯子还没洗呢"]
    /// The work interludes: what she says over each (the talisman while she writes and holds it up, the coins once she
    /// sees how few there are, the doze once she jolts awake), and the doze itself.
    static let interlude: [PetAction: [String]] = [
        .workTalisman: ["多写几张备着", "符不够用了", "写符真费事"],
        .workCoins: ["…才这么点？", "连茶叶都买不起", "就这么几文…"],
        .workDoze: ["没、没睡！", "我醒着呢！", "嗯？到哪儿了？"]]
    static let dozing = "呼……"
    /// Flying back to her corner on her own, when the menu sends her there.
    static let flight = ["我自己飞过去", "回老地方", "嗖——"]
    /// The day's fortune. While she shakes the box she invites the draw; then the slip speaks.
    static let fortuneShake = "来，摇一支签"
    /// Nobody came for a slip today, so she draws her own.
    static let fortuneSelf = "今天自己抽一支"
    static let fortune: [Fortune: [String]] = [
        .daikichi: ["大吉，运气不错", "大吉，记得还愿"],
        .chukichi: ["中吉，还不错嘛", "中吉，稳着来"],
        .shokichi: ["小吉，别太贪心", "小吉，喝口茶吧"],
        .suekichi: ["末吉…慢慢来", "末吉，总比凶强"],
        .kyo: ["凶…系在树上吧", "凶？重抽要加钱"],
    ]
    /// The shrine's tally: every round of real work that ends counts as one visitor today. She
    /// lights up at the first, the fifth and every tenth, and counts them as she nods off at night.
    static func isMilestone(_ visitors: Int) -> Bool { visitors == 1 || visitors == 5 || (visitors >= 10 && visitors % 10 == 0) }
    static func milestone(_ visitors: Int) -> String {
        switch visitors {
        case ...1: return "今天第一位参拜客"
        case 5: return "五位了，难得热闹"
        case 10: return "十位！要发财了"
        case ..<100: return "\(visitors)位！别忘赛钱"
        default: return "多到数不过来了"
        }
    }
    static func nightTally(_ visitors: Int) -> String { visitors < 100 ? "今天来了\(visitors)位…" : "今天来了好多位…" }

    /// What she says when the observed work really changes. A finished round is never
    /// called a success: the observer only knows that it ended.
    static let events: [PetEvent: [String]] = [
        .greeting: ["哟，来了啊"],
        .workStarted: ["又有异变？麻烦", "好吧，开工开工", "委托来了，出发", "早点解决早喝茶", "又来活了？行吧", "先吃口饭再说"],
        .workGrew: ["还加？饭要加量", "委托越来越多了", "又添活？真麻烦", "饭碗都不够用了"],
        .workPeak: ["看来得认真点了"],
        .orbs: ["阴阳玉，出来", "这下得认真了", "人手不够，上"],
        .workEased: ["活少了，省点心", "总算松口气", "少一件是一件"],
        .roundEnded: ["这一轮收工了", "告一段落，喝茶", "收工，泡茶去", "先歇会儿吧"],
        .needsInput: ["喂，等你确认呢", "这个得你来定", "你不点头我不动"],
        .failed: ["啧，出岔子了", "这次不太顺…", "直觉说得重来"],
        .interrupted: ["欸？这就停了？", "半路喊停啊…"],
        .longWork: ["歇会儿喝口茶吧", "坐太久会腰疼哦", "茶都凉了，歇歇"],
        // Still waiting on the user after three minutes, and after ten. Each is said once per wait.
        .waitNag: ["喂，还等着呢", "你倒是点头啊", "确认一下再走"],
        .waitLong: ["再不来我睡了", "还不点头？腿麻了", "要等到什么时候"],
    ]

    /// Said instead of the work-started line between 23:00 and 07:59 (late night and early morning), when work drags her to the table.
    static let workStartedNight = ["这会儿也有异变？", "吃口饭都不清静", "折腾我，赛钱呢？", "困…好吧，开工"]

    static func hourLine(_ clock: PetClock) -> String {
        switch clock.hour {
        case 5...10: return "早…茶还没泡呢"
        case 11...13: return "该吃午饭了吧"
        case 14...17: return "下午茶时间到"
        case 18...22: return "天黑了，早点歇"
        default: return "这么晚，妖怪出没"
        }
    }
    /// Dated occasions of the shrine's year, by fixed solar dates (no lunar calendar): Setsubun,
    /// flower viewing, the first tea, the rainy season, Tanabata, the summer festival, moon viewing,
    /// the year-end cleaning and New Year's Eve.
    static let occasions: [(month: Int, days: ClosedRange<Int>, line: String)] = [
        (2, 2...4, "撒豆子？萃香要哭"),
        (3, 25...31, "又要办赏花宴了"), (4, 1...10, "又要办赏花宴了"),
        (5, 1...10, "新茶上市了"),
        (6, 10...30, "梅雨，赛钱箱潮了"),
        (7, 7...7, "七夕？许愿先投钱"),
        (8, 10...20, "夏祭能赚香火钱"),
        (9, 10...25, "赏月团子备好了"),
        (12, 25...30, "大扫除，真麻烦"),
        (12, 31...31, "明天该有香火钱吧"),
    ]
    static func occasionLine(_ clock: PetClock) -> String? {
        occasions.first { $0.month == clock.month && $0.days.contains(clock.day) }?.line
    }
    static func seasonLine(_ clock: PetClock) -> String {
        if clock.isNewYear { return "新年参拜这边请" }
        switch clock.month {
        case 3...5: return "樱花开了，赏花去"
        case 6...8: return "好热…想吃刨冰"
        case 9...11: return "落叶又得扫了"
        default: return "好冷，想钻被炉"
        }
    }
    static func greeting(_ clock: PetClock) -> String {
        if clock.isNewYear { return "新年好！来参拜" }
        switch clock.hour {
        case 5...10: return "早，先泡壶茶"
        case 11...13: return "中午好，吃了吗"
        case 14...17: return "下午好，喝茶吗"
        case 18...22: return "晚上好，还忙啊"
        default: return "这么晚还不睡？"
        }
    }
    /// Every line the bubble can show, for the length gate.
    static var all: [String] {
        let clocks = (0..<24).map { PetClock(hour: $0, month: 1 + $0 % 12, day: 15) }
            + [PetClock(hour: 9, month: 1, day: 1)]
        // Built in pieces: one long chain of + is more than the type checker will take.
        var lines = [String]()
        for table in [notice, poke, stare, annoyed] { lines += table.values.joined() }
        lines += annoyedEating + drag + landing + feed + yawn + stretch + sleepyStandUp
        lines += roundEndedSeasonal.values.joined()
        lines += stretchSeasonal.values
        lines += executionDraw + [executionSpell] + executionDone + mealFrown
        lines += macops.values.joined() + macopsByLevel
        lines += [2, 9, 10, 42].flatMap { [macopsBatch($0, critical: false), macopsBatch($0, critical: true)] }
        lines += dot + [2, 9, 10, 42].flatMap { [dotBatch($0, critical: false), dotBatch($0, critical: true)] }
        lines += [fortuneShake, fortuneSelf] + rebattle + rebattleSerious + flight + guest + guestAsks + guestPours + guestThanks + guestBye
        lines += PetAction.interludes.flatMap { interlude[$0]! } + [dozing]
        lines += fortune.values.joined()
        lines += [1, 5, 10, 20, 90, 100, 250].map(milestone)
        lines += [1, 9, 42, 99, 100].map(nightTally)
        lines += occasions.map(\.line)
        lines += nightDoze + nightWake + morningWake + [asleep] + sweep + [sweepGreeting]
        lines += events.values.joined() + workStartedNight
        for clock in clocks { lines += [hourLine(clock), seasonLine(clock), greeting(clock)] }
        return lines
    }

    static func lines(for action: PetAction, scene: PetScene, clock: PetClock? = nil) -> [String] {
        switch action {
        case .notice:
            // Standing around the shrine is when she notices the hour and the season.
            // On a dated occasion that line joins the rotation too.
            if scene == .idle, let clock {
                return notice[.idle]! + [hourLine(clock), seasonLine(clock)] + (occasionLine(clock).map { [$0] } ?? [])
            }
            return notice[scene] ?? notice[.idle]!
        case .poke: return poke[scene] ?? poke[.idle]!
        case .stare: return stare[scene] ?? (scene.isEating ? stare[.meal]! : stare[.idle]!)
        case .annoyed: return scene.isEating ? annoyedEating : annoyed[.idle]!
        case .feed: return feed
        case .landing: return landing
        default: return []
        }
    }
    static func line(for action: PetAction, scene: PetScene, turn: Int, clock: PetClock? = nil) -> String? {
        let lines = lines(for: action, scene: scene, clock: clock)
        return lines.isEmpty ? nil : lines[turn % lines.count]
    }
    static func line(for event: PetEvent, turn: Int, clock: PetClock? = nil) -> String? {
        if event == .greeting, let clock { return greeting(clock) }
        guard let lines = events[event], !lines.isEmpty else { return nil }
        return lines[turn % lines.count]
    }
    /// The eyelid beat that goes with a remark while the standing drawing is on screen:
    /// 96 is the half-lidded pose, 97 the closed one, 0 the open base.
    static func beat(for event: PetEvent) -> FramePlan? {
        switch event {
        case .roundEnded: // eyes close for a long breath out
            return .table([96, 96] + Array(repeating: 97, count: 14) + [96, 96, 0], fps: 20)
        case .needsInput: // two quick blinks, the same pulse as a poke
            return .table([96, 97, 98, 99, 100, 0, 0, 0, 96, 97, 98, 99, 100, 0], fps: 20)
        case .failed, .interrupted: // a wince
            return .table(Array(repeating: 97, count: 16) + [96, 96, 0], fps: 20)
        default: return nil
        }
    }
}

/// One weighted outcome of an autonomy tick. Weights are absolute probabilities and
/// deliberately do not sum to 1: the remainder is Reimu doing nothing, which stays
/// the most likely outcome of every tick.
struct PoolEntry {
    let action: PetAction
    let weight: Double
    let minimumQuiet: Double
    /// Overrides the action's own `then` for this outcome.
    let then: PetAction?
    /// Extra eligibility beyond the observed-idle gate and the per-action cooldown.
    let requires: (String) -> Bool

    init(action: PetAction, weight: Double, minimumQuiet: Double = 0, then: PetAction? = nil,
         requires: @escaping (String) -> Bool = { _ in true }) {
        self.minimumQuiet = minimumQuiet
        self.action = action; self.weight = weight; self.then = then; self.requires = requires
    }

    /// The approved meal keeps its 25% total. Splitting that same 25% into a plain meal and
    /// a meal that trails off into a chewing pause adds a beat without making Reimu eat more
    /// often, and costs no extra random draw.
    static let production: [PoolEntry] = [
        PoolEntry(action: .idleMeal, weight: 0.10),
        // A third of the plain meals end in the onigiri frown (2026-11-12); the meals' 25% total is unchanged.
        PoolEntry(action: .idleMeal, weight: 0.05, then: .mealFrown),
        PoolEntry(action: .idleMeal, weight: 0.10, then: .pauseChew),
        PoolEntry(action: .tableSlouch, weight: 0.05, minimumQuiet: 180),
        // Appended last, so the meals and the slouch keep exactly the draws they had.
        PoolEntry(action: .sweep, weight: 0.06, minimumQuiet: 120),
    ]
}

final class PetBehavior {
    private(set) var base = "disconnected"
    private(set) var activeTaskCount = 0
    private(set) var displayedFoodTier = 0
    private(set) var action: PetAction?
    private(set) var dragging = false
    private var baseStarted: Double
    private var pendingFoodTier: Int?
    private var pendingTierBoundary = Double.infinity
    private var actionStarted = 0.0
    private var lastClick = -Double.infinity
    private var clickCount = 0
    private var clickBlockedUntil = -Double.infinity
    /// Scene and words of the current click reaction, fixed when it starts.
    private var reactionScene = PetScene.idle
    private var reactionLine: String?
    /// The execution's first and last words, chosen when it starts; the spell's name sits between them.
    private var executionLines = ("", "")
    /// Each list rotates on its own counter, so every scene starts from its first line.
    private var lineTurns = [String: Int]()
    private var dragLine = PetLines.drag[0]
    /// Off for pure logic tests; the host turns it on. A remark is words over whatever she
    /// is already doing — it never starts an action, moves a loop or resets the quiet clock.
    var remarksEnabled = false
    var clock: (() -> PetClock)?
    private var remark: (text: String, started: Double, until: Double, beat: FramePlan?)?
    private var lastRemark = -Double.infinity
    private var workBegan = Double.infinity
    private var workEnded = -Double.infinity
    private var busySince = Double.infinity
    /// Work tiers whose artwork the host last reported as loadable.
    private var visibleWorkTiers: Set<Int> = [2]
    /// True from the moment a round of work ends until the base moves on: she stays at the
    /// table with a cup of tea instead of standing up at once.
    private var teaBreak = false
    private var teaVisible = false
    private var yawnVisible = false
    private var goheiVisible = false
    private var sweepVisible = false
    private var stretchVisible = false
    /// Seasonal breaks whose drawings the host last reported as loadable.
    private var seasonalVisible = Set<SeasonalBreak>()
    /// The form picked when the last round ended; nil is the plain tea.
    private var chosenBreak: SeasonalBreak?
    /// The seasonal break on screen (or just left): the pick, while its drawings are still there.
    private var activeBreak: SeasonalBreak? { chosenBreak.flatMap { seasonalVisible.contains($0) ? $0 : nil } }
    private let breakUnit: () -> Double
    /// When a round ends, one roll decides the break. In the evening its first part is the sake;
    /// what is left of it is stretched over the season's own break with its chance, and the rest is the tea.
    private func chooseBreak() -> SeasonalBreak? {
        guard let clock = clock?() else { return nil }
        let season = SeasonalBreak.inSeason(clock).flatMap { seasonalVisible.contains($0) ? $0 : nil }
        let evening = clock.isEvening && seasonalVisible.contains(.sake)
        guard season != nil || evening else { return nil }
        let roll = breakUnit(), luck = todayFortune()
        let sake = Chance.sake.probability(SeasonalBreak.sake.chance, fortune: luck)
        let seasonal = season.map { Chance.season.probability($0.chance, fortune: luck) }
        var picked: SeasonalBreak?
        if evening && roll < sake { picked = .sake }
        else if let season, let seasonal, (evening ? (roll - sake) / (1 - sake) : roll) < seasonal { picked = season }
        trace("break", ["season": season?.rawValue ?? "none", "evening": evening ? "true" : "false", "roll": PetBehavior.seconds(roll), "picked": picked?.rawValue ?? "tea",
                        "p_sake": evening ? PetBehavior.seconds(sake) : "-", "p_season": seasonal.map(PetBehavior.seconds) ?? "-", "luck": luck?.rawValue ?? "none"])
        return picked
    }
    private var delightVisible = false
    /// Rounds of real work that ended today; the day is month * 100 + day from the host's clock.
    private var visitors = 0
    private var tallyDay = 0
    /// The milestone count she has yet to light up about, once she is on her feet again.
    private var delightPending: Int?
    /// The host persists the tally through this, so a relaunch does not empty the box.
    var onTally: ((_ day: Int, _ visitors: Int) -> Void)?
    private var omikujiVisible = false
    private var rebattleVisible = false
    private var orbsVisible = false
    /// True while the yin-yang orbs are out: decided when the work grows to four tasks or more.
    private(set) var orbsOut = false
    /// Words that stay until the user answers them (Dot left a message). They fill the silence: shown whenever she has
    /// nothing else to say and is awake, and they never change what she is doing. The host sets and clears them.
    /// An errand of the user's own waits on them (the 1.60 Skydive preview). While the observed work is quiet she
    /// waits as she does for any request: chin in her hands. It is never counted as work and changes no timer.
    var errandWaiting = false
    private var waitingOnUser: Bool { base == "needs_input" || (errandWaiting && ["idle", "round_ended"].contains(base)) }
    var standingNotice: String? {
        didSet { if standingNotice != oldValue { trace("notice", ["line": standingNotice ?? "", "up": standingNotice == nil ? "false" : "true"]) } }
    }
    /// When the orbs were last drawn after not being drawn, for the fade-in.
    private var orbsShownSince: Double?
    /// At four tasks they come out half the time; at five, always.
    static let orbChance = 0.5
    /// The orbs' loop turns once in 48 frames at 10 fps (the package's 49th frame repeats the first).
    static let orbLoopFrames = 48
    private let orbUnit: () -> Double
    /// Light work, now and then: one of three interludes at the table instead of the meal. Rolled once a minute from
    /// 90 s into the work, at one to three tasks only (four or more and she is too busy eating), four minutes apart.
    private var interludeVisible = false
    private var nextInterlude = Double.infinity
    private var interludeLine = ""
    private let interludeUnit: () -> Double
    static let interludeChance = 0.3
    static let interludeFirstAfter = 90.0, interludeRetry = 60.0, interludeGap = 240.0
    static let interludeTiers = 1...3
    /// The first guest: now and then Marisa drops in on the tea after work, gets a cup poured and flies off.
    private var guestVisible = false
    /// When the planned visit starts (nil: nobody is coming this break), how many lines of its script are said,
    /// and Marisa's own line while it is up.
    private var guestAt: Double?
    private var guestSpoken = 0
    private var guestLine: (text: String, until: Double)?
    /// The day (month * 100 + day) of the last visit that was really shown: one a day at most.
    private var guestDay = 0
    private let guestUnit: () -> Double
    /// Rolled once when a break begins, in the daytime and evening only.
    static let guestChance = 0.25
    static let guestHours = 9...21
    /// She arrives a few seconds into the break, once Reimu has the cup in her hands.
    static let guestDelay = 6.0
    var onGuest: ((_ day: Int) -> Void)?
    func restoreGuest(day: Int) { guestDay = day }
    /// Whether a visit was really drawn today (for the menu).
    func guestCameToday() -> Bool { today().map { $0 == guestDay } ?? false }
    /// Failures and interruptions in a row since the last round that ended properly, and when the last one happened.
    private var failStreak = 0
    private var lastFailure = -Double.infinity
    /// Work that restarts within this long after a failure or an interruption counts as trying again.
    static let retryWindow = 600.0
    /// After one failure she draws the talismans most of the time; after two in a row, always.
    static let rebattleChance = 0.7
    private let rebattleUnit: () -> Double
    private var executionVisible = false
    /// When her patience last ran out (the fourth quick click), for the second time in a short while.
    private var lastAnnoyed = -Double.infinity
    /// The fourth quick click ends in the Fantasy Seal now and then; poked that far again soon after, more likely than not.
    static let executionChance = 0.25, executionAgainChance = 0.6, executionAgainWithin = 180.0
    /// Seconds into the execution: the spell is cast, the orbs burst, the job is done.
    static let executionBeats = (spell: 1.0, burst: 2.0, done: 2.5)
    private let executionUnit: () -> Double
    /// True while she flies somewhere on her own rather than being carried.
    private var flying = false
    /// Today's fortune, drawn by the first click of the day on her standing pose.
    private var fortune: Fortune?
    private var fortuneDay = 0
    private let fortuneUnit: () -> Double
    var onFortune: ((_ day: Int, _ fortune: String) -> Void)?
    /// From 23 to 7 a stand-up after work is a yawn this often (when the yawn is drawn); the rest are stretches.
    static let sleepyStandUpChance = 0.5
    private let standUpUnit: () -> Double
    /// A sitting of at least this long earns the stretch when she is back on her feet.
    static let stretchAfterWork = 180.0
    /// When the current sitting began; unlike `busySince` the long-work remark does not move it.
    private var sittingBegan = Double.infinity
    private var stretchEarned = false
    /// When the observed work started waiting for the user, and how many reminders were said.
    private var waitingSince = Double.infinity
    private var waitNags = 0
    static let waitNagAfter = 180.0
    static let waitLongAfter = 600.0
    private var dragStarted = 0.0
    /// Undisturbed standing time after which a click finds her dozing.
    static let dozeAfter = 1200.0
    /// Late at night, with nothing to do and nobody touching her for this long, she goes to sleep.
    static let sleepAfter = 1200.0
    /// Observed states in which nothing is happening, so sleeping is fair.
    static let quietStates: Set<String> = ["idle", "round_ended", "disconnected"]
    private var sleepLine: String?
    /// True while she is falling asleep, asleep, or waking up at the low table.
    var isSleeping: Bool { action == .nightSleep || action == .nightWake }
    /// When the observed work fails she hangs her head and sighs once, then stands again.
    /// Frames index the droop clip's pose table (0 standing, 1 head sinking, 2 lower with the bow
    /// starting to sag, 3 head down with a sigh).
    static let droopPlan = FramePlan.table([0, 1, 1, 2, 2] + Array(repeating: 3, count: 15) + [2, 2, 1, 1, 0], fps: 10)
    static let droopDuration = 2.5
    private var droopStarted = -Double.infinity
    /// The slouch loop shown while the observed work waits for the user: 140 frames at 20 fps.
    static let waitSlouchFrames = 140
    private var pendingChain: PetAction?
    /// Earliest next autonomy tick. Kept under the old name so the log stays readable.
    private(set) var nextMealAttempt: Double
    /// Pool-wide rest after any action that carries a cooldown.
    private(set) var mealBlockedUntil = -Double.infinity
    /// Per-action rest, so one action resting never silences the others.
    private var blockedUntil = [PetAction: Double]()
    private var autonomyEnabled = true
    /// When false, observed idle is plain standing: no self-started meal or slouch. Manual
    /// feeding and every click reaction still work. The host turns it off by default.
    var idleAutonomy = true
    private var slouchAvailable = true
    private var quietStarted: Double
    /// Since when nobody has clicked, fed or carried her and the observed state has not changed.
    private var undisturbedSince: Double
    /// Actions she starts on her own; finishing one is not a disturbance.
    static let selfStarted: Set<PetAction> = [.idleMeal, .pauseChew, .mealFrown, .tableSlouch, .sweep, .stretch, .delight, .sleepyYawn, .selfOmikuji,
                                              .workTalisman, .workCoins, .workDoze]
    private(set) var autonomousEpisodeActive = false
    private let randomUnit: () -> Double
    private let specs: [PetAction: ActionSpec]
    private let pool: [PoolEntry]
    // Observation sink only. It never chooses a pose and stays nil for pure logic tests.
    var onTrace: ((String, [String: String]) -> Void)?

    init(now: Double, randomUnit: @escaping () -> Double = { Double.random(in: 0..<1) },
         specs: [PetAction: ActionSpec] = PetAction.production,
         pool: [PoolEntry] = PoolEntry.production,
         breakUnit: @escaping () -> Double = { Double.random(in: 0..<1) },
         fortuneUnit: @escaping () -> Double = { Double.random(in: 0..<1) },
         rebattleUnit: @escaping () -> Double = { Double.random(in: 0..<1) },
         orbUnit: @escaping () -> Double = { Double.random(in: 0..<1) },
         guestUnit: @escaping () -> Double = { Double.random(in: 0..<1) },
         standUpUnit: @escaping () -> Double = { Double.random(in: 0..<1) },
         interludeUnit: @escaping () -> Double = { Double.random(in: 0..<1) },
         executionUnit: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.interludeUnit = interludeUnit
        self.executionUnit = executionUnit
        self.guestUnit = guestUnit
        self.standUpUnit = standUpUnit
        self.breakUnit = breakUnit
        self.fortuneUnit = fortuneUnit
        self.rebattleUnit = rebattleUnit
        self.orbUnit = orbUnit
        baseStarted = now
        quietStarted = now
        undisturbedSince = now
        nextMealAttempt = now + 60
        self.randomUnit = randomUnit
        self.specs = specs
        self.pool = pool
    }

    /// The date as month * 100 + day, from the host's clock.
    private func today() -> Int? { (clock?()).map { $0.month * 100 + $0.day } }
    private func rollTally() {
        guard let day = today() else { return }
        if day != tallyDay { tallyDay = day; visitors = 0 }
    }
    /// The fortune drawn today, if any. Yesterday's slip is not today's.
    func todayFortune() -> Fortune? { today() == fortuneDay ? fortune : nil }
    func restoreFortune(day: Int, name: String) { fortuneDay = day; fortune = Fortune(rawValue: name) }
    /// Today's visitors so far. A new day starts from zero.
    func visitorCount() -> Int { rollTally(); return visitors }
    /// The host hands back what it saved; a count from another day is dropped at the next look.
    func restoreTally(day: Int, visitors count: Int) { tallyDay = day; visitors = max(0, count) }
    private func countVisitor() {
        rollTally()
        visitors += 1
        delightPending = PetLines.isMilestone(visitors) ? visitors : nil
        onTally?(tallyDay, visitors)
        trace("tally", ["visitors": String(visitors), "milestone": delightPending == nil ? "false" : "true"])
    }

    private func nextTurn(_ key: String) -> Int {
        let turn = lineTurns[key, default: 0]
        lineTurns[key] = turn + 1
        return turn
    }

    /// Says one line about a real event. Routine events keep a two-minute gap so a busy
    /// session does not turn into chatter; the ones that need the user always speak.
    private func say(_ event: PetEvent, now: Double, hold: Double = 2.8) {
        guard remarksEnabled else { return }
        let urgent = [.greeting, .needsInput, .failed, .interrupted, .roundEnded, .longWork, .waitNag, .waitLong].contains(event)
        guard urgent || now - lastRemark >= 120 else { return }
        let turn = nextTurn(event.rawValue)
        // The round-end remark names what she is about to do, so it follows the break that was picked.
        let seasonal = event == .roundEnded ? activeBreak.flatMap { PetLines.roundEndedSeasonal[$0] } : nil
        // Work that starts in the small hours gets its own grumble; it rotates on its own counter.
        let sleepy = clock.map { $0().isSleepy } ?? false
        var text: String? = seasonal.map { $0[turn % $0.count] }
        if text == nil, event == .workStarted, sleepy {
            let night = PetLines.workStartedNight
            text = night[nextTurn("workStarted/night") % night.count]
        }
        if text == nil { text = PetLines.line(for: event, turn: turn, clock: clock?()) }
        guard let text else { return }
        remark = (text, now, now + hold, PetLines.beat(for: event))
        lastRemark = now
        trace("remark", ["event": event.rawValue, "line": text])
    }

    /// The host calls this once after launch. At sleepy hours, standing, she yawns the greeting.
    func greet(now: Double, yawn: Bool = false, sweep: Bool = false) {
        guard remarksEnabled else { return }
        // A morning launch finds her sweeping the grounds.
        if sweep, action == nil, ["idle", "round_ended"].contains(base), !teaBreak, let clock = clock?(), (8...10).contains(clock.hour),
           start(.sweep, now: now) {
            reactionLine = PetLines.sweepGreeting; lastRemark = now
            trace("remark", ["event": PetEvent.greeting.rawValue, "line": PetLines.sweepGreeting, "with": PetAction.sweep.rawValue])
            return
        }
        if yawn, action == nil, ["idle", "round_ended"].contains(base), !teaBreak, let clock = clock?(), clock.isSleepy,
           start(.yawn, now: now) {
            let text = PetLines.greeting(clock)
            reactionLine = text; lastRemark = now
            trace("remark", ["event": PetEvent.greeting.rawValue, "line": text, "with": PetAction.yawn.rawValue])
            return
        }
        say(.greeting, now: now)
    }

    private func spec(_ action: PetAction) -> ActionSpec {
        specs[action] ?? PetAction.production[action]!
    }

    /// Earliest moment an automatic action could be attempted, as seconds from `now`.
    /// Negative means an attempt is already due; eligibility still needs observed idle.
    func mealEta(now: Double) -> Double { max(nextMealAttempt, mealBlockedUntil) - now }
    var autonomySuppressed: Bool { !autonomyEnabled }
    /// Node names that belong to a self-started episode, derived from the pool so a new
    /// outcome shows up in the menu without anyone editing a second list.
    static let autonomousEpisodeNodes: Set<String> = Set(
        PoolEntry.production.flatMap { entry in
            [entry.action.rawValue] + (entry.then.map { [$0.rawValue] } ?? [])
        })
    private func trace(_ kind: String, _ detail: [String: String] = [:]) { onTrace?(kind, detail) }
    private static func seconds(_ value: Double) -> String { String(format: "%.3f", value) }
    static func foodTier(activeTaskCount: Int) -> Int { min(max(activeTaskCount, 0), 5) }

    private var workLoopDuration: Double {
        switch displayedFoodTier {
        case 2: return 1.6
        case 1, 3, 4, 5: return 0 // Only emote symbols move in tiers 1/3/4/5, so every instant is a safe boundary.
        default: return 7.0
        }
    }

    private func nextWorkBoundary(after now: Double) -> Double {
        let duration = workLoopDuration
        if duration == 0 { return now }
        let elapsed = max(0, now - baseStarted)
        let phase = elapsed.truncatingRemainder(dividingBy: duration)
        if phase < 0.000_001 || duration - phase < 0.000_001 { return now }
        return now + duration - phase
    }

    private func commitLatestWorkTier(now: Double) {
        guard base == "working" else { return }
        displayedFoodTier = PetBehavior.foodTier(activeTaskCount: activeTaskCount)
        pendingFoodTier = nil
        pendingTierBoundary = .infinity
        baseStarted = now
    }

    private func commitPendingWorkTierIfReady(now: Double) {
        guard base == "working", action == nil, !dragging,
              let pendingFoodTier, now + 0.000_001 >= pendingTierBoundary else { return }
        displayedFoodTier = pendingFoodTier
        self.pendingFoodTier = nil
        pendingTierBoundary = .infinity
        baseStarted = now
        trace("work_tier", ["tier": String(displayedFoodTier), "reason": "loop_boundary"])
    }

    /// `disturbed` is false when one of her own idle actions simply ran its course: that restarts the
    /// idle pool's quiet clock, but nobody touched her and no work arrived, so it must not keep her awake.
    private func resetQuiet(now: Double, disturbed: Bool = true) {
        quietStarted = now
        if disturbed { undisturbedSince = now }
        nextMealAttempt = max(now + 60, mealBlockedUntil)
    }

    private func finishAction(now: Double, reason: String) {
        // Only a natural end continues an episode; every interruption returns to the base.
        var successor: PetAction?
        let ranItsCourse = action.map { PetBehavior.selfStarted.contains($0) } == true && (reason == "completed" || reason == "max_hold")
        if reason == "completed", let current = action {
            successor = pendingChain ?? spec(current).then
        }
        if let ended = action {
            let limits = spec(ended)
            if limits.cooldown > 0 { blockedUntil[ended] = now + limits.cooldown }
            if limits.globalRest > 0 { mealBlockedUntil = max(mealBlockedUntil, now + limits.globalRest) }
            trace("action_end", ["action": ended.rawValue, "reason": reason,
                                 "elapsed": PetBehavior.seconds(max(0, now - actionStarted))])
        }
        action = nil
        autonomousEpisodeActive = false
        pendingChain = nil
        // A continuation starts from here, so the episode never flashes back to standing.
        if let successor, start(successor, now: now) {
            autonomousEpisodeActive = true
            if successor == .mealFrown { reactionLine = PetLines.mealFrown[nextTurn("meal_frown") % PetLines.mealFrown.count] }
            return
        }
        resetQuiet(now: now, disturbed: !ranItsCourse)
        baseStarted = now // Direct return begins on the approved open-eye standing pose.
        trace("quiet_reset", ["reason": reason, "meal_eta": PetBehavior.seconds(mealEta(now: now))])
    }

    func setBase(_ state: String, now: Double) {
        setWorkStatus(state, activeTaskCount: state == "working" ? activeTaskCount : 0, now: now)
    }

    /// Work truth enters here from `WorkStatus`. The behavior may delay only the visual tier
    /// swap; it never writes back to the observed count.
    func setWorkStatus(_ state: String, activeTaskCount count: Int, now: Double) {
        let normalizedCount = max(0, count)
        if state == base {
            let before = PetBehavior.foodTier(activeTaskCount: activeTaskCount)
            activeTaskCount = normalizedCount
            guard state == "working" else { return }
            let target = PetBehavior.foodTier(activeTaskCount: normalizedCount)
            if summonOrbs(from: before, now: now) { say(.orbs, now: now) }
            else if target > before { say(target == 5 ? .workPeak : .workGrew, now: now) }
            else if target < before && target > 0 { say(.workEased, now: now) }
            if action != nil || dragging {
                commitLatestWorkTier(now: now)
            } else if target == displayedFoodTier {
                pendingFoodTier = nil
                pendingTierBoundary = .infinity
            } else {
                if pendingFoodTier == nil { pendingTierBoundary = nextWorkBoundary(after: now) }
                pendingFoodTier = target
                trace("work_tier_pending", ["from": String(displayedFoodTier), "to": String(target),
                                             "boundary_in": PetBehavior.seconds(max(0, pendingTierBoundary - now))])
            }
            return
        }
        let previous = base
        let tierBefore = previous == "working" ? PetBehavior.foodTier(activeTaskCount: activeTaskCount) : 0
        base = state
        activeTaskCount = normalizedCount
        baseStarted = now
        trace("base", ["from": previous, "to": state])
        let orbsCame = summonOrbs(from: tierBefore, now: now)
        if state == "failed" || (autonomousEpisodeActive && state != "idle") {
            finishAction(now: now, reason: state == "failed" ? "failed" : "left_idle")
        }
        // Real work wakes her at once; no waking animation stands between the user and the state.
        if isSleeping && !PetBehavior.quietStates.contains(state) { finishAction(now: now, reason: "work_woke") }
        pendingFoodTier = nil
        pendingTierBoundary = .infinity
        if state == "working" {
            displayedFoodTier = PetBehavior.foodTier(activeTaskCount: normalizedCount)
            trace("work_tier", ["tier": String(displayedFoodTier), "reason": "entered_working"])
            if previous != "working" { nextInterlude = now + PetBehavior.interludeFirstAfter }
        }
        let hadTea = teaBreak
        teaBreak = state == "round_ended" && previous == "working"
        if teaBreak { chosenBreak = chooseBreak() }
        if guestAt != nil && !teaBreak { trace("guest_visit", ["guest": "marisa", "end": "break_over"]) }
        guestAt = teaBreak ? planGuest(now: now) : nil; guestSpoken = 0; guestLine = nil
        if state == "needs_input" { waitingSince = now; waitNags = 0 }
        remark(onChangeFrom: previous, to: state, now: now, orbs: orbsCame)
        resetQuiet(now: now)
        // The stretch belongs to the moment she is standing again: when the tea break gives way to
        // idle, or straight after the round where no tea is drawn. Anything else forfeits it.
        // "unknown" (another session has gone silent) is as good as idle here: her own round is over.
        let settled = state == "idle" || state == "unknown"
        if previous == "working" { stretchEarned = state == "round_ended" && now - sittingBegan >= PetBehavior.stretchAfterWork }
        else if !settled { stretchEarned = false; delightPending = nil }
        let standingAgain = (settled && previous == "round_ended" && hadTea) || (state == "round_ended" && !(teaBreak && (teaVisible || activeBreak != nil)))
        // A milestone visitor comes first: she lights up instead of stretching.
        if standingAgain, let count = delightPending {
            delightPending = nil
            if delightVisible, action == nil, !dragging, start(.delight, now: now) {
                stretchEarned = false
                if remarksEnabled {
                    let line = PetLines.milestone(count)
                    reactionLine = line; remark = nil; lastRemark = now
                    trace("remark", ["event": "milestone", "line": line, "with": PetAction.delight.rawValue])
                }
            }
        }
        // Then, if nobody has drawn today's slip, she draws it herself instead of stretching: the day's luck should not
        // depend on someone clicking her first.
        if standingAgain, drawOwnFortune(now: now) { stretchEarned = false }
        if stretchEarned && standingAgain {
            stretchEarned = false
            if sleepyStandUp(now: now) {
            } else if stretchVisible, action == nil, !dragging, start(.stretch, now: now), remarksEnabled {
                let lines = PetLines.stretchLines(after: activeBreak)
                let line = lines[nextTurn("stretch") % lines.count]
                reactionLine = line; remark = nil; lastRemark = now
                trace("remark", ["event": "stretch", "line": line, "with": PetAction.stretch.rawValue])
            }
        } else if (action == .stretch || action == .delight || action == .sleepyYawn || action == .selfOmikuji) && !settled && state != "round_ended" {
            finishAction(now: now, reason: "left_idle")
        }
        // A reaction returns to this newly selected base when it ends.
    }

    private func remark(onChangeFrom previous: String, to state: String, now: Double, orbs: Bool = false) {
        if previous == "working" { workEnded = now }
        switch state {
        case "working":
            // A sitting that resumes within five minutes is still the same sitting.
            if now - workEnded > 300 { busySince = now; sittingBegan = now }
            workBegan = now
            if tryAgain(now: now) { break }
            if orbs { say(.orbs, now: now) }
            else if previous != "disconnected" { say(.workStarted, now: now) }
        case "round_ended":
            // Only a round she visibly worked through earns a comment.
            // And only such a round counts as a visitor.
            if previous == "working" { failStreak = 0 } // A round that ended properly clears the run of failures.
            if previous == "working" && now - workBegan >= 45 { say(.roundEnded, now: now); countVisitor() }
        case "needs_input": say(.needsInput, now: now)
        case "failed":
            droopStarted = now
            failStreak += 1
            lastFailure = now
            say(.failed, now: now)
        case "interrupted":
            // Work the user stopped half way is a setback too: picking it up again soon is trying again.
            if previous == "working" { failStreak += 1; lastFailure = now; say(.interrupted, now: now) }
        default: break
        }
    }

    /// The observed work has just changed. The orbs come out when it grows into four tasks (by
    /// chance) or five (always), stay while it holds at four or more, and leave when it eases or ends.
    /// Returns true when they have just come out.
    private func summonOrbs(from before: Int, now: Double) -> Bool {
        let tier = base == "working" ? PetBehavior.foodTier(activeTaskCount: activeTaskCount) : 0
        if tier < 4 {
            if orbsOut { orbsOut = false; trace("orbs", ["tier": String(tier), "out": "false"]) }
            return false
        }
        guard !orbsOut, orbsVisible, tier > before else { return false }
        let certain = tier == 5, roll = certain ? 0 : orbUnit(), chance = certain ? 1 : Chance.orbs.probability(PetBehavior.orbChance, fortune: todayFortune())
        orbsOut = certain || roll < chance
        trace("orbs", ["tier": String(tier), "roll": PetBehavior.seconds(roll), "out": orbsOut ? "true" : "false", "p": PetBehavior.seconds(chance)])
        return orbsOut
    }

    /// Standing again after work with no slip drawn today: she draws her own. Returns true when she did.
    private func drawOwnFortune(now: Double) -> Bool {
        guard omikujiVisible, action == nil, !dragging, let clock = clock?(), let day = today(), todayFortune() == nil,
              start(.selfOmikuji, now: now) else { return false }
        let roll = fortuneUnit(), drawn = Fortune.draw(roll: roll, newYear: clock.isNewYear)
        fortune = drawn; fortuneDay = day
        let lines = PetLines.fortune[drawn]!
        reactionLine = lines[nextTurn("fortune/" + drawn.rawValue) % lines.count]
        remark = nil; lastRemark = now
        onFortune?(day, drawn.rawValue)
        trace("fortune", ["fortune": drawn.rawValue, "roll": PetBehavior.seconds(roll), "line": reactionLine ?? "", "by": "self"])
        return true
    }

    /// Standing up after a long sitting in the small hours: half the time a yawn takes the place of the stretch.
    /// Returns true when she yawned. Like the stretch it waits out the stand-up bridge on the standing still.
    private func sleepyStandUp(now: Double) -> Bool {
        guard yawnVisible, action == nil, !dragging, let clock = clock?(), clock.isSleepy else { return false }
        let roll = standUpUnit(), chance = Chance.sleepyStandUp.probability(PetBehavior.sleepyStandUpChance, fortune: todayFortune())
        let picked = roll < chance
        trace("stand_up", ["hour": String(clock.hour), "roll": PetBehavior.seconds(roll), "picked": picked ? "yawn" : "stretch", "p": PetBehavior.seconds(chance)])
        guard picked, start(.sleepyYawn, now: now) else { return false }
        if remarksEnabled {
            let line = PetLines.sleepyStandUp[nextTurn("sleepy_stand_up") % PetLines.sleepyStandUp.count]
            reactionLine = line; remark = nil; lastRemark = now
            trace("remark", ["event": "sleepy_stand_up", "line": line, "with": PetAction.sleepyYawn.rawValue])
        }
        return true
    }

    /// A break has just begun. Once a day at most, by day or in the evening, Marisa may drop by a few seconds into it.
    private func planGuest(now: Double) -> Double? {
        // She sits down at the tea table only: a seasonal break has no seat for her.
        guard guestVisible, activeBreak == nil, let clock = clock?(), PetBehavior.guestHours.contains(clock.hour), let day = today(), day != guestDay else { return nil }
        let luck = todayFortune(), chance = Chance.guest.probability(PetBehavior.guestChance, fortune: luck)
        let roll = guestUnit(), picked = roll < chance
        trace("guest", ["guest": "marisa", "hour": String(clock.hour), "roll": PetBehavior.seconds(roll), "picked": picked ? "true" : "false",
                        "p": PetBehavior.seconds(chance), "luck": luck?.rawValue ?? "none"])
        return picked ? now + PetBehavior.guestDelay : nil
    }

    /// Light work: once a minute from 90 s in, a roll; when it hits, one of the three interludes by the hour (at night she
    /// mostly nods off, by day she mostly writes talismans or counts the offerings). An interlude ends with the work, and
    /// under reduced motion or without its drawings it does not start or is cut.
    private func planInterlude(now: Double, motionAllowed: Bool) {
        if let current = action, PetAction.interludes.contains(current), base != "working" || !motionAllowed || !interludeVisible {
            finishAction(now: now, reason: base != "working" ? "work_over" : (motionAllowed ? "unavailable" : "reduced_motion"))
        }
        guard idleAutonomy, interludeVisible, motionAllowed, base == "working", action == nil, !dragging, now >= nextInterlude,
              PetBehavior.interludeTiers.contains(displayedFoodTier), visibleWorkTiers.contains(displayedFoodTier) else { return }
        let hour = clock?().hour, night = hour.map { $0 >= 23 || $0 < 7 } ?? false
        let roll = interludeUnit(), picked = roll < PetBehavior.interludeChance
        var detail = ["roll": PetBehavior.seconds(roll), "p": PetBehavior.seconds(PetBehavior.interludeChance), "picked": picked ? "true" : "false",
                      "tier": String(displayedFoodTier), "night": night ? "true" : "false"]
        guard picked else { nextInterlude = now + PetBehavior.interludeRetry; trace("work_interlude", detail); return }
        let weights: [(PetAction, Double)] = night ? [(.workDoze, 0.6), (.workTalisman, 0.2), (.workCoins, 0.2)]
                                                   : [(.workTalisman, 0.45), (.workCoins, 0.45), (.workDoze, 0.1)]
        let which = interludeUnit(); var kind = weights[weights.count - 1].0, sum = 0.0
        for (candidate, weight) in weights { sum += weight; if which < sum { kind = candidate; break } }
        nextInterlude = now + PetBehavior.interludeGap
        guard start(kind, now: now) else { return }
        let lines = PetLines.interlude[kind]!
        interludeLine = remarksEnabled ? lines[nextTurn(kind.rawValue) % lines.count] : ""
        detail["kind"] = kind.rawValue; detail["pick"] = PetBehavior.seconds(which)
        trace("work_interlude", detail)
    }

    /// The visit over the tea: the overlay frame, the script of lines, and the end of the visit. While she is there the
    /// tea scene holds still under the overlay, which draws the seated scenes whole.
    /// It needs motion; under reduced motion or without the drawings the planned visit is dropped and the day is not used up.
    private func addGuest(to shown: inout PetPresentation, now: Double, motionAllowed: Bool) {
        guard let at = guestAt, now >= at else { return }
        guard motionAllowed, guestVisible else {
            guestAt = nil; guestLine = nil; trace("guest_visit", ["guest": "marisa", "end": motionAllowed ? "unavailable" : "reduced_motion"]); return
        }
        let t = now - at
        guard let frame = GuestVisit.frame(at: t) else {
            guestAt = nil; trace("guest_visit", ["guest": "marisa", "end": "completed"]); return
        }
        guard shown.artwork == .teaBreak, !shown.usesAnnoyedArt else { return }
        // The first frame really drawn uses up the day.
        if let day = today(), day != guestDay {
            guestDay = day; onGuest?(day)
            trace("guest_visit", ["guest": "marisa", "start": "true"])
        }
        // The two of them take turns; a line whose moment has passed unseen is skipped, not said late.
        while guestSpoken < GuestVisit.script.count, t >= GuestVisit.script[guestSpoken].at {
            let beat = GuestVisit.script[guestSpoken]; guestSpoken += 1
            guard remarksEnabled, t < beat.until else { continue }
            let line = beat.lines[nextTurn(beat.key) % beat.lines.count]
            switch beat.by {
            case .reimu: remark = (line, now, at + beat.until, nil); lastRemark = now
            case .marisa: guestLine = (line, at + beat.until)
            }
            trace("remark", ["event": beat.key, "line": line, "by": beat.by.rawValue])
        }
        var held = PetPresentation(node: shown.node, frame: 0, caption: shown.caption, wantsAnimation: true, artwork: .teaBreak)
        held.guestFrame = frame
        if let words = guestLine, now < words.until, shown.caption.isEmpty { held.guestLine = words.text }
        shown = held
    }

    /// Work has just restarted. Soon after a failure she draws her talismans instead of sitting
    /// straight down: by chance after one failure, for certain after two or more in a row.
    private func tryAgain(now: Double) -> Bool {
        guard failStreak > 0, now - lastFailure <= PetBehavior.retryWindow else { return false }
        lastFailure = -.infinity // Only the first restart after a failure is the retry.
        guard rebattleVisible, action == nil, !dragging else { return false }
        let serious = failStreak >= 2, roll = serious ? 0 : rebattleUnit()
        let chance = serious ? 1 : Chance.rebattle.probability(PetBehavior.rebattleChance, fortune: todayFortune())
        let picked = serious || roll < chance
        trace("rebattle", ["streak": String(failStreak), "roll": PetBehavior.seconds(roll), "picked": picked ? "true" : "false", "p": PetBehavior.seconds(chance)])
        guard picked, start(.rebattle, now: now) else { return false }
        let lines = serious ? PetLines.rebattleSerious : PetLines.rebattle
        reactionLine = remarksEnabled ? lines[nextTurn(serious ? "rebattle_serious" : "rebattle") % lines.count] : nil
        remark = nil; lastRemark = now
        return true
    }

    private func currentRemark(now: Double) -> (text: String, frame: Int?)? {
        if base == "working" && now - busySince >= 3000 {
            busySince = now
            say(.longWork, now: now, hold: 4)
        }
        // Left waiting, she reminds the user twice and then lets it be.
        if base == "needs_input" {
            if waitNags == 0 && now - waitingSince >= PetBehavior.waitNagAfter { waitNags = 1; say(.waitNag, now: now, hold: 4) }
            else if waitNags == 1 && now - waitingSince >= PetBehavior.waitLongAfter { waitNags = 2; say(.waitLong, now: now, hold: 4) }
        }
        guard let remark, now < remark.until else { self.remark = nil; return nil }
        return (remark.text, remark.beat?.index(at: now - remark.started))
    }

    private func expire(now: Double) {
        guard let current = action else { return }
        let limits = spec(current)
        if let duration = limits.duration {
            if now >= actionStarted + duration { finishAction(now: now, reason: "completed") }
        } else if let hold = limits.maxHold, now >= actionStarted + hold {
            finishAction(now: now, reason: "max_hold")
        }
    }

    @discardableResult
    private func start(_ next: PetAction, now: Double) -> Bool {
        expire(now: now)
        guard base != "failed", !dragging else { return false }
        if let current = action {
            if spec(current).locked || spec(current).priority >= spec(next).priority { return false }
            finishAction(now: now, reason: "preempted_by_" + next.rawValue)
        }
        // Returning from a high-priority action must use the newest count, never the tier
        // that happened to be visible before the interruption.
        commitLatestWorkTier(now: now)
        action = next
        actionStarted = now
        reactionLine = nil
        trace("action_start", ["action": next.rawValue, "base": base,
                               "duration": PetBehavior.seconds(spec(next).duration ?? 0)])
        return true
    }

    /// MacOps has news for the user (`level` 0 info, 1 warn, 2 critical). Standing with nothing going on, a warning brings out
    /// the gohei; anywhere else she says it over what she is doing, so the scene never changes for it. A warning wakes her
    /// from night sleep. It is not a work remark: the remark switch does not silence it.
    /// Messages from Dot come the same way, under their own trace name (`source`).
    func alert(_ line: String, level: Int, now: Double, source: String = "macops") {
        expire(now: now)
        let hold = level >= 1 ? 8.0 : 5.0
        var shown = "remark"
        if isSleeping {
            guard level >= 1 else { trace(source + "_alert", ["level": String(level), "line": line, "shown": "asleep"]); return }
            clickCount = 0; wake(now: now, line: line); shown = "wake"
        } else if level >= 1, currentScene() == .idle, action == nil, goheiVisible, ["idle", "round_ended"].contains(base), !dragging,
                  start(.gohei, now: now) {
            reactionScene = .idle; reactionLine = line; shown = "gohei"
        }
        remark = (line, now, now + hold, nil)
        lastRemark = now
        trace(source + "_alert", ["level": String(level), "line": line, "shown": shown])
    }

    private func wake(now: Double, line: String?) {
        if start(.nightWake, now: now) { reactionLine = line; remark = nil }
    }

    /// Falling asleep, daybreak, and the switch being turned off. Called once per presentation.
    private func updateNightSleep(now: Double, allowed: Bool) {
        if isSleeping {
            if !allowed { finishAction(now: now, reason: "sleep_unavailable"); return }
            if action == .nightSleep, let clock = clock?(), !clock.isSleepy {
                wake(now: now, line: remarksEnabled ? PetLines.morningWake[nextTurn("morning_wake") % PetLines.morningWake.count] : nil)
            }
            return
        }
        guard allowed, action == nil, !dragging, PetBehavior.quietStates.contains(base),
              now - undisturbedSince >= PetBehavior.sleepAfter, let clock = clock?(), clock.isSleepy,
              start(.nightSleep, now: now) else { return }
        // With visitors today she counts them as she nods off; on an empty day the usual words.
        let today = visitorCount()
        sleepLine = today > 0 ? PetLines.nightTally(today) : PetLines.nightDoze[nextTurn("night_doze") % PetLines.nightDoze.count]
        trace("night_sleep", ["hour": String(clock.hour), "base": base])
    }

    func previewSleepChain(now: Double) {
        resetQuiet(now: now)
        _ = start(.sleepChainPreview, now: now)
    }

    func previewSleep(now: Double) {
        resetQuiet(now: now)
        _ = start(.sleepPreview, now: now)
    }

    func previewSlouch(now: Double) {
        resetQuiet(now: now)
        _ = start(.tableSlouch, now: now)
    }

    func click(now: Double) {
        expire(now: now)
        let undisturbed = now - quietStarted
        resetQuiet(now: now)
        guard !dragging, base != "failed", now >= clickBlockedUntil else { return }
        if let current = action, spec(current).locked { return }
        if isSleeping {
            // A click wakes her; while she is already getting up it changes nothing.
            clickCount = 0
            if action == .nightSleep { wake(now: now, line: PetLines.nightWake[nextTurn("night_wake") % PetLines.nightWake.count]) }
            return
        }
        clickCount = now - lastClick <= 0.5 ? min(4, clickCount + 1) : 1
        lastClick = now
        let next: PetAction = clickCount >= 4 ? .annoyed : clickCount == 3 ? .stare
            : clickCount == 2 ? .poke : .notice
        // A later click escalates a reaction that is already showing; keep the scene she was
        // in before the first click instead of reading the reaction itself.
        let scene = [.notice, .poke, .stare].contains(action) ? reactionScene : currentScene()
        // The first click of the day on her plain standing pose is a visitor asking for a fortune.
        if next == .notice, scene == .idle, action == nil, omikujiVisible, ["idle", "round_ended"].contains(base),
           let clock = clock?(), let day = today(), todayFortune() == nil, start(.omikuji, now: now) {
            let roll = fortuneUnit(), drawn = Fortune.draw(roll: roll, newYear: clock.isNewYear)
            fortune = drawn; fortuneDay = day
            reactionScene = scene
            remark = nil
            let lines = PetLines.fortune[drawn]!
            reactionLine = lines[nextTurn("fortune/" + drawn.rawValue) % lines.count]
            clickCount = 0
            onFortune?(day, drawn.rawValue)
            trace("fortune", ["fortune": drawn.rawValue, "roll": PetBehavior.seconds(roll), "line": reactionLine ?? "", "by": "click"])
            return
        }
        // A first click on her plain standing pose may find her sleepy instead of alert: after a
        // long undisturbed stand, or when the line she is about to say is the late-hour one.
        var yawned: String?
        if next == .notice, scene == .idle, action == nil, yawnVisible, ["idle", "round_ended"].contains(base) {
            let key = "\(PetAction.notice.rawValue)/\(scene)"
            if undisturbed >= PetBehavior.dozeAfter {
                yawned = PetLines.yawn[nextTurn("yawn") % PetLines.yawn.count]
            } else if let clock = clock?(), clock.isSleepy {
                let lines = PetLines.lines(for: .notice, scene: scene, clock: clock)
                if lines[lineTurns[key, default: 0] % lines.count] == PetLines.hourLine(clock) {
                    yawned = lines[nextTurn(key) % lines.count]
                }
            }
        }
        // Standing, the fourth click draws the gohei instead of the seated onigiri frown; now and then it goes further.
        var shown: PetAction = yawned != nil ? .yawn : (next == .annoyed && scene == .idle && goheiVisible ? .gohei : next)
        if next == .annoyed {
            let again = now - lastAnnoyed <= PetBehavior.executionAgainWithin
            lastAnnoyed = now
            if shown == .gohei, executionVisible {
                let p = again ? PetBehavior.executionAgainChance : PetBehavior.executionChance, roll = executionUnit()
                if roll < p { shown = .execution }
                trace("execution", ["again": again ? "true" : "false", "p": PetBehavior.seconds(p), "roll": PetBehavior.seconds(roll),
                                    "chosen": shown == .execution ? "true" : "false"])
            }
        }
        if start(shown, now: now) {
            reactionScene = scene
            remark = nil // She answers the click; the earlier remark is over.
            let lines = yawned == nil ? PetLines.lines(for: next, scene: scene, clock: clock?()) : []
            reactionLine = yawned ?? (lines.isEmpty ? nil
                : lines[nextTurn("\(next.rawValue)/\(scene)") % lines.count])
            if shown == .execution {
                reactionLine = nil
                executionLines = (PetLines.executionDraw[nextTurn("execution_draw") % PetLines.executionDraw.count],
                                  PetLines.executionDone[nextTurn("execution_done") % PetLines.executionDone.count])
            }
            if next == .annoyed {
                clickBlockedUntil = now + (spec(shown).duration ?? 0) + 2
                clickCount = 0
            }
        }
    }

    /// The scene on screen right now, before any reaction replaces it.
    private func currentScene() -> PetScene {
        if let current = action {
            if [.feed, .idleMeal, .pauseChew, .mealFrown].contains(current) { return .meal }
            if current == .tableSlouch { return .slouch }
        }
        if base == "working" {
            let tier = PetBehavior.foodTier(activeTaskCount: activeTaskCount)
            return (1...5).contains(tier) && visibleWorkTiers.contains(tier) ? .tier(tier) : .working
        }
        if base == "round_ended" && teaBreak, let kind = activeBreak { return .seasonal(kind) }
        if base == "round_ended" && teaBreak && teaVisible { return .tea }
        return waitingOnUser ? .waiting : .idle
    }

    func feed(now: Double) {
        resetQuiet(now: now)
        if start(.feed, now: now) { reactionLine = PetLines.feed[nextTurn("feed") % PetLines.feed.count] }
    }

    func beginDrag(now: Double) {
        finishAction(now: now, reason: "drag") // Physical pointer movement owns the body immediately.
        commitLatestWorkTier(now: now)
        dragging = true
        dragStarted = now
        clickCount = 0
        dragLine = PetLines.drag[nextTurn("drag") % PetLines.drag.count]
    }

    /// The host moves her window somewhere on its own (back to her corner): she flies there with
    /// the floating drawings, in her own words, and lands as after being carried.
    func beginFlight(now: Double) {
        beginDrag(now: now)
        flying = true
        dragLine = PetLines.flight[nextTurn("flight") % PetLines.flight.count]
        trace("flight", ["line": dragLine])
    }
    func endFlight(now: Double) { endDrag(now: now) }

    func endDrag(now: Double) {
        guard dragging else { return }
        resetQuiet(now: now)
        dragging = false
        flying = false
        if start(.landing, now: now) {
            reactionLine = PetLines.landing[nextTurn("landing") % PetLines.landing.count]
        }
    }

    func cancelTransient(now: Double) {
        finishAction(now: now, reason: "cancelled")
        clickCount = 0
    }

    /// One weighted draw decides between doing nothing and one pool outcome, so adding an
    /// outcome never adds a random draw or changes another outcome's probability.
    private func attemptAutonomy(now: Double, slouchAllowed: Bool) {
        // The grounds are swept by daylight: 6:00 to 18:59. Without a clock, any time.
        let sweepHour = (clock?()).map { (6...18).contains($0.hour) } ?? true
        let interval = 30 + 15 * randomUnit()
        nextMealAttempt = now + interval
        let roll = randomUnit()
        var cumulative = 0.0
        var chosen: PoolEntry?
        for entry in pool {
            guard now >= blockedUntil[entry.action] ?? -.infinity, entry.requires(base),
                  now - quietStarted >= entry.minimumQuiet,
                  entry.action != .tableSlouch || slouchAllowed,
                  entry.action != .sweep || (sweepVisible && sweepHour) else { continue }
            // Autumn leaves: she sweeps twice as often from September to November.
            let autumn = entry.action == .sweep && (clock?()).map { (9...11).contains($0.month) } == true
            cumulative += autumn ? entry.weight * 2 : entry.weight
            if roll < cumulative { chosen = entry; break }
        }
        if let chosen {
            pendingChain = chosen.then
            if start(chosen.action, now: now) {
                autonomousEpisodeActive = true
                if chosen.action == .sweep, remarksEnabled { reactionLine = PetLines.sweep[nextTurn("sweep") % PetLines.sweep.count] }
            }
            else { pendingChain = nil }
        }
        var detail = ["roll": PetBehavior.seconds(roll), "hit": chosen != nil ? "true" : "false",
                      "retry_in": PetBehavior.seconds(interval)]
        if let chosen {
            detail["picked"] = chosen.action.rawValue
            if let then = chosen.then { detail["then"] = then.rawValue }
        }
        trace("meal_attempt", detail)
    }

    func presentation(now: Double, motionAllowed: Bool = true, mealsAllowed: Bool = true,
                      slouchAllowed: Bool = true, availableWorkTiers: Set<Int> = [2],
                      teaAllowed: Bool = false, yawnAllowed: Bool = false,
                      waitSlouchAllowed: Bool = false, droopAllowed: Bool = false,
                      nightSleepAllowed: Bool = false, goheiAllowed: Bool = false,
                      floatAllowed: Bool = false, sweepAllowed: Bool = false,
                      stretchAllowed: Bool = false, kotatsuAllowed: Bool = false,
                      delightAllowed: Bool = false, seasonalAllowed: Set<SeasonalBreak> = [],
                      omikujiAllowed: Bool = false, rebattleAllowed: Bool = false,
                      orbsAllowed: Bool = false, guestAllowed: Bool = false, interludeAllowed: Bool = false,
                      executionAllowed: Bool = false) -> PetPresentation {
        orbsVisible = orbsAllowed
        executionVisible = executionAllowed
        guestVisible = guestAllowed
        interludeVisible = interludeAllowed
        planInterlude(now: now, motionAllowed: motionAllowed)
        if !orbsAllowed { orbsOut = false }
        var shown = body(now: now, motionAllowed: motionAllowed, mealsAllowed: mealsAllowed, slouchAllowed: slouchAllowed,
                         availableWorkTiers: availableWorkTiers, teaAllowed: teaAllowed, yawnAllowed: yawnAllowed,
                         waitSlouchAllowed: waitSlouchAllowed, droopAllowed: droopAllowed, nightSleepAllowed: nightSleepAllowed,
                         goheiAllowed: goheiAllowed, floatAllowed: floatAllowed, sweepAllowed: sweepAllowed,
                         stretchAllowed: stretchAllowed, kotatsuAllowed: kotatsuAllowed, delightAllowed: delightAllowed,
                         seasonalAllowed: seasonalAllowed, omikujiAllowed: omikujiAllowed, rebattleAllowed: rebattleAllowed)
        addGuest(to: &shown, now: now, motionAllowed: motionAllowed)
        if let standingNotice, shown.caption.isEmpty, shown.guestLine == nil, !isSleeping { shown.caption = standingNotice }
        // The orbs float over the two busiest tables only; they wait out anything else she is shown doing.
        guard orbsOut, shown.artwork == .workEatingTier4 || shown.artwork == .workEatingTier5, !shown.usesAnnoyedArt else {
            orbsShownSince = nil; return shown
        }
        let since = orbsShownSince ?? now
        orbsShownSince = since
        shown.orbFrame = motionAllowed ? Int((now - since) * 10 + 0.000_001) % PetBehavior.orbLoopFrames : 0
        shown.orbAlpha = motionAllowed ? min(1, (now - since) / 0.5) : 1
        return shown
    }

    /// Everything she herself is shown doing; `presentation` adds what floats beside her.
    private func body(now: Double, motionAllowed: Bool, mealsAllowed: Bool,
                      slouchAllowed: Bool, availableWorkTiers: Set<Int>,
                      teaAllowed: Bool, yawnAllowed: Bool,
                      waitSlouchAllowed: Bool, droopAllowed: Bool,
                      nightSleepAllowed: Bool, goheiAllowed: Bool,
                      floatAllowed: Bool, sweepAllowed: Bool,
                      stretchAllowed: Bool, kotatsuAllowed: Bool,
                      delightAllowed: Bool, seasonalAllowed: Set<SeasonalBreak>,
                      omikujiAllowed: Bool, rebattleAllowed: Bool) -> PetPresentation {
        expire(now: now)
        rebattleVisible = rebattleAllowed
        omikujiVisible = omikujiAllowed
        seasonalVisible = kotatsuAllowed ? seasonalAllowed.union([.kotatsu]) : seasonalAllowed
        delightVisible = delightAllowed
        if !delightAllowed && action == .delight { finishAction(now: now, reason: "delight_unavailable") }
        stretchVisible = stretchAllowed
        if !stretchAllowed && action == .stretch { finishAction(now: now, reason: "stretch_unavailable") }
        if !yawnAllowed && action == .sleepyYawn { finishAction(now: now, reason: "yawn_unavailable") }
        goheiVisible = goheiAllowed
        sweepVisible = sweepAllowed
        if !sweepAllowed && action == .sweep { finishAction(now: now, reason: "sweep_unavailable") }
        visibleWorkTiers = availableWorkTiers
        teaVisible = teaAllowed
        yawnVisible = yawnAllowed
        let enabled = motionAllowed && mealsAllowed
        if enabled != autonomyEnabled {
            autonomyEnabled = enabled
            trace("autonomy", ["enabled": enabled ? "true" : "false",
                               "motion": motionAllowed ? "true" : "false",
                               "meals": mealsAllowed ? "true" : "false"])
            if !enabled && autonomousEpisodeActive { finishAction(now: now, reason: "autonomy_off") }
            resetQuiet(now: now)
        }
        if slouchAllowed != slouchAvailable {
            slouchAvailable = slouchAllowed
            resetQuiet(now: now)
        }
        if !slouchAllowed && autonomousEpisodeActive && action == .tableSlouch {
            finishAction(now: now, reason: "slouch_unavailable")
        }
        commitPendingWorkTierIfReady(now: now)
        updateNightSleep(now: now, allowed: nightSleepAllowed)
        // Only observed idle is eligible. No catch-up attempts after a delayed tick.
        if enabled && idleAutonomy && base == "idle" && action == nil && !dragging && now >= nextMealAttempt {
            attemptAutonomy(now: now, slouchAllowed: slouchAllowed)
        }
        let said = currentRemark(now: now)
        let words = said?.text ?? ""
        // The eyelid beat that goes with a remark, wherever the standing drawing is shown.
        let beat = motionAllowed ? said?.frame : nil
        if base == "failed" {
            // The sigh replaces the eyelid wince when its drawings are there; it plays once per failure.
            if droopAllowed, motionAllowed, now - droopStarted < PetBehavior.droopDuration {
                return PetPresentation(node: "failed", frame: PetBehavior.droopPlan.index(at: now - droopStarted),
                                       caption: words, wantsAnimation: true, artwork: .droop)
            }
            return PetPresentation(node: "failed", frame: beat ?? 0, caption: words, wantsAnimation: beat != nil)
        }
        if dragging {
            // Carried, she floats: feet off the ground, cloth fluttering between two drawings. The
            // pose is a state, so reduced motion holds the first floating drawing instead of standing.
            let node = flying ? "fly_home" : "drag_float"
            guard floatAllowed else { return PetPresentation(node: node, frame: 0, caption: dragLine, wantsAnimation: false) }
            return PetPresentation(node: node, frame: motionAllowed ? 1 + Int(max(0, now - dragStarted) * 3) % 2 : 1,
                                   caption: dragLine, wantsAnimation: motionAllowed, artwork: .float)
        }
        if let current = action {
            let plan = spec(current)
            var caption = reactionLine ?? (plan.caption.isEmpty ? words : plan.caption)
            // Drawing a fortune: the invitation while the box is shaken, the result once the slip is out.
            if current == .omikuji, motionAllowed, now - actionStarted < 1.2 { caption = PetLines.fortuneShake }
            if current == .selfOmikuji, motionAllowed, now - actionStarted < 2.0 { caption = PetLines.fortuneSelf }
            if current == .execution {
                let elapsed = now - actionStarted, beats = PetBehavior.executionBeats
                caption = elapsed < beats.spell ? executionLines.0 : (elapsed < beats.done ? PetLines.executionSpell : executionLines.1)
                // The burst shakes her on the spot, a few points left and right, dying away.
                if motionAllowed, elapsed >= beats.burst, elapsed < beats.done {
                    let step = Int((elapsed - beats.burst) * 20 + 0.000_001)
                    var shown = PetPresentation(node: current.rawValue, frame: plan.frames.index(at: elapsed), caption: caption,
                                                wantsAnimation: true, artwork: plan.artwork)
                    shown.shake = [3, -3, 2, -2, 1, -1, 1, 0, 0, 0][min(step, 9)]
                    return shown
                }
            }
            // An interlude speaks for itself: the talisman throughout, the coins once there are so few, the doze once awake.
            if PetAction.interludes.contains(current), reactionLine == nil, !interludeLine.isEmpty {
                let elapsed = now - actionStarted
                switch current {
                case .workCoins: caption = elapsed >= 2.4 ? interludeLine : ""
                case .workDoze: caption = elapsed < 3.6 ? PetLines.dozing : interludeLine
                default: caption = interludeLine
                }
            }
            // Night sleep keeps the low table on screen even under reduced motion: the pose is a
            // state, not an animation. Only the falling-asleep and waking poses are skipped then.
            if current == .nightSleep || current == .nightWake {
                let elapsed = max(0, now - actionStarted), asleep = current == .nightSleep
                let settled = PetAction.sleepSettles
                var text = reactionLine ?? ""
                if asleep {
                    text = !remarksEnabled ? "" : (elapsed < 2.2 ? (sleepLine ?? "")
                        : (elapsed >= settled && elapsed < settled + 4 ? PetLines.asleep : ""))
                }
                var frame = motionAllowed ? plan.frames.index(at: elapsed) : (asleep ? 0 : 1)
                // Asleep she breathes: the breath drawing (pose 4) for 1.6 s of every 4 s. No frame
                // timer is kept running for it; the host's one-second heartbeat is enough.
                if asleep, motionAllowed, elapsed >= settled {
                    frame = (elapsed - settled).truncatingRemainder(dividingBy: PetAction.breathCycle) >= PetAction.breathCycle - 1.6 ? 4 : 0
                }
                return PetPresentation(node: current.rawValue,
                                       frame: frame,
                                       caption: text, wantsAnimation: !asleep || (motionAllowed && elapsed < PetAction.sleepSettles + 4.2),
                                       artwork: .sleeping)
            }
            // A reaction while she is eating at work keeps the bowl on screen, the fourth click's complaint included: the words
            // answer the click, and her meal loop simply carries on underneath them.
            if [.notice, .poke, .stare, .annoyed].contains(current), base == "working", let held = reactionScene.heldArtwork,
               case .tier(let tier) = reactionScene, tier == displayedFoodTier, availableWorkTiers.contains(tier) {
                let elapsed = max(0, now - baseStarted)
                return PetPresentation(node: current.rawValue,
                                       frame: motionAllowed ? Int(elapsed * 10) % reactionScene.heldFrameCount : 0,
                                       caption: caption, wantsAnimation: true, artwork: held)
            }
            // Waiting for the user she rests her chin at the table, and answers from there.
            if [.notice, .poke, .stare, .annoyed].contains(current), reactionScene == .waiting, waitingOnUser, waitSlouchAllowed {
                return PetPresentation(node: current.rawValue,
                                       frame: motionAllowed ? Int(max(0, now - baseStarted) * 20) % PetBehavior.waitSlouchFrames : 0,
                                       caption: caption, wantsAnimation: true, artwork: .slouch)
            }
            // In the kotatsu, or over any seasonal snack, she answers without leaving it.
            if [.notice, .poke, .stare, .annoyed].contains(current), case .seasonal(let kind) = reactionScene, base == "round_ended", teaBreak, activeBreak == kind {
                return PetPresentation(node: current.rawValue,
                                       frame: motionAllowed ? Int(max(0, now - baseStarted) * 10) % reactionScene.heldFrameCount : 0,
                                       caption: caption, wantsAnimation: true, artwork: kind.artwork)
            }
            // The same holds for her tea: the cup stays in her hands while she answers.
            if [.notice, .poke, .stare, .annoyed].contains(current), reactionScene == .tea, base == "round_ended", teaBreak, teaAllowed {
                return PetPresentation(node: current.rawValue,
                                       frame: motionAllowed ? Int(max(0, now - baseStarted) * 10) % PetScene.tea.heldFrameCount : 0,
                                       caption: caption, wantsAnimation: true, artwork: .teaBreak)
            }
            return PetPresentation(node: current.rawValue,
                                   frame: motionAllowed ? plan.frames.index(at: now - actionStarted) : 0,
                                   caption: caption, wantsAnimation: true,
                                   usesAnnoyedArt: motionAllowed && plan.usesReactionArt,
                                   artwork: (motionAllowed || current == .tableSlouch || current == .sleepPreview || current == .sleepChainPreview) ? plan.artwork : .standing)
        }
        let t = max(0, now - baseStarted)
        // Work metadata stays in the status card, independent of finite character actions.
        if base == "working" {
            let scene = PetScene.tier(displayedFoodTier)
            if let seated = scene.heldArtwork, availableWorkTiers.contains(displayedFoodTier) {
                return PetPresentation(node: "work_eating_task_\(displayedFoodTier)",
                                       frame: motionAllowed ? Int(t * 10) % scene.heldFrameCount : 0,
                                       caption: words, wantsAnimation: motionAllowed, artwork: seated)
            }
            return PetPresentation(node: "work_fallback_tier_\(displayedFoodTier)",
                                   frame: motionAllowed ? Int(t * 20) % 140 : 0,
                                   caption: words, wantsAnimation: motionAllowed)
        }
        if base == "round_ended" && teaBreak, let kind = activeBreak {
            return PetPresentation(node: kind.node, frame: motionAllowed ? Int(t * 10) % PetScene.seasonal(kind).heldFrameCount : 0,
                                   caption: words, wantsAnimation: motionAllowed, artwork: kind.artwork)
        }
        if base == "round_ended" && teaBreak && teaAllowed {
            return PetPresentation(node: "tea_break", frame: motionAllowed ? Int(t * 10) % PetScene.tea.heldFrameCount : 0,
                                   caption: words, wantsAnimation: motionAllowed, artwork: .teaBreak)
        }
        // Waiting on the user's answer is visibly different from idling: chin in her hands at the
        // low table, the approved slouch loop. Without that clip she stands, as before.
        if waitingOnUser && waitSlouchAllowed {
            return PetPresentation(node: base == "needs_input" ? "needs_input" : "errand_waiting", frame: motionAllowed ? Int(t * 20) % PetBehavior.waitSlouchFrames : 0,
                                   caption: words, wantsAnimation: motionAllowed, artwork: .slouch)
        }
        if ["idle", "round_ended"].contains(base) {
            return PetPresentation(node: "idle_relaxed",
                                   frame: beat ?? (motionAllowed ? Int(t * 20) % 140 : 0),
                                   caption: words, wantsAnimation: motionAllowed)
        }
        return PetPresentation(node: base, frame: beat ?? 0, caption: words, wantsAnimation: beat != nil)
    }
}

struct PetPresentation {
    let node: String
    let frame: Int
    var caption: String
    let wantsAnimation: Bool
    var usesAnnoyedArt: Bool = false
    var artwork: PetArtwork = .standing
    /// The yin-yang orbs floating beside her over this drawing: the frame of their loop, or nil
    /// when they are not out, and how far they have faded in (0 to 1).
    var orbFrame: Int? = nil
    var orbAlpha: Double = 1
    /// Points the drawing is pushed sideways this tick (the burst of the Fantasy Seal); 0 almost always.
    var shake: Double = 0
    /// Marisa's visit over the tea: the frame of the guest overlay, or nil; and what she is saying, drawn in a balloon over her.
    var guestFrame: Int? = nil
    var guestLine: String? = nil
    /// The manga balloon her words are drawn in.
    var balloon: BalloonStyle { BalloonStyle.pick(text: caption, node: node) }
}

/// Marisa's visit beat by beat, in seconds after she is due. The guest package holds each distinct picture once
/// (the flight in, the landing puff, the seated scenes, the take-off puff, the flight out); the beats say which is on screen.
enum GuestVisit {
    static let flyIn = 1...20, land = 21...24, seated = 25, pour = 26, sip = 27, takeOff = 28...31, flyOut = 32...51
    /// The package: frame 0 and the last frame repeat the seated scene, as the loader wants.
    static let packageFrames = flyOut.upperBound + 2
    /// Frames that hold the whole tea scene with her at the table (seated, pouring, sipping, and those under the puffs):
    /// the host draws them in place of the tea, not over it, so Reimu's soft outline is not drawn twice. The flight
    /// frames, and the puffs over the broom alone, are drawn over the tea.
    static func isWholeScene(_ frame: Int) -> Bool {
        frame == 0 || frame == packageFrames - 1 || (land.lowerBound + 1 ... takeOff.lowerBound).contains(frame)
    }
    static let length = 14.0
    static func frame(at t: Double) -> Int? {
        let f = Int(t * 10 + 0.000_001)
        func run(_ r: ClosedRange<Int>, from start: Int) -> Int { min(r.upperBound, r.lowerBound + f - start) }
        switch t {
        case ..<0: return nil
        case ..<2.0: return run(flyIn, from: 0)
        case ..<2.4: return run(land, from: 20)
        case ..<6.4: return seated
        case ..<9.0: return pour
        case ..<11.6: return sip
        case ..<12.0: return run(takeOff, from: 116)
        case ..<length: return run(flyOut, from: 120)
        default: return nil
        }
    }
    enum Speaker: String { case reimu, marisa }
    /// Who says what when (seconds after she is due): Reimu notices her, Marisa asks, Reimu pours, Marisa approves,
    /// and Reimu has the last word once she has flown off.
    static let script: [(at: Double, until: Double, by: Speaker, key: String, lines: [String])] = [
        (2.5, 4.5, .reimu, "guest", PetLines.guest),
        (4.6, 6.4, .marisa, "guest/asks", PetLines.guestAsks),
        (6.6, 8.8, .reimu, "guest/pours", PetLines.guestPours),
        (9.2, 11.4, .marisa, "guest/thanks", PetLines.guestThanks),
        (12.2, 15.0, .reimu, "guest/bye", PetLines.guestBye)]
}

/// The drawing family a pose belongs to. The families differ in scale and scene, so a change
/// of family is the hard cut that a display bridge covers.
enum PoseFamily {
    case standing, floor, table
    /// The work interludes are drawn at the tea table's scale without the meal: a smoke puff covers the cut from and to
    /// the meal, as every pose change does.
    case desk
    init(_ artwork: PetArtwork) {
        switch artwork {
        case .standing, .yawn, .droop, .gohei, .float, .sweep, .sit, .stretch, .delight, .omikuji, .rebattle, .execution: self = .standing
        case .eating: self = .floor
        case .workInterlude: self = .desk
        default: self = .table
        }
    }
}

/// A display bridge, not an authored character transition: a puff of smoke hides the cut between
/// two pose families while the drawing underneath is swapped. Pure timing; the host draws it, and
/// the behavior model never waits for it, so every state and input is as immediate as before.
enum DisplayBridge {
    static let frameSeconds = 0.08
    /// Per step: is the outgoing pose still the one under the smoke, and which smoke drawing.
    static let steps: [(outgoing: Bool, puff: Int)] = [(true, 0), (true, 1), (false, 1), (false, 2), (false, 3)]
    static var duration: Double { frameSeconds * Double(steps.count) }

    static func step(at elapsed: Double) -> (outgoing: Bool, puff: Int)? {
        guard elapsed >= 0, elapsed < duration - 0.000_001 else { return nil }
        return steps[min(steps.count - 1, Int(elapsed / frameSeconds + 0.000_001))]
    }
    /// What is drawn under the smoke at one step. `bend`, `crouch` and `kneel` are the authored
    /// drawings of her lowering herself at the standing scale (poses 1, 2 and 3 of the sit clip).
    enum Pose: Equatable { case outgoing, incoming, bend, crouch, kneel }
    typealias Step = (pose: Pose, puff: Int?)
    /// The steps of one bridge. With the sit drawings, leaving the standing family she bends her
    /// knees and kneels before the cloud takes her, and arriving in it she is found kneeling and
    /// gets up. The drawings cannot reach the seated art itself, which is drawn at a larger scale
    /// with its table, so the smoke still covers that one cut. Without them: smoke only.
    static func plan(from: PoseFamily, to: PoseFamily, authored: Bool) -> [Step] {
        if authored, from == .standing, to != .standing {
            return [(.bend, nil), (.bend, nil), (.crouch, nil), (.crouch, nil), (.kneel, 0), (.kneel, 1),
                    (.incoming, 1), (.incoming, 2), (.incoming, 3)]
        }
        if authored, to == .standing, from != .standing {
            return [(.outgoing, 0), (.outgoing, 1), (.kneel, 1), (.kneel, 2), (.kneel, 3),
                    (.crouch, nil), (.crouch, nil), (.bend, nil)]
        }
        return steps.map { ($0.outgoing ? Pose.outgoing : Pose.incoming, Optional($0.puff)) }
    }
    static func step(at elapsed: Double, in plan: [Step]) -> Step? {
        guard elapsed >= 0, elapsed < frameSeconds * Double(plan.count) - 0.000_001 else { return nil }
        return plan[min(plan.count - 1, Int(elapsed / frameSeconds + 0.000_001))]
    }
    /// A bridge already on screen is dropped the moment the body is needed for something urgent.
    static func interrupts(_ shown: PetPresentation) -> Bool {
        shown.node.hasPrefix("react_") || shown.node.hasPrefix("drag_") || shown.node.hasPrefix("fly_") || shown.node == "failed"
    }
    /// Only a change of family between two settled poses is bridged. Click reactions, dragging
    /// and failure take the body at once and are never delayed behind smoke.
    static func covers(from: PetPresentation, to: PetPresentation) -> Bool {
        guard PoseFamily(from.artwork) != PoseFamily(to.artwork) else { return false }
        return ![from, to].contains { $0.node.hasPrefix("react_") || $0.node.hasPrefix("drag_") || $0.node.hasPrefix("fly_") || $0.node == "failed" }
    }
}

/// The four balloon shapes of a manga page, chosen from how the line is said.
enum BalloonStyle: String {
    /// An oval with a tail: ordinary speech.
    case speech
    /// A spiky burst: shouting.
    case shout
    /// A cloud with trailing circles: muttering, trailing off, staring.
    case thought
    /// A hard-edged panel: blunt protests and things going wrong.
    case flat

    static func pick(text: String, node: String) -> BalloonStyle {
        if node == PetAction.annoyed.rawValue || node == PetAction.gohei.rawValue || node == PetAction.execution.rawValue || text.contains("！") { return .shout }
        if node == PetAction.stare.rawValue || text.contains("…") || text.contains("——") { return .thought }
        if ["failed", "interrupted", "drag_float"].contains(node) { return .flat }
        return .speech
    }

    /// A line of six or more characters breaks once, and only after punctuation, so a word is
    /// never split. A comma at the break is dropped, as lettering does.
    static func wrap(_ text: String) -> [String] {
        let characters = Array(text), marks = Set("，。！？…—、")
        guard characters.count >= 6 else { return [text] }
        let breaks = (3...(characters.count - 2)).filter {
            marks.contains(characters[$0 - 1]) && !marks.contains(characters[$0])
        }
        guard let at = breaks.min(by: { abs($0 * 2 - characters.count) < abs($1 * 2 - characters.count) }) else { return [text] }
        var first = String(characters[..<at])
        if first.hasSuffix("，") || first.hasSuffix("、") { first.removeLast() }
        return [first, String(characters[at...])]
    }
}
