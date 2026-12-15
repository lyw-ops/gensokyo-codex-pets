import AppKit
import CryptoKit

let appID = Bundle.main.bundleIdentifier ?? "local.reimu.onigiri.desktop"
let sleepChainPreview = Bundle.main.object(forInfoDictionaryKey:"PetSleepChainPreview") as? Bool ?? false
/// The production night sleep: the same five pose slots as the chain preview, picked by the behavior model.
let nightSleepBuild = Bundle.main.object(forInfoDictionaryKey:"PetNightSleep") as? Bool ?? false
let sleepPoseTable = sleepChainPreview || nightSleepBuild
let previewBuild = Bundle.main.object(forInfoDictionaryKey: "PetPreviewBuild") as? Bool ?? false
/// The 1.60 Skydive preview: 「帮我办事」 hands one instruction to Skydive. Its own bundle, preferences and log.
let skydivePreview = Bundle.main.object(forInfoDictionaryKey: "PetSkydivePreview") as? Bool ?? false
/// 「帮我办事」: on in the Skydive preview and, from 1.60, in builds whose Info.plist sets PetErrand.
let errandEnabled = skydivePreview || (Bundle.main.object(forInfoDictionaryKey: "PetErrand") as? Bool ?? false)
/// A preview keeps its behavior log apart from the installed pet's (~/Library/Logs/<this>/behavior.jsonl).
let logDirectory = Bundle.main.object(forInfoDictionaryKey: "PetLogDirectory") as? String ?? "ReimuPet"

struct FrameRecord: Decodable { let file: String; let duration_ms: Int; let sha256: String }
struct SourceRecord: Decodable { let file: String; let sha256: String }
struct Canvas: Decodable { let width: Int; let height: Int }
struct Playback: Decodable { let fps: Double; let frame_count: Int; let loop: Bool }
struct Manifest: Decodable {
    let exact_frame_source_version: Int
    let character: String
    let state_set: String
    let state: String
    let canvas: Canvas
    let playback: Playback
    let base: SourceRecord
    let frames: [FrameRecord]
}
struct AssetFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
func require(_ value: @autoclosure () -> Bool, _ message: String) throws {
    if !value() { throw AssetFailure(message: message) }
}

/// Append-only observation log for the character's own timeline.
/// It records what already happened and never selects a pose, a gate or a state.
/// Two bounded generations are kept so an unattended run cannot grow without limit.
final class PetLog {
    static let shared = PetLog()
    private let queue = DispatchQueue(label: "local.reimu.petlog")
    private let limit: Int
    private let stamp: ISO8601DateFormatter
    let url: URL?

    init(explicit: String? = option("--behavior-log"), disabled: Bool = CommandLine.arguments.contains("--no-behavior-log"),
         limit: Int = 1 << 20) {
        self.limit = limit
        stamp = ISO8601DateFormatter()
        stamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard !disabled else { url = nil; return }
        let target: URL
        if let explicit { target = URL(fileURLWithPath: explicit) }
        else {
            target = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Logs/\(logDirectory)/behavior.jsonl")
        }
        do {
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: target.path) {
                try Data().write(to: target, options: .withoutOverwriting)
            }
            url = target
        } catch { url = nil } // Logging is best effort; the pet must run without it.
    }

    func write(_ kind: String, _ detail: [String: String] = [:]) {
        guard let url else { return }
        var record = detail as [String: Any]
        record["kind"] = kind
        record["at"] = stamp.string(from: Date())
        record["uptime"] = (ProcessInfo.processInfo.systemUptime * 1000).rounded() / 1000
        queue.async {
            guard let line = try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys]) else { return }
            var blob = line
            blob.append(0x0a)
            let manager = FileManager.default
            let size = (try? manager.attributesOfItem(atPath: url.path))?[.size] as? Int ?? 0
            if size > self.limit {
                let rolled = url.appendingPathExtension("1")
                try? manager.removeItem(at: rolled)
                try? manager.moveItem(at: url, to: rolled)
            }
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: blob)
            } else {
                try? blob.write(to: url, options: .atomic)
            }
        }
    }

    /// Drains pending writes so a recorded quit is on disk before the process leaves.
    func flush() { queue.sync {} }
}

/// The smoke drawings of the display bridge. Optional: without them every pose switches directly.
struct BridgeArt {
    let puffs: [NSImage]
    let failure: String?
    struct Manifest: Decodable {
        struct Frame: Decodable { let file: String; let sha256: String }
        let effect_source_version: Int; let kind: String; let name: String
        let canvas: Int; let frames: [Frame]
    }
    static func load(root: URL, manifestSHA: String) -> BridgeArt {
        do {
            let bytes = try Data(contentsOf: root.appendingPathComponent("source.json"))
            try require(digest(bytes) == manifestSHA, "烟雾清单摘要不匹配")
            let m = try JSONDecoder().decode(Manifest.self, from: bytes)
            try require(m.effect_source_version == 1 && m.kind == "display_bridge" && m.name == "poof" && m.canvas == 596
                        && m.frames.count == 4, "烟雾清单身份不匹配")
            var puffs = [NSImage]()
            for (i, frame) in m.frames.enumerated() {
                try require(frame.file == "frames/puff_\(i).png", "烟雾帧路径不匹配")
                let data = try Data(contentsOf: root.appendingPathComponent(frame.file))
                try require(digest(data) == frame.sha256, "第 \(i + 1) 张烟雾校验失败")
                guard let image = NSImage(data: data), let rep = NSBitmapImageRep(data: data),
                      rep.pixelsWide == 596, rep.pixelsHigh == 596, rep.hasAlpha else {
                    throw AssetFailure(message: "第 \(i + 1) 张烟雾不是有效的 596×596 透明 PNG")
                }
                puffs.append(image)
            }
            return BridgeArt(puffs: puffs, failure: nil)
        } catch { return BridgeArt(puffs: [], failure: error.localizedDescription) }
    }
}
struct ReactionArt {
    let image: NSImage?
    let failure: String?
    let alpha: NSBitmapImageRep?
    static func load(root: URL, sha: String) -> ReactionArt {
        do {
            let data = try Data(contentsOf:root.appendingPathComponent("annoyed.png"))
            try require(digest(data) == sha, "生气表情摘要不匹配")
            guard let image = NSImage(data:data), let rep = NSBitmapImageRep(data:data),
                  rep.pixelsWide == 688, rep.pixelsHigh == 688, rep.hasAlpha else {
                throw AssetFailure(message:"生气表情不是有效的 688×688 透明 PNG")
            }
            return ReactionArt(image:image,failure:nil,alpha:rep)
        } catch { return ReactionArt(image:nil,failure:error.localizedDescription,alpha:nil) }
    }
}

/// Where a clip's canvas sits inside the pet window, in units of `reference` points.
enum ClipPlacement {
    case full
    /// Literal placement, reviewed and approved as pixels. Never re-derive an approved one.
    case inset(x: Double, y: Double, side: Double, reference: Double)
    /// Derived placement for a clip whose own support edge is known: the canvas is drawn at
    /// `scale` of the window and slid vertically until its support edge meets the standing
    /// shoe line, so a new pose needs two reviewed numbers instead of new code.
    case supportAligned(scale: Double, xFraction: Double)
}

/// One packaged animation. Adding a clip is one registry row plus one `PetArtwork`
/// case, not another ternary inside the loader.
struct ClipSpec {
    let artwork: PetArtwork
    let directory: String
    let option: String
    let side: Int
    let frameCount: Int
    let fps: Int
    let stateSet: String
    let state: String
    let baseKey: String
    let manifestKey: String
    let placement: ClipPlacement
    /// Where the character meets the ground in this clip's own canvas, as a fraction from
    /// the top. The standing clip's value is the line every seated pose is aligned to.
    let supportEdge: Double
    /// The only file the manifest may name for this frame index.
    let frameFile: (Int) -> String

    static let registry: [ClipSpec] = [
        ClipSpec(artwork: .standing, directory: "Standing", option: "--standing-root",
                 side: 1254, frameCount: 140, fps: 20,
                 stateSet: "neutral_standing_v1", state: "idle_blink",
                 baseKey: "PetStandingBaseSHA256", manifestKey: "PetStandingManifestSHA256",
                 placement: .full, supportEdge: 1230.0 / 1254.0,
                 frameFile: { index in
                     (index == 97 || index == 98) ? "poses/closed.png"
                         : ([96, 99, 100].contains(index) ? "poses/half.png" : "base.png")
                 }),
        // Placement approved in Harness reimu-idle-meal-transition-20260907-v1: the seated
        // canvas is inset so its support edge meets the standing shoe line.
        ClipSpec(artwork: .eating, directory: "Pet", option: "--asset-root",
                 side: 688, frameCount: 40, fps: 10,
                 stateSet: "reference_onigiri_example", state: "eat_blink",
                 baseKey: "PetBaseSHA256", manifestKey: "PetManifestSHA256",
                 placement: .inset(x: 57 + 2.796511627906966, y: -63.26162790697674,
                                   side: 482, reference: 596),
                 supportEdge: 582.0 / 688.0,
                 frameFile: { index in String(format: "frames/frame_%03d.png", index) }),
    ] + (Bundle.main.object(forInfoDictionaryKey:"PetWorkTier1ManifestSHA256") == nil ? [] : [
        // Tiers 1/3/4/5 play a 24-frame emote loop: the approved drawing was split losslessly
        // into detached alpha components and only those symbols move. The character, food,
        // table and tatami stay one static layer; frames 0 and 23 are the approved bytes.
        ClipSpec(artwork:.workEatingTier1,directory:"WorkEatingTier1",option:"--work-tier-1-root",
                 side:596,frameCount:24,fps:10,stateSet:"eating",state:"task_1",
                 baseKey:"PetWorkTier1BaseSHA256",manifestKey:"PetWorkTier1ManifestSHA256",
                 placement:.full,supportEdge:586.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetWorkTier2ManifestSHA256") == nil ? [] : [
        // This is the reviewed task_2 exact-frame source, not the generic/manual eating clip.
        // Its explicit runtime identity prevents any other task count from selecting it.
        ClipSpec(artwork:.workEatingTier2,directory:"WorkEatingTier2",option:"--work-tier-2-root",
                 side:596,frameCount:16,fps:10,stateSet:"eating",state:"task_2",
                 baseKey:"PetWorkTier2BaseSHA256",manifestKey:"PetWorkTier2ManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetSlouchManifestSHA256") == nil ? [] : [
        ClipSpec(artwork:.slouch,directory:"Slouch",option:"--slouch-root",
                 side:596,frameCount:140,fps:20,stateSet:"double_cheek_v1",state:"idle_blink",
                 baseKey:"PetSlouchBaseSHA256",manifestKey:"PetSlouchManifestSHA256",
                 // Whole-scene footprint: align the tatami bottom, not the knee line.
                 placement:.supportAligned(scale:0.86,xFraction:0.07),supportEdge:568.0/596,
                 frameFile:{ (128...132).contains($0) ? "poses/closed.png" : "base.png" })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetWorkTier3ManifestSHA256") == nil ? [] : [
        ClipSpec(artwork:.workEatingTier3,directory:"WorkEatingTier3",option:"--work-tier-3-root",
                 side:596,frameCount:24,fps:10,stateSet:"eating",state:"task_3",
                 baseKey:"PetWorkTier3BaseSHA256",manifestKey:"PetWorkTier3ManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetWorkTier4ManifestSHA256") == nil ? [] : [
        ClipSpec(artwork:.workEatingTier4,directory:"WorkEatingTier4",option:"--work-tier-4-root",
                 side:596,frameCount:24,fps:10,stateSet:"eating",state:"task_4",
                 baseKey:"PetWorkTier4BaseSHA256",manifestKey:"PetWorkTier4ManifestSHA256",
                 placement:.full,supportEdge:586.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetWorkTier5ManifestSHA256") == nil ? [] : [
        // Tier 5 is the capped five-or-more presentation.
        ClipSpec(artwork:.workEatingTier5,directory:"WorkEatingTier5",option:"--work-tier-5-root",
                 side:596,frameCount:24,fps:10,stateSet:"eating",state:"task_5",
                 baseKey:"PetWorkTier5BaseSHA256",manifestKey:"PetWorkTier5ManifestSHA256",
                 placement:.full,supportEdge:586.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetTeaBreakManifestSHA256") == nil ? [] : [
        // The tea break after a round of work: the Tier3 scene with the meal cleared and a cup
        // in her hands, so it shares the work meals' canvas, scale and support edge.
        ClipSpec(artwork:.teaBreak,directory:"TeaBreak",option:"--tea-break-root",
                 side:596,frameCount:48,fps:10,stateSet:"tea",state:"tea_break",
                 baseKey:"PetTeaBreakBaseSHA256",manifestKey:"PetTeaBreakManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetKotatsuManifestSHA256") == nil ? [] : [
        // The winter break: the tea scene with the table turned into a kotatsu and a mandarin
        // orange in her hands, so it shares the tea break's canvas, scale and support edge.
        ClipSpec(artwork:.kotatsu,directory:"Kotatsu",option:"--kotatsu-root",
                 side:596,frameCount:48,fps:10,stateSet:"tea",state:"kotatsu_break",
                 baseKey:"PetKotatsuBaseSHA256",manifestKey:"PetKotatsuManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
        // The other seasons' breaks: the tea scene with the cup and teapot swapped for the season's snack.
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetBreakDangoManifestSHA256") == nil ? [] : [
        ClipSpec(artwork:.breakDango,directory:"BreakDango",option:"--break-dango-root",
                 side:596,frameCount:48,fps:10,stateSet:"tea",state:"dango_break",
                 baseKey:"PetBreakDangoBaseSHA256",manifestKey:"PetBreakDangoManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetBreakIceManifestSHA256") == nil ? [] : [
        ClipSpec(artwork:.breakIce,directory:"BreakIce",option:"--break-ice-root",
                 side:596,frameCount:48,fps:10,stateSet:"tea",state:"ice_break",
                 baseKey:"PetBreakIceBaseSHA256",manifestKey:"PetBreakIceManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetBreakPotatoManifestSHA256") == nil ? [] : [
        ClipSpec(artwork:.breakPotato,directory:"BreakPotato",option:"--break-potato-root",
                 side:596,frameCount:48,fps:10,stateSet:"tea",state:"potato_break",
                 baseKey:"PetBreakPotatoBaseSHA256",manifestKey:"PetBreakPotatoManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
        // The evening drink: the same scene with a flask of sake and a red lacquer cup.
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetBreakSakeManifestSHA256") == nil ? [] : [
        ClipSpec(artwork:.breakSake,directory:"BreakSake",option:"--break-sake-root",
                 side:596,frameCount:48,fps:10,stateSet:"tea",state:"sake_break",
                 baseKey:"PetBreakSakeBaseSHA256",manifestKey:"PetBreakSakeManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetYawnManifestSHA256") == nil ? [] : [
        // A pose table on the standing canvas (0 standing, 1 hand rising, 2 hand over mouth,
        // 3 standing), so the yawn shares the standing figure's scale and shoe line exactly.
        ClipSpec(artwork:.yawn,directory:"Yawn",option:"--yawn-root",
                 side:1254,frameCount:5,fps:10,stateSet:"standing_actions",state:"yawn",
                 baseKey:"PetYawnBaseSHA256",manifestKey:"PetYawnManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetDroopManifestSHA256") == nil ? [] : [
        // The same kind of pose table for a failure: 0 standing, 1 head sinking, 2 head down with a
        // sigh, 3 standing.
        ClipSpec(artwork:.droop,directory:"Droop",option:"--droop-root",
                 side:1254,frameCount:5,fps:10,stateSet:"standing_actions",state:"droop",
                 baseKey:"PetDroopBaseSHA256",manifestKey:"PetDroopManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetGoheiManifestSHA256") == nil ? [] : [
        // The same kind of pose table for the fourth click on her standing pose: 0 standing, 1 wand drawn, 2 wand raised, 3 standing.
        ClipSpec(artwork:.gohei,directory:"Gohei",option:"--gohei-root",
                 side:1254,frameCount:5,fps:10,stateSet:"standing_actions",state:"gohei",
                 baseKey:"PetGoheiBaseSHA256",manifestKey:"PetGoheiManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetStretchManifestSHA256") == nil ? [] : [
        // The same kind of pose table for the stretch after work: 0 standing, 1 fists at her shoulders, 2 arms half way up, 3 arms out wide, 4 standing.
        ClipSpec(artwork:.stretch,directory:"Stretch",option:"--stretch-root",
                 side:1254,frameCount:5,fps:10,stateSet:"standing_actions",state:"stretch",
                 baseKey:"PetStretchBaseSHA256",manifestKey:"PetStretchManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetDelightManifestSHA256") == nil ? [] : [
        // The same kind of pose table for a milestone visitor: 0 standing, 1 eyes wide, 2 hands coming together, 3 eyes sparkling with her hands clasped, 4 standing.
        ClipSpec(artwork:.delight,directory:"Delight",option:"--delight-root",
                 side:1254,frameCount:5,fps:10,stateSet:"standing_actions",state:"delight",
                 baseKey:"PetDelightBaseSHA256",manifestKey:"PetDelightManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetOmikujiManifestSHA256") == nil ? [] : [
        // The same kind of pose table for the day's fortune: 0 standing, 1 box upright, 2 box tilted mid-shake, 3 slip shown, 4 standing.
        ClipSpec(artwork:.omikuji,directory:"Omikuji",option:"--omikuji-root",
                 side:1254,frameCount:5,fps:10,stateSet:"standing_actions",state:"omikuji",
                 baseKey:"PetOmikujiBaseSHA256",manifestKey:"PetOmikujiManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetOrbsManifestSHA256") == nil ? [] : [
        // Not a pose of hers: two yin-yang orbs on a transparent canvas, drawn over the two busiest work tables.
        // 48 frames turn them once; the 49th repeats the first so the package ends where it starts.
        ClipSpec(artwork:.orbs,directory:"Orbs",option:"--orbs-root",
                 side:596,frameCount:49,fps:10,stateSet:"work_overlays",state:"yinyang_orbs",
                 baseKey:"PetOrbsBaseSHA256",manifestKey:"PetOrbsManifestSHA256",
                 placement:.full,supportEdge:586.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetWorkInterludeManifestSHA256") == nil ? [] : [
        // Light-work interludes at the tea table's scale without the meal: a pose table (0 and 10 the base; 1-3 the
        // talisman, 4-6 the offerings, 7-9 the doze) that the three work_* actions index.
        ClipSpec(artwork:.workInterlude,directory:"WorkInterlude",option:"--work-interlude-root",
                 side:596,frameCount:11,fps:10,stateSet:"work_actions",state:"work_interludes",
                 baseKey:"PetWorkInterludeBaseSHA256",manifestKey:"PetWorkInterludeManifestSHA256",
                 placement:.full,supportEdge:585.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetGuestManifestSHA256") == nil ? [] : [
        // The first guest, also not a pose of hers: Marisa dropping in on the tea after work. Drawn over the tea break in the
        // same rectangle: her flight in and out on a transparent canvas, the seated scenes whole. `GuestVisit` says which
        // frame is on screen when; frames 0 and the last are the seated scene, the package base.
        ClipSpec(artwork:.guestMarisa,directory:"Guest",option:"--guest-root",
                 side:596,frameCount:GuestVisit.packageFrames,fps:10,stateSet:"guests",state:"marisa_tea",
                 baseKey:"PetGuestBaseSHA256",manifestKey:"PetGuestManifestSHA256",
                 placement:.full,supportEdge:586.0/596,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetRebattleManifestSHA256") == nil ? [] : [
        // The same kind of pose table for trying again after a failure: 0 standing, 1 talismans drawn, 2 arm half way out, 3 talismans fanned, 4 standing.
        ClipSpec(artwork:.rebattle,directory:"Rebattle",option:"--rebattle-root",
                 side:1254,frameCount:5,fps:10,stateSet:"standing_actions",state:"rebattle",
                 baseKey:"PetRebattleBaseSHA256",manifestKey:"PetRebattleManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetExecutionManifestSHA256") == nil ? [] : [
        // The Fantasy Seal after one poke too many: 0 standing, 1–3 the approved gohei poses, 4 the spell, 5 the burst, 6 job done, 7 standing.
        ClipSpec(artwork:.execution,directory:"Execution",option:"--execution-root",
                 side:1254,frameCount:8,fps:10,stateSet:"standing_actions",state:"execution",
                 baseKey:"PetExecutionBaseSHA256",manifestKey:"PetExecutionManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetFloatManifestSHA256") == nil ? [] : [
        // The same kind of pose table for being carried: 0 standing, 1 and 2 floating with the cloth fluttering, 3 standing.
        ClipSpec(artwork:.float,directory:"Float",option:"--float-root",
                 side:1254,frameCount:4,fps:10,stateSet:"standing_actions",state:"float",
                 baseKey:"PetFloatBaseSHA256",manifestKey:"PetFloatManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetSweepManifestSHA256") == nil ? [] : [
        // The same kind of pose table for sweeping the grounds: 0 standing, 1 broom to one side, 2 broom to the other, 3 standing.
        ClipSpec(artwork:.sweep,directory:"Sweep",option:"--sweep-root",
                 side:1254,frameCount:4,fps:10,stateSet:"standing_actions",state:"sweep",
                 baseKey:"PetSweepBaseSHA256",manifestKey:"PetSweepManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetSitManifestSHA256") == nil ? [] : [
        // Lowering herself at the standing scale: 0 standing, 1 knees bent, 2 kneeling, 3 standing.
        // Only the display bridge shows these, before and after its smoke.
        ClipSpec(artwork:.sit,directory:"Sit",option:"--sit-root",
                 side:1254,frameCount:5,fps:10,stateSet:"standing_actions",state:"sit",
                 baseKey:"PetSitBaseSHA256",manifestKey:"PetSitManifestSHA256",
                 placement:.full,supportEdge:1230.0/1254.0,
                 frameFile:{ index in String(format:"frames/frame_%03d.png",index) })
    ]) + (Bundle.main.object(forInfoDictionaryKey:"PetSleepManifestSHA256") == nil ? [] : [
        ClipSpec(artwork:.sleeping,directory:"Sleep",option:"--sleep-root",
                 side:1254,frameCount:nightSleepBuild ? 6 : (sleepChainPreview ? 5 : 1),fps:sleepPoseTable ? 5 : 1,
                 stateSet:nightSleepBuild ? "night_sleep" : (sleepChainPreview ? "sleep_chain_panel_v2" : "sleep_table_selected_v1"),
                 state:nightSleepBuild ? "relay" : (sleepChainPreview ? "timing_preview" : "static_preview"),
                 baseKey:"PetSleepBaseSHA256",manifestKey:"PetSleepManifestSHA256",
                 placement:.supportAligned(scale:0.8482811774958408,xFraction:0.0751829509829442),
                 supportEdge:1207.0/1254,frameFile:{i in nightSleepBuild ? ["base.png","poses/awake.png","poses/yawn.png","poses/drowsy.png","poses/breath.png","base.png"][i]
                              : (sleepChainPreview ? ["base.png","poses/awake.png","poses/yawn.png","poses/drowsy.png","base.png"][i] : "base.png")})
    ])



    static func named(_ artwork: PetArtwork) -> ClipSpec {
        registry.first { $0.artwork == artwork } ?? registry[0]
    }
}

/// The loaded registry. Every drawing path looks a clip up here, so none of them
/// branches on a particular artwork name.
struct ClipSet {
    private let clips: [PetArtwork: Clip]
    init(_ clips: [PetArtwork: Clip]) { self.clips = clips }
    subscript(_ artwork: PetArtwork) -> Clip { clips[artwork] ?? clips[ClipSpec.registry[0].artwork]! }
    var all: [Clip] { ClipSpec.registry.map { self[$0.artwork] } }
    func contains(_ artwork: PetArtwork) -> Bool { clips[artwork] != nil }
    func isVerified(_ artwork: PetArtwork) -> Bool { clips[artwork]?.fallback == nil }
    /// Existing idle/manual actions depend only on their two historical core clips.
    /// A damaged optional work-tier package must degrade that slice, not disable unrelated actions.
    var verified: Bool { isVerified(.standing) && isVerified(.eating) }
    var animated: Bool { all.contains { $0.images.count > 1 } }
}

struct Clip {
    let base: NSImage
    let alpha: NSBitmapImageRep
    let images: [NSImage]
    let durations: [Double]
    let fallback: String?
    var total: Double { durations.reduce(0, +) }
    func index(at seconds: Double) -> Int {
        guard images.count > 1, total > 0 else { return 0 }
        let t = max(0, seconds).truncatingRemainder(dividingBy: total)
        var boundary = 0.0
        for (index, duration) in durations.enumerated() {
            boundary += duration
            if t + 0.00000001 < boundary { return index }
        }
        return 0
    }
    static func load(root: URL, spec: ClipSpec, baseSHA: String, manifestSHA: String, patchesSHA: String? = nil) throws -> Clip {
        let side = spec.side, count = spec.frameCount, fps = spec.fps
        let baseData = try Data(contentsOf: root.appendingPathComponent("base.png"))
        try require(digest(baseData) == baseSHA, "静态基准校验失败")
        guard let base = NSImage(data: baseData), let alpha = NSBitmapImageRep(data: baseData),
              alpha.pixelsWide == side, alpha.pixelsHigh == side, alpha.hasAlpha else {
            throw AssetFailure(message: "静态基准不是有效的 \(side)×\(side) 透明 PNG")
        }
        do {
            let bytes = try Data(contentsOf: root.appendingPathComponent("source.json"))
            try require(digest(bytes) == manifestSHA, "动画清单校验失败")
            let m = try JSONDecoder().decode(Manifest.self, from: bytes)
            try require(m.exact_frame_source_version == 1 && m.character == "reimu" &&
                m.state_set == spec.stateSet && m.state == spec.state, "动画身份不匹配")
            try require(m.canvas.width == side && m.canvas.height == side && m.playback.frame_count == count &&
                m.frames.count == count && m.playback.loop && m.playback.fps == Double(fps), "动画规格不匹配")
            try require(m.base.file == "base.png" && m.base.sha256 == baseSHA, "基准绑定不匹配")
            // A slimmed package ships most frames as their changed rectangle only (see FramePatches.swift).
            var table: FramePatchTable?
            if let patchesSHA {
                let bytes = try Data(contentsOf: root.appendingPathComponent("patches.json"))
                try require(digest(bytes) == patchesSHA, "补丁表校验失败")
                table = try JSONDecoder().decode(FramePatchTable.self, from: bytes)
                try require(table?.frame_patch_version == 1, "补丁表版本不匹配")
            }
            var cache = [baseSHA: base], images = [NSImage](), durations = [Double]()
            for (i, frame) in m.frames.enumerated() {
                let expectedFile = spec.frameFile(i)
                try require(frame.file == expectedFile && frame.duration_ms == 1000 / fps, "帧路径或时序不匹配")
                if table?.shared.contains(frame.file) == true {
                    // A shared frame is never shipped; a file at its path means the package was altered.
                    try require(!FileManager.default.fileExists(atPath: root.appendingPathComponent(frame.file).path),
                                "第 \(i + 1) 帧不应存在")
                    guard let same = cache[frame.sha256] else { throw AssetFailure(message: "第 \(i + 1) 帧共用的图不在它之前") }
                    images.append(same); durations.append(Double(frame.duration_ms) / 1000); continue
                }
                let data = try Data(contentsOf: root.appendingPathComponent(frame.file))
                if let patch = table?.patches[frame.file] {
                    try require(digest(data) == patch.patch_sha256, "第 \(i + 1) 帧补丁校验失败")
                    if cache[frame.sha256] == nil {
                        guard let rep = NSBitmapImageRep(data: data), rep.pixelsWide == patch.width, rep.pixelsHigh == patch.height,
                              rep.hasAlpha, patch.x >= 0, patch.y >= 0, patch.x + patch.width <= side, patch.y + patch.height <= side else {
                            throw AssetFailure(message: "第 \(i + 1) 帧补丁不是有效透明 PNG")
                        }
                        cache[frame.sha256] = PatchedFrame(baseData: baseData, patchData: data, x: patch.x, y: patch.y, side: side,
                                                           pixelsSHA: patch.pixels_sha256, label: "\(spec.directory)/\(frame.file)")
                    }
                    images.append(cache[frame.sha256]!); durations.append(Double(frame.duration_ms) / 1000); continue
                }
                try require(digest(data) == frame.sha256, "第 \(i + 1) 帧校验失败")
                if cache[frame.sha256] == nil {
                    guard let image = NSImage(data: data), let rep = NSBitmapImageRep(data: data),
                          rep.pixelsWide == side, rep.pixelsHigh == side, rep.hasAlpha else {
                        throw AssetFailure(message: "第 \(i + 1) 帧不是有效透明 PNG")
                    }
                    cache[frame.sha256] = image
                }
                images.append(cache[frame.sha256]!); durations.append(Double(frame.duration_ms) / 1000)
            }
            try require(m.frames.first?.sha256 == baseSHA && m.frames.last?.sha256 == baseSHA, "循环首尾不匹配")
            return Clip(base: base, alpha: alpha, images: images, durations: durations, fallback: nil)
        } catch {
            return Clip(base: base, alpha: alpha, images: [base], durations: [0], fallback: error.localizedDescription)
        }
    }
}

func fit(_ proposed: NSRect, in screen: NSRect) -> NSRect {
    let side = max(1, min(proposed.width, screen.width, screen.height))
    return NSRect(x: min(max(proposed.minX, screen.minX), screen.maxX - side),
                  y: min(max(proposed.minY, screen.minY), screen.maxY - side), width: side, height: side)
}
func translated(_ origin: NSPoint, from start: NSPoint, to end: NSPoint) -> NSPoint {
    NSPoint(x: origin.x + end.x - start.x, y: origin.y + end.y - start.y)
}

/// The way back to her corner: a straight line, eased at both ends, over a time that grows with the distance.
enum FlightPath {
    static func duration(distance: CGFloat) -> Double { min(1.1, max(0.45, Double(distance) / 900)) }
    static func ease(_ progress: Double) -> Double { let t = min(1, max(0, progress)); return t * t * (3 - 2 * t) }
    static func origin(from: NSPoint, to: NSPoint, progress: Double) -> NSPoint {
        let e = CGFloat(ease(progress)); return NSPoint(x: from.x + (to.x - from.x) * e, y: from.y + (to.y - from.y) * e)
    }
}

final class PetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
// AppKit has an upward Y axis; Harness bottom_center translation is downward.
func artworkRect(in bounds: NSRect, artwork: PetArtwork) -> NSRect {
    artworkRect(in: bounds, spec: ClipSpec.named(artwork))
}

func artworkRect(in bounds: NSRect, spec: ClipSpec) -> NSRect {
    switch spec.placement {
    case .full: return bounds
    case .inset(let x, let y, let side, let reference):
        let unit = bounds.width / reference
        return NSRect(x: bounds.minX + x * unit, y: bounds.minY + y * unit,
                      width: side * unit, height: side * unit)
    case .supportAligned(let scale, let xFraction):
        // The shoe line of the standing pose is the one ground truth both poses share.
        let shoeFromBottom = 1 - ClipSpec.named(.standing).supportEdge
        let drawn = scale * bounds.width
        return NSRect(x: bounds.minX + xFraction * bounds.width,
                      y: bounds.minY + shoeFromBottom * bounds.height
                         - (1 - spec.supportEdge) * drawn,
                      width: drawn, height: drawn)
    }
}

/// Each drawing decoded and scaled once to the exact pixels it covers in the pet window, so a frame tick
/// is a one-to-one copy instead of a PNG decode, a colour conversion and a 1254 → 320 px resample.
/// An entry is the whole window with the drawing already placed in its rectangle, so fractional
/// placements keep the same pixels as drawing the PNG straight into the window.
final class ScaledFrames {
    final class Entry {
        let rect: NSRect, bounds: NSRect, pixels: CGSize, space: CGColorSpace, image: CGImage
        init(rect: NSRect, bounds: NSRect, pixels: CGSize, space: CGColorSpace, image: CGImage) {
            self.rect = rect; self.bounds = bounds; self.pixels = pixels; self.space = space; self.image = image
        }
    }
    private let cache = NSCache<NSImage, Entry>()
    init(megabytes: Int = 64) { cache.totalCostLimit = megabytes << 20 }
    func image(_ drawing: NSImage, in rect: NSRect, bounds: NSRect, pixels: CGSize, space: CGColorSpace) -> CGImage? {
        if let hit = cache.object(forKey: drawing), hit.rect == rect, hit.bounds == bounds, hit.pixels == pixels, hit.space == space {
            return hit.image
        }
        let width = Int(pixels.width), height = Int(pixels.height)
        guard width > 0, height > 0, bounds.width > 0, bounds.height > 0,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        context.scaleBy(x: pixels.width / bounds.width, y: pixels.height / bounds.height)
        context.translateBy(x: -bounds.minX, y: -bounds.minY)
        context.interpolationQuality = .high
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.current?.imageInterpolation = .high
        drawing.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        guard let made = context.makeImage() else { return nil }
        cache.setObject(Entry(rect: rect, bounds: bounds, pixels: pixels, space: space, image: made), forKey: drawing, cost: width * height * 4)
        return made
    }
}

final class PetView: NSView {
    weak var owner: PetApp?
    /// Set on every frame tick; only a different drawing asks for a repaint.
    var image: NSImage? { didSet { if image !== oldValue { needsDisplay = true } } }
    let frames = ScaledFrames()
    /// Smoke of the display bridge, drawn over the character while a pose family changes.
    var overlay: NSImage? { didSet { if overlay !== oldValue { needsDisplay = true } } }
    /// What floats beside her (the yin-yang orbs), drawn in the same rectangle as her own drawing.
    var companion: NSImage? { didSet { if companion !== oldValue { needsDisplay = true } } }
    var companionAlpha: CGFloat = 1 { didSet { if companionAlpha != oldValue && companion != nil { needsDisplay = true } } }
    /// Points the whole drawing is pushed sideways this tick (the Fantasy Seal's burst).
    var shake: CGFloat = 0 { didSet { if shake != oldValue { needsDisplay = true } } }
    var dragging = false, pointerHeld = false
    var pointerStart = NSPoint.zero, windowStart = NSPoint.zero
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill(); dirtyRect.fill(using: .copy)
        let rect = artworkRect(in: bounds, artwork: owner?.drawnArtwork ?? .standing)
        let layers: [(NSImage?, NSRect, CGFloat)] = [(image, rect, 1), (companion, rect, companionAlpha), (overlay, bounds, 1)]
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let device = context.userSpaceToDeviceSpaceTransform
        let pixels = CGSize(width: (bounds.width * hypot(device.a, device.b)).rounded(),
                            height: (bounds.height * hypot(device.c, device.d)).rounded())
        let space = context.colorSpace ?? window?.colorSpace?.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        context.saveGState(); defer { context.restoreGState() }
        if shake != 0 { context.translateBy(x: shake, y: 0) }
        for case let (drawing?, place, alpha) in layers {
            if let scaled = frames.image(drawing, in: place, bounds: bounds, pixels: pixels, space: space) {
                context.saveGState(); context.setAlpha(alpha); context.interpolationQuality = .none
                context.draw(scaled, in: bounds); context.restoreGState()
            } else {
                NSGraphicsContext.current?.imageInterpolation = .high
                drawing.draw(in: place, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: false, hints: nil)
            }
        }
        // Her words are drawn by SpeechBalloonController in its own window beside her head.
    }
    override func mouseDown(with event: NSEvent) {
        guard let window = window else { return }
        pointerHeld = true; dragging = false; pointerStart = NSEvent.mouseLocation; windowStart = window.frame.origin
        window.ignoresMouseEvents = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard pointerHeld else { return }
        let point = NSEvent.mouseLocation
        guard dragging || hypot(point.x-pointerStart.x,point.y-pointerStart.y) >= 4 else { return }
        if !dragging { dragging = true; owner?.beginInteractionDrag() }
        owner?.moveDuringDrag(startOrigin: windowStart, startPointer: pointerStart, endPointer: NSEvent.mouseLocation)
    }
    override func mouseUp(with event: NSEvent) {
        guard pointerHeld else { return }
        pointerHeld = false
        let moved = dragging; dragging = false
        if moved { owner?.endInteractionDrag() } else { owner?.clicked() }
    }
    override func rightMouseDown(with event: NSEvent) {
        guard let menu = owner?.makeMenu() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class PetApp: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let clips: ClipSet
    var clip: Clip { clips[.eating] }
    var standing: Clip { clips[.standing] }
    var displayedArtwork: PetArtwork = .standing
    /// What the view is drawing right now. Differs from `displayedArtwork` only for the first
    /// moments of a display bridge, while the outgoing pose is still under the smoke.
    var drawnArtwork: PetArtwork = .standing
    var bridgeArt: BridgeArt?
    var bridgePlan = [DisplayBridge.Step]()
    var bridgeStarted: Double?
    var bridgeFrom: (image: NSImage, artwork: PetArtwork)?
    var lastOutput: PetPresentation?
    var lastImage: NSImage?
    var bridgeEnabled: Bool { !preferences.bool(forKey: "noBridge") }
    var bridgeAvailable: Bool { bridgeArt?.failure == nil && bridgeArt?.puffs.count == 4 }
    var showingAnnoyed = false
    var displayedAlpha: NSBitmapImageRep {
        if showingAnnoyed, let alpha = reaction.alpha { return alpha }
        return clips[displayedArtwork].alpha
    }
    let reaction: ReactionArt
    let preferences: UserDefaults
    let qa: Bool
    var panel: PetPanel!, view: PetView!, status: NSStatusItem!
    var statusBubble: StatusBubbleController!
    let balloon = SpeechBalloonController()
    var balloonStyle = BalloonStyle.speech
    var unitBounds = [String: NSRect]()
    var timer: Timer?, pointerTimer: Timer?
    var workTimer: Timer?
    var workStatus = WorkStatus()
    var requestPanel: RequestPanel?
    /// 「帮我办事」; made the first time it is asked for, and only in the Skydive preview.
    var errand: ErrandController?
    var openRequestURL: (URL) -> Bool = { NSWorkspace.shared.open($0) }
    let behavior = PetBehavior(now:ProcessInfo.processInfo.systemUptime)
    var contextMenuOpen = false
    var reactionCaption = ""
    /// Whose words the balloon holds: Reimu's, or Marisa's while she sits at the tea table.
    var captionByGuest = false
    var behaviorNode = "disconnected"
    var now: Double { ProcessInfo.processInfo.systemUptime }
    var workStatePath: URL {
        if let path = option("--work-state-path") { return URL(fileURLWithPath:path) }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/ReimuCompanion/snapshot.json")
    }
    var playing = false, suspended = false, placing = false
    var frameIndex = 0
    var paused: Bool { preferences.bool(forKey: "paused") }
    var reduced: Bool { preferences.bool(forKey: "reduced") || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    var availableWorkTiers: Set<Int> {
        var result = Set<Int>()
        if clips.contains(.workEatingTier1) && clips.isVerified(.workEatingTier1) { result.insert(1) }
        if clips.contains(.workEatingTier2) && clips.isVerified(.workEatingTier2) { result.insert(2) }
        if clips.contains(.workEatingTier3) && clips.isVerified(.workEatingTier3) { result.insert(3) }
        if clips.contains(.workEatingTier4) && clips.isVerified(.workEatingTier4) { result.insert(4) }
        if clips.contains(.workEatingTier5) && clips.isVerified(.workEatingTier5) { result.insert(5) }
        return result
    }

    /// A damaged or missing tea package simply means she stands up when a round ends.
    var teaAvailable: Bool { clips.contains(.teaBreak) && clips.isVerified(.teaBreak) }
    /// Without the kotatsu drawings the winter break is the tea break, as in the other seasons.
    var kotatsuAvailable: Bool { clips.contains(.kotatsu) && clips.isVerified(.kotatsu) }
    /// The seasonal breaks whose drawings loaded; a missing one leaves that season with the tea.
    var seasonalAvailable: Set<SeasonalBreak> {
        Set(SeasonalBreak.allCases.filter { clips.contains($0.artwork) && clips.isVerified($0.artwork) })
    }
    /// Without the yawn drawings a sleepy click is answered with the ordinary blink.
    var yawnAvailable: Bool { clips.contains(.yawn) && clips.isVerified(.yawn) }
    /// Night sleep needs its packaged poses; the menu switch and a pause both keep her standing.
    var nightSleepAvailable: Bool { nightSleepBuild && clips.contains(.sleeping) && clips.isVerified(.sleeping) }
    var nightSleepEnabled: Bool { !preferences.bool(forKey: "noNightSleep") }
    var nightSleepAllowed: Bool { nightSleepAvailable && nightSleepEnabled && !paused && !suspended }
    /// Each of these falls back to what the pet did before when its drawings are missing or damaged.
    var goheiAvailable: Bool { clips.contains(.gohei) && clips.isVerified(.gohei) }
    var floatAvailable: Bool { clips.contains(.float) && clips.isVerified(.float) }
    var sweepAvailable: Bool { clips.contains(.sweep) && clips.isVerified(.sweep) }
    var stretchAvailable: Bool { clips.contains(.stretch) && clips.isVerified(.stretch) }
    var delightAvailable: Bool { clips.contains(.delight) && clips.isVerified(.delight) }
    /// Without the omikuji drawings the first click of the day is an ordinary click.
    var omikujiAvailable: Bool { clips.contains(.omikuji) && clips.isVerified(.omikuji) }
    /// Without the talisman drawings work restarting after a failure starts like any other.
    var rebattleAvailable: Bool { clips.contains(.rebattle) && clips.isVerified(.rebattle) }
    /// Without the execution drawings, or with its switch off, the fourth quick click always ends with the gohei.
    var executionAvailable: Bool { clips.contains(.execution) && clips.isVerified(.execution) && goheiAvailable }
    var executionEnabled: Bool { !preferences.bool(forKey: "noExecution") }
    var executionAllowed: Bool { executionAvailable && executionEnabled }
    /// Without the orb drawings nothing floats beside her however busy the work gets.
    var orbsAvailable: Bool { clips.contains(.orbs) && clips.isVerified(.orbs) }
    /// The menu switch for the orbs; on by default.
    var orbsEnabled: Bool { !preferences.bool(forKey: "noOrbs") }
    var orbsAllowed: Bool { orbsAvailable && orbsEnabled }
    /// Without Marisa's drawings nobody drops by the break.
    var guestAvailable: Bool { clips.contains(.guestMarisa) && clips.isVerified(.guestMarisa) }
    /// The menu switch for guests; on by default, like night sleep.
    var guestEnabled: Bool { !preferences.bool(forKey: "noGuests") }
    /// MacOps news (~/.local/share/macops/state): she says it; the status panel shows the whole picture.
    lazy var macops = MacOpsFeed(root: option("--macops-root").map { URL(fileURLWithPath: $0) } ?? MacOpsFeed.defaultRoot)
    lazy var macopsPanel: MacOpsPanelController = {
        let controller = MacOpsPanelController()
        controller.onOpen = { [weak self] in self?.openMacOpsLink($0) }
        return controller
    }()
    /// The switch for her MacOps news; on by default. Off, nothing is said, but the panel and the unread count stay.
    var macopsEnabled: Bool { !preferences.bool(forKey: "noMacOps") }
    /// Events read since the panel was last opened, newest last.
    var macopsUnread = [MacOpsEvent]()
    /// Events read while she could not say them (display asleep, switch off for a moment); said at the next chance.
    var macopsPending = [MacOpsEvent]()
    var macopsAlertedAt = -Double.infinity
    var macopsTick = 0
    /// Dot's messages (~/.local/share/reimu-pet/dot): Dot leaves them there with `--dot-say`; she announces them and the panel shows them.
    lazy var dot = MacOpsFeed(root: option("--dot-root").map { URL(fileURLWithPath: $0) } ?? DotInbox.defaultRoot)
    lazy var dotPanel = MacOpsPanelController.forDot()
    /// The switch for announcing Dot's messages; on by default. Off, nothing is said, but the panel and the unread count stay.
    var dotEnabled: Bool { !preferences.bool(forKey: "noDot") }
    /// Messages not yet opened, newest last. They are remembered across restarts, and while there are any her announcement
    /// stays over her head until she is clicked.
    var dotUnread = [MacOpsEvent]() {
        didSet {
            if dotUnread.map(\.id) != oldValue.map(\.id) { preferences.set(dotUnread.map(\.id), forKey: "dotUnreadIDs") }
            syncDotNotice()
        }
    }
    /// An errand in hand speaks first; Dot's unread words come back when it is put away.
    func syncDotNotice() { behavior.standingNotice = errand?.notice ?? (dotEnabled && !dotUnread.isEmpty ? DotInbox.line(for: dotUnread).text : nil) }
    var dotPending = [MacOpsEvent]()
    var dotAlertedAt = -Double.infinity
    var dotTick = 0
    var guestAllowed: Bool { guestAvailable && guestEnabled }
    var interludeAvailable: Bool { clips.contains(.workInterlude) && clips.isVerified(.workInterlude) }
    /// The menu switch for the work interludes; on by default.
    var interludeEnabled: Bool { !preferences.bool(forKey: "noInterludes") }
    var interludeAllowed: Bool { interludeAvailable && interludeEnabled }
    /// Moves her window along the way back to her corner while she flies there.
    var flightTimer: Timer?
    /// Without the sit drawings a change of pose family is covered by smoke alone.
    var sitAvailable: Bool { clips.contains(.sit) && clips.isVerified(.sit) }
    /// Without the droop drawings a failure keeps the eyelid wince on the standing pose.
    var droopAvailable: Bool { clips.contains(.droop) && clips.isVerified(.droop) }
    /// The approved slouch loop, also shown while the observed work waits for the user.
    var slouchAvailable: Bool { ClipSpec.registry.contains(where:{$0.artwork == .slouch}) && clips[.slouch].fallback == nil }

    init(clips: ClipSet, reaction: ReactionArt, preferences: UserDefaults, qa: Bool) {
        self.clips = clips; self.reaction = reaction; self.preferences = preferences; self.qa = qa
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if !qa {
            // Idle is plain standing unless the user opts back in; self-tests keep the pool on.
            behavior.idleAutonomy = qa || preferences.bool(forKey: "idleActivities")
            behavior.onTrace = { kind, detail in PetLog.shared.write(kind, detail) }
            // The shrine's tally survives a relaunch on the same day.
            behavior.restoreTally(day: preferences.integer(forKey: "tallyDay"), visitors: preferences.integer(forKey: "tallyVisitors"))
            behavior.onTally = { [weak self] day, visitors in
                self?.preferences.set(day, forKey: "tallyDay"); self?.preferences.set(visitors, forKey: "tallyVisitors")
            }
            // So does the day's fortune: one draw a day, however often the app restarts.
            behavior.restoreFortune(day: preferences.integer(forKey: "fortuneDay"), name: preferences.string(forKey: "fortune") ?? "")
            behavior.restoreGuest(day: preferences.integer(forKey: "guestDay"))
            behavior.onGuest = { [weak self] day in self?.preferences.set(day, forKey: "guestDay") }
            behavior.onFortune = { [weak self] day, fortune in
                self?.preferences.set(day, forKey: "fortuneDay"); self?.preferences.set(fortune, forKey: "fortune")
            }
            // She remarks on real work events unless muted; self-tests keep her silent.
            behavior.remarksEnabled = !preferences.bool(forKey: "muteRemarks")
            behavior.clock = {
                let parts = Calendar.current.dateComponents([.hour, .month, .day], from: Date())
                return PetClock(hour: parts.hour ?? 12, month: parts.month ?? 1, day: parts.day ?? 15)
            }
            PetLog.shared.write("launch", ["version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
                                           "build": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "",
                                           "bundle": appID, "preview": previewBuild ? "true" : "false",
                                           "pid": String(ProcessInfo.processInfo.processIdentifier),
                                           "animation": clip.fallback == nil ? "verified" : "fallback",
                                           "standing": standing.fallback == nil ? "verified" : "fallback"])
        }
        view = PetView(frame: NSRect(x: 0, y: 0, width: 240, height: 240)); view.owner = self
        view.setAccessibilityElement(true); view.setAccessibilityRole(.image)
        view.setAccessibilityLabel("灵梦桌宠，拖动可移动，右键打开菜单")
        panel = PetPanel(contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = previewBuild ? "灵梦桌宠预览" : "灵梦桌宠"
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
        panel.level = .floating; panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = view; panel.delegate = self; panel.ignoresMouseEvents = true
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusBubble = StatusBubbleController(expanded: !preferences.bool(forKey: "statusBubbleCollapsed"))
        statusBubble.onRequests = { [weak self] in self?.showRequests() }
        statusBubble.onToggle = { [weak self] in self?.toggleStatusBubble() }
        statusBubble.content.contextMenu = { [weak self] in self?.makeMenu() ?? NSMenu() }
        statusBubble.update(workStatus)
        status.button?.title = previewBuild ? "灵梦预览" : "灵梦"
        status.button?.toolTip = "灵梦桌宠 · 拖动移动，右键设置"
        status.menu = makeMenu()
        if qa { behavior.setBase("idle",now:now) }
        restorePosition(); panel.orderFrontRegardless(); statusBubble.panel.orderFrontRegardless(); pollWorkState()
        if !qa { pollMacOps(force: true); pollDot(force: true) }
        if !qa { behavior.greet(now:now, yawn:yawnAvailable && !paused && !reduced, sweep:sweepAvailable && !paused && !reduced) }
        syncPlayback()
        if !qa {
            workTimer = Timer(timeInterval:1,repeats:true) { [weak self] _ in
                self?.pollWorkState()
                self?.pollMacOps()
                self?.pollDot()
                if let self, let errand = self.errand { errand.tick(now: self.now) }
                if self?.playing == false { self?.drawCurrent() }
            }
            RunLoop.main.add(workTimer!,forMode:.common)
        }
        pointerTimer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in self?.updateHitTest() }
        RunLoop.main.add(pointerTimer!, forMode: .common)
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(accessibilityChanged), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self, selector: #selector(sleepNow), name: name, object: nil)
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(wakeNow), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if qa { DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { self.selfTest() } }
        if previewBuild && !qa && CommandLine.arguments.contains("--preview-slouch") {
            previewSlouch()
        }
        if previewBuild && !qa && CommandLine.arguments.contains("--preview-sleep-chain") { previewSleepChain() }
        if previewBuild && !qa && CommandLine.arguments.contains("--preview-sleep") { previewSleep() }
        if errandEnabled && !qa { errandLaunch() }
        if let path = option("--launch-report") {
            let info: [String: Any] = ["pid": ProcessInfo.processInfo.processIdentifier, "window_id": panel.windowNumber,
                "frames": clip.images.count, "bundle": Bundle.main.bundlePath, "fallback": clip.fallback ?? "none",
                "floating": panel.level == .floating, "opaque": panel.isOpaque, "size": panel.frame.width,
                "status_window_id": statusBubble.panel.windowNumber, "preview": previewBuild,
                "sleep_frames":ClipSpec.registry.contains(where:{$0.artwork == .sleeping}) ? clips[.sleeping].images.count : 0,
            "sleep_reason":ClipSpec.registry.contains(where:{$0.artwork == .sleeping}) ? (clips[.sleeping].fallback ?? "none") : "not packaged",
            "slouch_frames":ClipSpec.registry.contains(where:{$0.artwork == .slouch}) ? clips[.slouch].images.count : 0,
            "slouch_reason":ClipSpec.registry.contains(where:{$0.artwork == .slouch}) ? (clips[.slouch].fallback ?? "none") : "not packaged",
            "work_tier_1_frames":clips.contains(.workEatingTier1) ? clips[.workEatingTier1].images.count : 0,
            "work_tier_1_reason":clips.contains(.workEatingTier1) ? (clips[.workEatingTier1].fallback ?? "none") : "not packaged",
            "work_tier_2_frames":clips.contains(.workEatingTier2) ? clips[.workEatingTier2].images.count : 0,
            "work_tier_2_reason":clips.contains(.workEatingTier2) ? (clips[.workEatingTier2].fallback ?? "none") : "not packaged",
            "work_tier_3_frames":clips.contains(.workEatingTier3) ? clips[.workEatingTier3].images.count : 0,
            "work_tier_3_reason":clips.contains(.workEatingTier3) ? (clips[.workEatingTier3].fallback ?? "none") : "not packaged",
            "work_tier_4_frames":clips.contains(.workEatingTier4) ? clips[.workEatingTier4].images.count : 0,
            "work_tier_4_reason":clips.contains(.workEatingTier4) ? (clips[.workEatingTier4].fallback ?? "none") : "not packaged",
            "work_tier_5_frames":clips.contains(.workEatingTier5) ? clips[.workEatingTier5].images.count : 0,
            "work_tier_5_reason":clips.contains(.workEatingTier5) ? (clips[.workEatingTier5].fallback ?? "none") : "not packaged",
            "standing_frames":standing.images.count, "standing_fallback":standing.fallback ?? "none",
                "artwork":displayedArtwork.rawValue, "behavior":behaviorNode]
            try? JSONSerialization.data(withJSONObject: info, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: path))
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel.orderFrontRegardless(); statusBubble.panel.orderFrontRegardless(); return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        if !qa { PetLog.shared.write("quit", ["node": behaviorNode]); PetLog.shared.flush() }
        savePosition(); timer?.invalidate(); pointerTimer?.invalidate(); workTimer?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self); NotificationCenter.default.removeObserver(self)
        if qa, let domain = option("--qa-domain") { preferences.removePersistentDomain(forName: domain) }
    }
    func visibleScreen(for rect: NSRect) -> NSRect {
        let screens = NSScreen.screens.map(\.visibleFrame)
        return screens.max(by: { a, b in
            let i = a.intersection(rect), j = b.intersection(rect)
            return (i.isNull ? 0 : i.width * i.height) < (j.isNull ? 0 : j.width * j.height)
        }) ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }
    func defaultRect() -> NSRect {
        let screen = NSScreen.main?.visibleFrame ?? visibleScreen(for: .zero)
        let value = preferences.double(forKey: "size")
        let side = [160.0, 240, 320, 400].contains(value) ? value : 240
        let x = previewBuild ? screen.midX - side / 2 : screen.maxX - side - 24
        let y = previewBuild ? screen.midY : screen.minY + 12
        return fit(NSRect(x: x, y: y, width: side, height: side), in: screen)
    }
    func restorePosition() {
        var rect = defaultRect()
        if preferences.bool(forKey: "hasPosition") {
            let x = preferences.double(forKey: "x"), y = preferences.double(forKey: "y")
            if x.isFinite && y.isFinite { rect.origin = NSPoint(x: x, y: y) }
        }
        place(fit(rect, in: visibleScreen(for: rect))); savePosition()
    }
    func place(_ rect: NSRect) {
        placing = true; panel.setFrame(rect, display: true); placing = false; positionStatusBubble(); positionBalloon()
        if errand?.isOpen == true { errand?.place() }
    }
    func positionStatusBubble() {
        guard panel != nil else { return }
        statusBubble?.place(pet: panel.frame, screen: visibleScreen(for: panel.frame))
    }
    /// The balloon follows the pet and stays clear of the task-status card. Self-tests draw none.
    func positionBalloon() {
        guard panel != nil, !qa else { return }
        balloon.update(text: reactionCaption, style: balloonStyle, pet: captionByGuest ? guestRect() : characterRect(), petSize: panel.frame.width,
                       screen: visibleScreen(for: panel.frame), avoid: statusBubble?.panel.frame)
    }
    /// Where Marisa sits at the tea table, on screen: her box on the 596 px tea canvas (x 345-592, y 140-590 from the top).
    func guestRect() -> NSRect {
        let art = artworkRect(in: panel.frame, artwork: .teaBreak), u = art.width / 596
        return NSRect(x: art.minX + 345 * u, y: art.minY + (596 - 590) * u, width: (592 - 345) * u, height: (590 - 140) * u)
    }
    /// The part of the window the drawn character really covers, from the drawing's own alpha.
    /// Measured once per drawing; a seated pose is much lower than the window's top edge.
    func characterRect() -> NSRect {
        let key = showingAnnoyed ? "annoyed" : displayedArtwork.rawValue
        if unitBounds[key] == nil { unitBounds[key] = PetApp.opaqueUnitBounds(displayedAlpha) }
        let unit = unitBounds[key]!, art = artworkRect(in: panel.frame, artwork: displayedArtwork)
        return NSRect(x: art.minX + unit.minX * art.width, y: art.minY + unit.minY * art.height,
                      width: unit.width * art.width, height: unit.height * art.height)
    }
    /// Bounding box of the visibly opaque pixels as fractions of the canvas, Y up.
    static func opaqueUnitBounds(_ alpha: NSBitmapImageRep) -> NSRect {
        let w = alpha.pixelsWide, h = alpha.pixelsHigh, step = max(1, w / 200)
        var x0 = w, y0 = h, x1 = -1, y1 = -1
        for y in stride(from: 0, to: h, by: step) { for x in stride(from: 0, to: w, by: step) {
            guard (alpha.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5 else { continue }
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        } }
        guard x1 >= 0 else { return NSRect(x: 0, y: 0, width: 1, height: 1) }
        return NSRect(x: CGFloat(x0) / CGFloat(w), y: 1 - CGFloat(y1 + step) / CGFloat(h),
                      width: CGFloat(x1 + step - x0) / CGFloat(w), height: CGFloat(y1 + step - y0) / CGFloat(h))
    }
    func savePosition() {
        guard panel != nil else { return }
        preferences.set(panel.frame.minX, forKey: "x"); preferences.set(panel.frame.minY, forKey: "y")
        preferences.set(panel.frame.width, forKey: "size"); preferences.set(true, forKey: "hasPosition")
    }
    func windowDidMove(_ notification: Notification) {
        positionStatusBubble()
        positionBalloon()
        if errand?.isOpen == true { errand?.place() }
        if !placing && !view.dragging { savePosition() }
    }
    func moveDuringDrag(startOrigin: NSPoint, startPointer: NSPoint, endPointer: NSPoint) {
        panel.setFrameOrigin(translated(startOrigin, from: startPointer, to: endPointer))
    }
    func finishDrag() { place(fit(panel.frame, in: visibleScreen(for: panel.frame))); savePosition(); updateHitTest() }
    func solid(at screenPoint: NSPoint) -> Bool {
        let r = artworkRect(in: panel.frame, artwork: displayedArtwork)
        guard panel.frame.contains(screenPoint), r.contains(screenPoint) else { return false }
        let alpha = displayedAlpha
        let x = min(alpha.pixelsWide-1, max(0, Int((screenPoint.x - r.minX) / r.width * Double(alpha.pixelsWide))))
        let y = min(alpha.pixelsHigh-1, max(0, Int((r.maxY - screenPoint.y) / r.height * Double(alpha.pixelsHigh))))
        return (alpha.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.10
    }
    func updateHitTest() {
        if !view.pointerHeld { panel.ignoresMouseEvents = !solid(at: NSEvent.mouseLocation) }
        statusBubble?.updateHitTest()
    }
    @objc func toggleStatusBubble() {
        statusBubble.setExpanded(!statusBubble.expanded)
        positionBalloon()
        if errand?.isOpen == true { errand?.place() }
        preferences.set(!statusBubble.expanded, forKey: "statusBubbleCollapsed")
    }
    func log(_ kind: String, _ detail: [String: String] = [:]) {
        guard !qa else { return }
        PetLog.shared.write(kind, detail)
    }
    @objc func showRequests() {
        pollWorkState()
        guard !workStatus.pending.isEmpty else { return }
        let controller = requestPanel ?? RequestPanel()
        requestPanel = controller
        controller.onOpen = { [weak self] request, link in
            guard let self else { return false }
            // Re-read before dispatch, including the time between the last one-second poll and this click.
            self.pollWorkState()
            guard self.workStatus.pending.contains(request) else { return false }
            let opened = self.openRequestURL(link.url)
            self.log("request_open", ["tool": link.tool, "opened": String(opened)])
            return opened
        }
        controller.show(workStatus.pending, near: panel.frame)
        // Only a deliberate click gives the dialog keyboard focus. Background polls never activate the pet.
        if !qa {
            NSApp.activate(ignoringOtherApps: true)
            controller.panel.window.makeKeyAndOrderFront(nil)
        }
        log("request_panel", ["count": String(workStatus.pending.count)])
    }
    func clicked() {
        // Waiting conversations take priority without marking Dot or MacOps messages as read.
        if !workStatus.pending.isEmpty { showRequests(); return }
        // Right after she has told you something from MacOps, a click opens the details instead of poking her.
        // The same for a message from Dot; when both spoke, the click goes to whoever spoke last.
        // Dot's announcement stays up until it is answered, so its click has no time limit while the words are there.
        let aboutMacOps = !macopsUnread.isEmpty && now - macopsAlertedAt < 30
        let aboutDot = !dotUnread.isEmpty && (behavior.standingNotice != nil || now - dotAlertedAt < 30)
        if aboutDot, !aboutMacOps || dotAlertedAt >= macopsAlertedAt { log("input",["source":"click","opens":"dot"]); showDot(); return }
        if aboutMacOps { log("input",["source":"click","opens":"macops"]); showMacOps(); return }
        log("input",["source":"click"]); behavior.click(now:now); syncPlayback()
    }
    func updateStatusTitle() {
        let name = previewBuild ? "灵梦预览" : "灵梦"
        let tasks = workStatus.active > 0 ? " · \(workStatus.active)" : ""
        status.button?.title = name + tasks + (macopsUnread.isEmpty ? "" : " ⚠︎\(macopsUnread.count)") + (dotUnread.isEmpty ? "" : " ✉︎\(dotUnread.count)")
        status.button?.toolTip = workStatus.label + (macopsUnread.isEmpty ? "" : "\nMacOps：\(macopsUnread.count) 条提醒未看")
            + (dotUnread.isEmpty ? "" : "\nDot：\(dotUnread.count) 条话未看")
    }
    /// Once a second from the work timer; the files are looked at every fifth second, and read only when they changed.
    func pollMacOps(force: Bool = false) {
        macopsTick += 1
        if force || macopsTick % 5 == 0, macops.eventsChanged() || force {
            let tail = macops.readTail()
            let lastID = preferences.string(forKey: "macopsLastID"), lastTime = preferences.string(forKey: "macopsLastTime")
            let fresh = MacOpsFeed.unread(tail, lastID: lastID, lastTime: lastTime)
            // The read position is the newest event seen, read or not, so a restart never says the same thing twice.
            if let newest = tail.last, newest.id != lastID {
                preferences.set(newest.id, forKey: "macopsLastID"); preferences.set(newest.time, forKey: "macopsLastTime")
            }
            if !fresh.isEmpty {
                macopsUnread = Array((macopsUnread + fresh).suffix(50)); macopsPending += fresh
                log("macops",["new":String(fresh.count),"level":fresh.map(\.level).max()?.name ?? "info",
                              "kinds":Set(fresh.map(\.kind)).sorted().joined(separator:"+"),"first_run":lastID == nil ? "true" : "false"])
                updateStatusTitle()
                if macopsPanel.isOpen { refreshMacOpsPanel() }
            }
        }
        if macopsTick % 30 == 0, macopsPanel.isOpen { refreshMacOpsPanel() }
        // One balloon at a time: a message from Dot said a moment ago is left to be read first.
        guard !macopsPending.isEmpty, macopsEnabled, !suspended, now - dotAlertedAt >= 8 else { return }
        let batch = macopsPending; macopsPending = []
        let (line, level) = MacOpsFeed.line(for: batch)
        behavior.alert(line, level: level.rawValue, now: now)
        macopsAlertedAt = now
        syncPlayback()
    }
    func macopsPanelModel() -> MacOpsPanelModel {
        MacOpsPanelModel(summary: macops.loadSummary(), events: macops.readTail(), unread: Set(macopsUnread.map(\.id)), root: macops.root)
    }
    func refreshMacOpsPanel() { macopsPanel.update(macopsPanelModel()) }
    @objc func showMacOps() {
        macopsPanel.show(macopsPanelModel(), near: panel?.frame)
        log("macops_panel",["unread":String(macopsUnread.count)])
        macopsUnread = []; macopsPending = []; updateStatusTitle()
    }
    /// A reminder or an over-the-line row was clicked: open that conversation in its app, and get the floating panel
    /// out of its way.
    func openMacOpsLink(_ link: MacOpsLink) {
        let opened = NSWorkspace.shared.open(link.url)
        log("macops_open",["tool":link.tool,"id":link.id,"opened":opened ? "true" : "false"])
        if opened { macopsPanel.window.orderOut(nil) }
    }
    @objc func toggleMacOps() {
        preferences.set(macopsEnabled, forKey: "noMacOps")
        log("gate",["gate":"macops","value":macopsEnabled ? "true" : "false"])
    }
    /// Once a second from the work timer; Dot's inbox is looked at every other second, and read only when it changed.
    /// The log gets counts only, never the words.
    func pollDot(force: Bool = false) {
        dotTick += 1
        if force || dotTick % 2 == 0, dot.eventsChanged() || force {
            let tail = dot.readTail()
            let lastID = preferences.string(forKey: "dotLastID"), lastTime = preferences.string(forKey: "dotLastTime")
            let fresh = MacOpsFeed.unread(tail, lastID: lastID, lastTime: lastTime)
            if let newest = tail.last, newest.id != lastID {
                preferences.set(newest.id, forKey: "dotLastID"); preferences.set(newest.time, forKey: "dotLastTime")
            }
            // After a restart, what was unread before is unread again (and her words come back), without being announced twice.
            if force, dotUnread.isEmpty, let kept = preferences.stringArray(forKey: "dotUnreadIDs"), !kept.isEmpty {
                let ids = Set(kept); dotUnread = tail.filter { ids.contains($0.id) }
                if !dotUnread.isEmpty { log("dot",["restored":String(dotUnread.count)]); updateStatusTitle() }
            }
            if !fresh.isEmpty {
                dotUnread = Array((dotUnread + fresh).suffix(50)); dotPending += fresh
                log("dot",["new":String(fresh.count),"level":fresh.map(\.level).max()?.name ?? "info",
                           "chars":String(fresh.reduce(0) { $0 + $1.text.count }),"first_run":lastID == nil ? "true" : "false"])
                updateStatusTitle()
                if dotPanel.isOpen { dotPanel.updateDot(dotPanelModel()) }
            }
        }
        // One balloon at a time: MacOps news said a moment ago is left to be read first.
        guard !dotPending.isEmpty, dotEnabled, !suspended, now - macopsAlertedAt >= 8 else { return }
        let batch = dotPending; dotPending = []
        // She counts everything still unread, so the words she says are the words that stay.
        let level = DotInbox.line(for: batch).level, line = DotInbox.line(for: dotUnread.isEmpty ? batch : dotUnread).text
        behavior.alert(line, level: level.rawValue, now: now, source: "dot")
        dotAlertedAt = now
        syncPlayback()
    }
    func dotPanelModel() -> DotPanelModel { DotPanelModel(events: dot.readTail(), unread: Set(dotUnread.map(\.id)), root: dot.root) }
    @objc func showDot() {
        dotPanel.showDot(dotPanelModel(), near: panel?.frame)
        log("dot_panel",["unread":String(dotUnread.count)])
        dotUnread = []; dotPending = []; updateStatusTitle()
    }
    @objc func toggleDot() {
        preferences.set(dotEnabled, forKey: "noDot"); syncDotNotice()
        log("gate",["gate":"dot","value":dotEnabled ? "true" : "false"])
    }
    func beginInteractionDrag() { cancelFlight(); log("input",["source":"drag_begin"]); behavior.beginDrag(now:now); syncPlayback() }
    func endInteractionDrag() { log("input",["source":"drag_end"]); behavior.endDrag(now:now); finishDrag(); syncPlayback() }
    @objc func previewSleepChain() {
        guard previewBuild, sleepChainPreview, clips[.sleeping].fallback == nil else { return }
        behavior.previewSleepChain(now:now); syncPlayback()
    }
    @objc func previewSleep() {
        guard previewBuild, ClipSpec.registry.contains(where:{$0.artwork == .sleeping}), clips[.sleeping].fallback == nil else { return }
        behavior.previewSleep(now:now); syncPlayback()
    }
    @objc func previewSlouch() {
        guard previewBuild, ClipSpec.registry.contains(where:{$0.artwork == .slouch}), clips[.slouch].fallback == nil else { return }
        behavior.previewSlouch(now:now); syncPlayback()
    }
    @objc func feedOnce() { log("input",["source":"feed"]); behavior.feed(now:now); syncPlayback() }
    func image(for output: PetPresentation) -> NSImage {
        if output.usesAnnoyedArt, let image = reaction.image { return image }
        let selected = clips[output.artwork]
        return selected.images[min(output.frame,selected.images.count-1)]
    }
    func drawCurrent() {
        let output = behavior.presentation(now:now,motionAllowed:!paused && !reduced && !suspended, mealsAllowed:clips.verified && !view.pointerHeld && !contextMenuOpen, slouchAllowed:ClipSpec.registry.contains(where:{$0.artwork == .slouch}) && clips[.slouch].fallback == nil, availableWorkTiers:availableWorkTiers, teaAllowed:teaAvailable, yawnAllowed:yawnAvailable, waitSlouchAllowed:slouchAvailable, droopAllowed:droopAvailable, nightSleepAllowed:nightSleepAllowed, goheiAllowed:goheiAvailable, floatAllowed:floatAvailable, sweepAllowed:sweepAvailable, stretchAllowed:stretchAvailable, delightAllowed:delightAvailable, seasonalAllowed:seasonalAvailable, omikujiAllowed:omikujiAvailable, rebattleAllowed:rebattleAvailable,orbsAllowed:orbsAllowed,guestAllowed:guestAllowed,interludeAllowed:interludeAllowed,executionAllowed:executionAllowed)
        behaviorNode = output.node
        // Marisa's line is shown only while she is really drawn: the guest overlay needs its drawings and no bridge.
        let guestSpeaks = output.caption.isEmpty && output.guestLine != nil && guestAvailable
        reactionCaption = guestSpeaks ? output.guestLine! : output.caption
        captionByGuest = guestSpeaks
        balloonStyle = guestSpeaks ? BalloonStyle.pick(text: reactionCaption, node: "guest") : output.balloon
        positionBalloon()
        displayedArtwork = output.artwork
        showingAnnoyed = output.usesAnnoyedArt && reaction.image != nil
        let selected = clips[output.artwork]
        frameIndex = min(output.frame,selected.images.count-1)
        // Display bridge: when the pose family changes, smoke covers the cut. The model has already
        // moved on; only the picture lags, by two smoke frames.
        let current = image(for:output)
        if !qa, bridgeEnabled, bridgeAvailable, !paused, !reduced, !suspended, let previous = lastOutput, let old = lastImage,
           DisplayBridge.covers(from:previous,to:output) {
            bridgeStarted = now; bridgeFrom = (old, previous.artwork)
            bridgePlan = DisplayBridge.plan(from:PoseFamily(previous.artwork),to:PoseFamily(output.artwork),authored:sitAvailable)
            log("bridge",["from":previous.node,"to":output.node,"steps":String(bridgePlan.count)])
        } else if bridgeStarted != nil, DisplayBridge.interrupts(output) {
            // A click, a drag or a failure takes the body at once, even in the middle of a bridge.
            bridgeStarted = nil; bridgeFrom = nil
        }
        lastOutput = output; lastImage = current
        var shown = current, puff: NSImage?
        drawnArtwork = output.artwork
        if let started = bridgeStarted {
            if let step = DisplayBridge.step(at: now - started, in: bridgePlan), let art = bridgeArt, !paused, !reduced, !suspended {
                puff = step.puff.map { art.puffs[$0] }
                switch step.pose {
                case .outgoing: if let from = bridgeFrom { shown = from.image; drawnArtwork = from.artwork }
                case .bend: shown = clips[.sit].images[1]; drawnArtwork = .sit
                case .crouch: shown = clips[.sit].images[2]; drawnArtwork = .sit
                case .kneel: shown = clips[.sit].images[3]; drawnArtwork = .sit
                case .incoming: break
                }
            } else { bridgeStarted = nil; bridgeFrom = nil }
        }
        view.image = shown; view.overlay = puff
        view.shake = bridgeStarted == nil ? CGFloat(output.shake) : 0
        // The orbs belong to the busy table itself: not over a bridge's outgoing pose, and not without their drawings.
        let orbs = (bridgeStarted == nil && orbsAllowed && shown === current) ? output.orbFrame.map { clips[.orbs].images[min($0,clips[.orbs].images.count-1)] } : nil
        // Marisa flies past the break the same way, over the table scene only.
        let guestFrame = (bridgeStarted == nil && guestAvailable && shown === current) ? output.guestFrame.map { min($0,clips[.guestMarisa].images.count-1) } : nil
        var guest = guestFrame.map { clips[.guestMarisa].images[$0] }
        // While she sits at the table the frame is the whole scene: it takes the tea's place instead of lying over it.
        if let frame = guestFrame, let scene = guest, GuestVisit.isWholeScene(frame) { view.image = scene; guest = nil }
        view.companionAlpha = orbs != nil ? CGFloat(output.orbAlpha) : 1; view.companion = orbs ?? guest
        let pose = displayedArtwork == .standing ? "站姿" : (displayedArtwork == .workEatingTier1 ? "1项任务吃饭" : (displayedArtwork == .workEatingTier2 ? "2项任务吃饭" : (displayedArtwork == .workEatingTier3 ? "3项任务吃饭" : (displayedArtwork == .workEatingTier4 ? "4项任务吃饭" : (displayedArtwork == .workEatingTier5 ? "5项以上任务吃饭" : (displayedArtwork == .slouch ? "双手托腮" : (displayedArtwork == .sleeping ? (nightSleepBuild ? "伏在矮桌上睡觉" : "伏桌睡姿预览") : (displayedArtwork == .teaBreak ? "收工喝茶" : (displayedArtwork == .yawn ? "站着打哈欠" : (displayedArtwork == .droop ? "垂头叹气" : (displayedArtwork == .gohei ? "举起御币" : (displayedArtwork == .float ? "被拎着飘在空中" : (displayedArtwork == .sweep ? "拿竹扫帚扫地" : (displayedArtwork == .stretch ? "收工伸懒腰" : (displayedArtwork == .kotatsu ? "被炉里吃蜜柑" : (displayedArtwork == .delight ? "看到香火钱两眼放光" : (displayedArtwork == .breakDango ? "收工吃花见团子" : (displayedArtwork == .breakIce ? "收工吃刨冰" : (displayedArtwork == .breakPotato ? "收工吃烤红薯" : (displayedArtwork == .breakSake ? "收工晚酌" : (displayedArtwork == .omikuji ? "摇签" : (displayedArtwork == .rebattle ? "抽出符札再战" : (displayedArtwork == .workInterlude ? "干活间隙" : (displayedArtwork == .execution ? "梦想封印" : "吃饭坐姿"))))))))))))))))))))))))
        let clickAction = workStatus.pending.isEmpty ? "单击互动" : "单击查看待处理对话"
        let label = "灵梦桌宠，\(workStatus.label)，\(pose)，\(reactionCaption.isEmpty ? "" : reactionCaption + "，")\(clickAction)，拖动移动，右键菜单"
        if view.accessibilityLabel() != label { view.setAccessibilityLabel(label) }
        if playing && !output.wantsAnimation && bridgeStarted == nil {
            playing = false; timer?.invalidate(); timer = nil
        }
        if bridgeStarted != nil && timer == nil {
            // A bridge into a still pose needs the frame timer for its own 0.4 seconds.
            playing = true
            timer = Timer(timeInterval:0.05,repeats:true) { [weak self] _ in self?.drawCurrent() }
            RunLoop.main.add(timer!,forMode:.common)
        }
    }
    func pollWorkState() {
        guard !qa else { return }
        applyWorkState(WorkStatus.load(workStatePath))
    }
    func applyWorkState(_ next: WorkStatus) {
        if next != workStatus {
            log("work",["state":next.state,"active":String(next.active),"unknown":String(next.unknown),
                        "providers":next.providers.joined(separator:"+")])
            if next.pending != workStatus.pending, let requestPanel, requestPanel.isOpen {
                requestPanel.show(next.pending, near: panel.frame)
            }
            workStatus = next
            statusBubble.update(next)
            behavior.setWorkStatus(next.state,activeTaskCount:next.active,now:now)
            updateStatusTitle()
            syncPlayback()
        }
    }
    func syncPlayback() {
        playing = false; timer?.invalidate(); timer = nil
        let wants = behavior.presentation(now:now,motionAllowed:!paused && !reduced && !suspended, mealsAllowed:clips.verified && !view.pointerHeld && !contextMenuOpen, slouchAllowed:ClipSpec.registry.contains(where:{$0.artwork == .slouch}) && clips[.slouch].fallback == nil, availableWorkTiers:availableWorkTiers, teaAllowed:teaAvailable, yawnAllowed:yawnAvailable, waitSlouchAllowed:slouchAvailable, droopAllowed:droopAvailable, nightSleepAllowed:nightSleepAllowed, goheiAllowed:goheiAvailable, floatAllowed:floatAvailable, sweepAllowed:sweepAvailable, stretchAllowed:stretchAvailable, delightAllowed:delightAvailable, seasonalAllowed:seasonalAvailable, omikujiAllowed:omikujiAvailable, rebattleAllowed:rebattleAvailable,orbsAllowed:orbsAllowed,guestAllowed:guestAllowed,interludeAllowed:interludeAllowed,executionAllowed:executionAllowed).wantsAnimation
        if !paused && !reduced && !suspended && clips.animated && wants {
            playing = true
            timer = Timer(timeInterval:0.05,repeats:true) { [weak self] _ in self?.drawCurrent() }
            RunLoop.main.add(timer!,forMode:.common)
        }
        drawCurrent()
    }
    func item(_ title: String, _ action: Selector?, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key); item.target = self; return item
    }
    func makeMenu() -> NSMenu {
        let menu = NSMenu(); menu.delegate = self; menu.autoenablesItems = false
        let headingText = displayedArtwork == .workEatingTier1 ? "灵梦 · 1项任务吃饭" : (displayedArtwork == .workEatingTier2 ? "灵梦 · 2项任务吃饭" : (displayedArtwork == .workEatingTier3 ? "灵梦 · 3项任务吃饭" : (displayedArtwork == .workEatingTier4 ? "灵梦 · 4项任务吃饭" : (displayedArtwork == .workEatingTier5 ? "灵梦 · 5项以上任务吃饭" : (displayedArtwork == .teaBreak ? "灵梦 · 收工喝茶" : (displayedArtwork == .kotatsu ? "灵梦 · 被炉蜜柑" : (displayedArtwork == .breakDango ? "灵梦 · 花见团子" : (displayedArtwork == .breakIce ? "灵梦 · 刨冰" : (displayedArtwork == .breakPotato ? "灵梦 · 烤红薯" : (displayedArtwork == .breakSake ? "灵梦 · 晚酌" : (displayedArtwork == .slouch ? "灵梦 · 双手托腮" : (displayedArtwork == .sleeping ? "灵梦 · 伏桌睡觉" : "灵梦 · 常态站姿"))))))))))))
        // The top level stays short: one status line, four actions, three submenus and Quit.
        // Everything that is only read, never clicked, lives under 更多.
        var details = [NSMenuItem](), warnings = [NSMenuItem]()
        let heading = item(headingText, nil); heading.isEnabled = false; details.append(heading)
        if !qa {
            let waiting = !workStatus.pending.isEmpty
            let current = waiting ? item("查看输入或审批请求（\(workStatus.pending.count)）…", #selector(showRequests))
                                  : item(workStatus.label, nil)
            current.isEnabled = waiting; menu.addItem(current)
            for provider in ["codex","claude"] {
                let label = provider == "codex" ? "Codex" : "Claude Code"
                let line = item(label + (workStatus.providers.contains(provider) ? "：已收到事件" : "：尚未收到事件"),nil)
                line.isEnabled = false; details.append(line)
            }
            if workStatus.unknown > 0 {
                let unknown = item("另有 \(workStatus.unknown) 项状态待确认",nil); unknown.isEnabled = false; details.append(unknown)
            }
            // Every round of real work that ended today counts as one visitor to the shrine.
            let tally = item("今日参拜：\(behavior.visitorCount()) 位",nil); tally.isEnabled = false
            tally.toolTip = "每结束一轮持续 45 秒以上的工作，算一位参拜客；零点清零"; details.append(tally)
            if omikujiAvailable {
                let drawn = behavior.todayFortune()
                // The slip leans on the pleasant surprises (Chance.luck): say which way, in a word.
                let lean = drawn.map { Chance.luck($0) > 1 ? "，好事多些" : (Chance.luck($0) < 1 ? "，好事少些" : "") } ?? ""
                let fortune = item("今日运势：" + (drawn?.name ?? "还没抽") + lean,nil); fortune.isEnabled = false
                fortune.toolTip = "每天第一次点站着的她，会抽一支御神签；没人点的话，她收工站起来时自己抽。吉签的日子当季点心、晚酌和来客多一些，凶签少一些"; details.append(fortune)
            }
            if guestAvailable && behavior.guestCameToday() {
                let came = item("今天魔理沙来过了",nil); came.isEnabled = false; details.append(came)
            }
        } else {
            let current = item(headingText,nil); current.isEnabled = false; menu.addItem(current)
        }
        if let reason = clip.fallback {
            let warning = item("动画不可用，已显示静态原图", nil); warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if let reason = standing.fallback {
            let warning = item("站姿眨眼不可用，已保持原站姿",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.workEatingTier1), let reason = clips[.workEatingTier1].fallback {
            let warning = item("1项任务姿态不可用，已安全降级为站姿",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.workEatingTier2), let reason = clips[.workEatingTier2].fallback {
            let warning = item("2项任务动画不可用，已安全降级为站姿",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.workEatingTier3), let reason = clips[.workEatingTier3].fallback {
            let warning = item("3项任务姿态不可用，已安全降级为站姿",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.workEatingTier4), let reason = clips[.workEatingTier4].fallback {
            let warning = item("4项任务姿态不可用，已安全降级为站姿",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.workEatingTier5), let reason = clips[.workEatingTier5].fallback {
            let warning = item("5项以上任务姿态不可用，已安全降级为站姿",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.yawn), let reason = clips[.yawn].fallback {
            let warning = item("哈欠不可用，困的时候只眨眼",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.droop), let reason = clips[.droop].fallback {
            let warning = item("垂头叹气不可用，出错时只皱一下眼",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.workInterlude), let reason = clips[.workInterlude].fallback {
            let warning = item("干活间隙的图不可用，干活时只吃饭",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.guestMarisa), let reason = clips[.guestMarisa].fallback {
            let warning = item("魔理沙的图不可用，收工时没人来串门",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.orbs), let reason = clips[.orbs].fallback {
            let warning = item("阴阳玉不可用，任务再多身边也不浮出",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        for (artwork, text) in [(PetArtwork.breakDango, "花见团子不可用，春天收工后照常喝茶"), (.breakIce, "刨冰不可用，夏天收工后照常喝茶"),
                                (.breakPotato, "烤红薯不可用，秋天收工后照常喝茶"), (.breakSake, "晚酌不可用，晚上收工后照常喝茶")] {
            if clips.contains(artwork), let reason = clips[artwork].fallback {
                let warning = item(text,nil); warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
            }
        }
        if clips.contains(.kotatsu), let reason = clips[.kotatsu].fallback {
            let warning = item("被炉不可用，冬天收工后照常喝茶",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if clips.contains(.teaBreak), let reason = clips[.teaBreak].fallback {
            let warning = item("收工茶不可用，一轮结束后直接站立",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if let reason = reaction.failure {
            let warning = item("生气表情不可用，连点仅显示文字",nil)
            warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        for (artwork, text) in [(PetArtwork.gohei, "御币不可用，第四下点击用原来的生气图"), (.float, "飘浮不可用，拖动时保持站姿"),
                                (.sweep, "扫地不可用，早晨问候和待机都不扫地"), (.sit, "坐下和站起不可用，换姿势只冒烟"),
                                (.stretch, "伸懒腰不可用，收工后直接站着"), (.delight, "喜色不可用，参拜客多了也只伸懒腰"),
                                (.omikuji, "御神签不可用，每天第一下点击不抽签"), (.rebattle, "符札不可用，失败后重来时直接坐下"),
                                (.execution, "梦想封印不可用，连点只举御币")] {
            if clips.contains(artwork), let reason = clips[artwork].fallback {
                let warning = item(text,nil); warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
            }
        }
        if nightSleepBuild, clips.contains(.sleeping), let reason = clips[.sleeping].fallback {
            let warning = item("睡姿不可用，深夜不会去睡",nil); warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if let reason = bridgeArt?.failure {
            let warning = item("烟雾不可用，换姿势时直接切换",nil); warning.toolTip = reason; warning.isEnabled = false; warnings.append(warning)
        }
        if !warnings.isEmpty {
            let notice = item("有 \(warnings.count) 项素材不可用（见「更多」）",nil); notice.isEnabled = false; menu.addItem(notice)
        }
        if errandEnabled && !qa {
            // 「帮我办事」, kept apart and in bold so it is found at once.
            menu.addItem(.separator())
            let phase = errand?.phase ?? .idle
            let state = [ErrandPhase.idle, .composing].contains(phase) ? "" : "（" + ErrandWords.title(phase) + "）"
            let ask = item(ErrandWords.menuTitle + state, #selector(showErrand))
            ask.attributedTitle = NSAttributedString(string: ask.title, attributes: [.font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize + 1)])
            ask.toolTip = "写一句话交给灵梦，她把它递到 Skydive 的输入框，由你在那边确认发送"
            menu.addItem(ask)
        }
        menu.addItem(.separator())
        let feed = item("喂一口饭团",#selector(feedOnce)); feed.isEnabled = workStatus.state != "failed" && clip.images.count == 40
        menu.addItem(feed)
        let pause = item(paused ? "继续播放" : "暂停动画", #selector(togglePause)); pause.isEnabled = clips.animated && !reduced; menu.addItem(pause)
        menu.addItem(item(statusBubble?.expanded == false ? "展开任务状态框" : "收起任务状态框", #selector(toggleStatusBubble)))
        let macopsItem = item(macopsUnread.isEmpty ? "MacOps 状态…" : "MacOps 状态…（\(macopsUnread.count) 条新提醒）", #selector(showMacOps))
        macopsItem.toolTip = "额度、磁盘、各项目大脑和超线对话；数据来自 " + macops.root.path; menu.addItem(macopsItem)
        // Dot's messages sit in 更多; while some are unread they also come up here.
        if !dotUnread.isEmpty { menu.addItem(item("Dot 的话…（\(dotUnread.count) 条新的）", #selector(showDot))) }
        if previewBuild, !skydivePreview, ClipSpec.registry.contains(where:{$0.artwork == .sleeping}) {
            if sleepChainPreview {
                let chain=item("入睡/醒来短链（12秒）",#selector(previewSleepChain))
                chain.isEnabled = workStatus.state != "failed" && clips[.sleeping].fallback == nil
                menu.addItem(chain)
            }
            let sleep = item("睡姿预览（静态60秒）",#selector(previewSleep))
            sleep.isEnabled = workStatus.state != "failed" && clips[.sleeping].fallback == nil
            menu.addItem(sleep)
        }
        if previewBuild, !skydivePreview, ClipSpec.registry.contains(where:{$0.artwork == .slouch}) {
            let rest = item("托腮预览（14秒）",#selector(previewSlouch))
            rest.isEnabled = workStatus.state != "failed" && clips[.slouch].fallback == nil
            menu.addItem(rest)
        }
        menu.addItem(.separator())

        // 行为: what she does on her own, and how much she moves.
        let habits = NSMenu(); habits.autoenablesItems = false
        let idle = item(sweepAvailable ? "待机时偶尔吃饭、托腮和扫地" : "待机时偶尔吃饭和托腮", #selector(toggleIdleActivities)); idle.state = behavior.idleAutonomy ? .on : .off
        if !qa { idle.toolTip = idleMealSummary() }
        habits.addItem(idle)
        if nightSleepBuild {
            let night = item("深夜没人理就趴桌睡", #selector(toggleNightSleep)); night.state = nightSleepEnabled && nightSleepAvailable ? .on : .off
            night.isEnabled = nightSleepAvailable; night.toolTip = clips.contains(.sleeping) ? clips[.sleeping].fallback : nil; habits.addItem(night)
        }
        if clips.contains(.orbs) {
            let orbs = item("活多时身边浮出阴阳玉", #selector(toggleOrbs)); orbs.state = orbsEnabled && orbsAvailable ? .on : .off
            orbs.isEnabled = orbsAvailable; orbs.toolTip = clips[.orbs].fallback ?? "观察到的任务涨到4项时一半机会、5项以上必定，两颗阴阳玉浮在吃饭桌两侧"
            habits.addItem(orbs)
        }
        if clips.contains(.workInterlude) {
            let interludes = item("活少时偶尔写符、数赛钱、打盹", #selector(toggleInterludes)); interludes.state = interludeEnabled && interludeAvailable ? .on : .off
            interludes.isEnabled = interludeAvailable
            interludes.toolTip = clips[.workInterlude].fallback ?? "1到3项任务时，干了一分半钟后每分钟三成机会放下饭碗做点别的，六秒；夜里多半是打瞌睡；两次之间至少四分钟"
            habits.addItem(interludes)
        }
        if clips.contains(.execution) {
            let execution = item("被戳烦了偶尔梦想封印", #selector(toggleExecution)); execution.state = executionEnabled && executionAvailable ? .on : .off
            execution.isEnabled = executionAvailable
            execution.toolTip = clips[.execution].fallback ?? "站着时连点四下，四分之一的机会不只举御币，而是放一发梦想封印；三分钟内又被惹恼，六成机会"
            habits.addItem(execution)
        }
        if clips.contains(.guestMarisa) {
            let guests = item("收工时偶尔有人来串门", #selector(toggleGuests)); guests.state = guestEnabled && guestAvailable ? .on : .off
            guests.isEnabled = guestAvailable; guests.toolTip = clips[.guestMarisa].fallback ?? "一轮工作结束休息时，四分之一的机会魔理沙骑扫帚飞过；9点到22点，一天最多一次"
            habits.addItem(guests)
        }
        let smoke = item("换姿势时冒一团烟", #selector(toggleBridge)); smoke.state = bridgeEnabled && bridgeAvailable ? .on : .off
        smoke.isEnabled = bridgeAvailable; habits.addItem(smoke)
        let macopsSwitch = item("MacOps 提醒时说一声", #selector(toggleMacOps)); macopsSwitch.state = macopsEnabled ? .on : .off
        macopsSwitch.toolTip = "MacOps 记下额度、磁盘、对话超线等事件时，她用对话框提醒；关掉后只在状态面板里看"; habits.addItem(macopsSwitch)
        let dotSwitch = item("Dot 捎话时说一声", #selector(toggleDot)); dotSwitch.state = dotEnabled ? .on : .off
        dotSwitch.toolTip = "Dot 把话写进 " + dot.eventsURL.path + " 时，她说一声，这句话一直留到你点她为止，点她看全文；关掉后只在「更多 › Dot 的话」里看"; habits.addItem(dotSwitch)
        let remarks = item("工作状态变化时说一句", #selector(toggleRemarks)); remarks.state = behavior.remarksEnabled ? .on : .off; habits.addItem(remarks)
        habits.addItem(.separator())
        let motion = item(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? "减弱动态（系统已开启）" : "减弱动态", #selector(toggleReduced))
        motion.state = reduced ? .on : .off; motion.isEnabled = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion; habits.addItem(motion)
        let habitsItem = item("行为", nil); habitsItem.submenu = habits; menu.addItem(habitsItem)

        // 大小和位置
        let place = NSMenu(); place.autoenablesItems = false
        for n in [160, 240, 320, 400] {
            let choice = item("\(n) px", #selector(changeSize)); choice.tag = n
            choice.state = abs((panel?.frame.width ?? 240) - CGFloat(n)) < 1 ? .on : .off; place.addItem(choice)
        }
        place.addItem(.separator())
        place.addItem(item("回到右下角", #selector(resetPosition)))
        let placeItem = item("大小和位置", nil); placeItem.submenu = place; menu.addItem(placeItem)

        // 更多: what is only read (pose, providers, the idle timer, how clicks work, missing art), the log and About.
        let more = NSMenu(); more.autoenablesItems = false
        details.forEach(more.addItem)
        let dotItem = item("Dot 的话…", #selector(showDot)); dotItem.toolTip = "Dot 留在这台 Mac 上的消息：" + dot.eventsURL.path; more.addItem(dotItem)
        if !qa {
            let autonomy = item(idleMealSummary(),nil)
            autonomy.toolTip = "打开这个菜单本身会暂停并重置安静计时；行为日志是不打扰的观察方式。"
            autonomy.isEnabled = false; more.addItem(autonomy)
        }
        let help = item("单击回应 · 双击连眨眼 · 三连盯人 · 再点会不耐烦",nil); help.isEnabled = false; more.addItem(help)
        if !warnings.isEmpty { more.addItem(.separator()); warnings.forEach(more.addItem) }
        more.addItem(.separator())
        if !qa, let path = PetLog.shared.url {
            let reveal = item("在 Finder 中显示行为日志",#selector(revealLog))
            reveal.toolTip = path.path; more.addItem(reveal)
        }
        more.addItem(item("关于灵梦桌宠", #selector(about)))
        let moreItem = item("更多", nil); moreItem.submenu = more; menu.addItem(moreItem)

        menu.addItem(.separator())
        menu.addItem(item(previewBuild ? "退出灵梦桌宠预览" : "退出灵梦桌宠", #selector(quit), key: "q"))
        return menu
    }
    func menuWillOpen(_ menu: NSMenu) { contextMenuOpen = true; log("gate",["gate":"menu_open","value":"true"]); syncPlayback() }
    func menuDidClose(_ menu: NSMenu) { contextMenuOpen = false; log("gate",["gate":"menu_open","value":"false"]); syncPlayback() }
    func menuNeedsUpdate(_ menu: NSMenu) {
        let fresh = makeMenu(); menu.removeAllItems()
        while fresh.numberOfItems > 0 { let i = fresh.item(at: 0)!; fresh.removeItem(i); menu.addItem(i) }
    }
    @objc func toggleIdleActivities() {
        behavior.idleAutonomy.toggle(); preferences.set(behavior.idleAutonomy, forKey: "idleActivities")
        log("gate",["gate":"idle_activities","value":behavior.idleAutonomy ? "true" : "false"])
        behavior.cancelTransient(now:now); syncPlayback()
    }
    @objc func toggleNightSleep() {
        preferences.set(nightSleepEnabled, forKey: "noNightSleep")
        log("gate",["gate":"night_sleep","value":nightSleepEnabled ? "true" : "false"])
        syncPlayback()
    }
    @objc func toggleOrbs() {
        preferences.set(orbsEnabled, forKey: "noOrbs")
        log("gate",["gate":"orbs","value":orbsEnabled ? "true" : "false"])
        syncPlayback()
    }
    @objc func toggleInterludes() {
        preferences.set(interludeEnabled, forKey: "noInterludes")
        log("gate",["gate":"interludes","value":interludeEnabled ? "true" : "false"])
        syncPlayback()
    }
    @objc func toggleExecution() {
        preferences.set(executionEnabled, forKey: "noExecution")
        log("gate",["gate":"execution","value":executionEnabled ? "true" : "false"])
        syncPlayback()
    }
    @objc func toggleGuests() {
        preferences.set(guestEnabled, forKey: "noGuests")
        log("gate",["gate":"guests","value":guestEnabled ? "true" : "false"])
        syncPlayback()
    }
    @objc func toggleBridge() {
        preferences.set(bridgeEnabled, forKey: "noBridge")
        log("gate",["gate":"display_bridge","value":bridgeEnabled ? "true" : "false"])
        bridgeStarted = nil; bridgeFrom = nil; syncPlayback()
    }
    @objc func toggleRemarks() {
        behavior.remarksEnabled.toggle(); preferences.set(!behavior.remarksEnabled, forKey: "muteRemarks")
        log("gate",["gate":"remarks","value":behavior.remarksEnabled ? "true" : "false"])
        syncPlayback()
    }
    @objc func togglePause() {
        preferences.set(!paused, forKey: "paused"); log("gate",["gate":"paused","value":paused ? "true" : "false"])
        behavior.cancelTransient(now:now); syncPlayback()
    }
    @objc func toggleReduced() {
        preferences.set(!preferences.bool(forKey: "reduced"), forKey: "reduced")
        log("gate",["gate":"reduced_motion","value":reduced ? "true" : "false"])
        behavior.cancelTransient(now:now); syncPlayback()
    }
    @objc func changeSize(_ sender: NSMenuItem) {
        guard [160,240,320,400].contains(sender.tag) else { return }
        let old = panel.frame, side = CGFloat(sender.tag)
        let proposed = NSRect(x: old.midX - side / 2, y: old.minY, width: side, height: side)
        place(fit(proposed, in: visibleScreen(for: old))); savePosition(); updateHitTest()
    }
    /// Describes the real autonomy timers. The 25% roll is never presented as a prediction.
    func idleMealSummary() -> String {
        if !behavior.idleAutonomy { return "待机：只正常站立（可在下方开启偶尔吃饭）" }
        if behaviorNode == PetAction.sweep.rawValue { return "挂机扫地：正在进行" }
        if PetBehavior.autonomousEpisodeNodes.contains(behaviorNode) { return "挂机吃饭：正在进行" }
        if behavior.autonomySuppressed { return "挂机吃饭：当前被暂停或减弱动态等条件抑制" }
        if workStatus.state != "idle" { return "挂机吃饭：仅在已观察的闲置状态尝试" }
        let eta = behavior.mealEta(now: now)
        if eta <= 0 { return "挂机吃饭：下次检查即可尝试（每次 25% 概率）" }
        return "挂机吃饭：最早 \(Int(ceil(eta))) 秒后尝试（每次 25% 概率）"
    }
    @objc func revealLog() {
        guard let path = PetLog.shared.url else { return }
        PetLog.shared.flush()
        NSWorkspace.shared.activateFileViewerSelecting([path])
    }
    /// Back to her corner. She flies there with the float drawings; reduced motion, a pause, missing
    /// drawings, a short hop or a self-test simply put her there, as before.
    @objc func resetPosition() {
        cancelFlight()
        let target = defaultRect(), start = panel.frame.origin
        let distance = hypot(target.minX - start.x, target.minY - start.y)
        guard !qa, !paused, !reduced, !suspended, floatAvailable, distance >= 60, target.size == panel.frame.size else {
            place(target); savePosition(); return
        }
        let began = now, length = FlightPath.duration(distance: distance)
        log("input",["source":"fly_home","distance":String(Int(distance))]); behavior.beginFlight(now: began); syncPlayback()
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let progress = (self.now - began) / length
            if progress >= 1 {
                self.cancelFlight(); self.place(target); self.savePosition()
                self.behavior.endFlight(now: self.now); self.syncPlayback(); return
            }
            var rect = target; rect.origin = FlightPath.origin(from: start, to: target.origin, progress: progress); self.place(rect)
        }
        flightTimer = timer; RunLoop.main.add(timer, forMode: .common)
    }
    func cancelFlight() { flightTimer?.invalidate(); flightTimer = nil }
    @objc func accessibilityChanged() {
        log("gate",["gate":"system_reduced_motion","value":NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? "true" : "false"])
        behavior.cancelTransient(now:now); syncPlayback()
    }
    @objc func sleepNow() { suspended = true; log("gate",["gate":"suspended","value":"true"]); behavior.cancelTransient(now:now); syncPlayback() }
    @objc func wakeNow() { suspended = false; log("gate",["gate":"suspended","value":"false"]); behavior.cancelTransient(now:now); syncPlayback() }
    @objc func screensChanged() { finishDrag() }
    @objc func about() {
        let alert = NSAlert()
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        alert.messageText = "灵梦桌宠 \(version)" + (previewBuild ? " · 独立预览" : "")
        alert.informativeText = (errandEnabled ? (skydivePreview ? "独立预览：" : "") + "右键选「帮我办事…」，写一句话，灵梦把它递到 Skydive 的输入框，由你在 Skydive 里回车发送。她不替你发送、不开麦克风、不朗读，停止任务请用 Skydive 自己的 Stop。" + (skydivePreview ? "这个预览有自己的偏好和日志，不影响已安装的正式版。" : "") + "\n\n" : "") + "平时站立、低频眨眼；任务卡片显示真实工作状态，右键可喂饭团。单击回应、双击连眨眼、连续四次点击会皱眉，出现怒气符号和「むっ！」。挂机时偶尔自己吃一顿，其中一部分会在吃完后停下来慢慢咀嚼、目光飘一会儿再抬头。拖动后回到当前工作状态，右键可喂一口。\n\n只统计已通过本地钩子观察到的主任务。轮次结束不代表任务成功；长时间没有新事件会标为待确认。\n\n非官方东方同人示例。原有图片由用户提供，托腮素材由 AI 辅助制作并经用户确认，本地使用；未建立公开再分发授权。"
        alert.addButton(withTitle: "知道了"); NSApp.activate(ignoringOtherApps: true); alert.runModal()
    }
    @objc func quit() { NSApp.terminate(nil) }
    func selfTest() {
        do {
            var checks = [String]()
            try require(panel.level == .floating && !panel.isOpaque && !panel.hasShadow, "透明置顶窗口失败"); checks.append("transparent floating native panel")
            try require(clip.images.count == 40 && abs(clip.total - 4) < 0.00001 && clip.fallback == nil, "实际素材加载失败"); checks.append("40 verified frames and 4000 ms")
            try require(standing.images.count == 140 && abs(standing.total - 7) < 0.00001 && standing.fallback == nil,
                        "站姿素材加载失败"); checks.append("140 verified standing frames and 7000 ms")
            try require(standing.index(at:4.8) == 96 && standing.index(at:4.9) == 98 && standing.index(at:7) == 0,
                        "站姿时间轴失败"); checks.append("approved standing blink timing")
            if clips.contains(.workEatingTier1) {
                let tier1 = clips[.workEatingTier1]
                try require(tier1.fallback == nil && tier1.images.count == 24 && abs(tier1.total - 2.4) < 0.00001,
                            "task_1 循环素材加载失败")
                let work = PetBehavior(now:0); work.setWorkStatus("working",activeTaskCount:1,now:0)
                let full = work.presentation(now:0.4,availableWorkTiers:[1,2,3,4,5])
                try require(full.artwork == .workEatingTier1 && full.frame == 4 && full.wantsAnimation && image(for:full) === tier1.images[4],
                            "working + 1 未选择 task_1 循环帧")
                let reducedWork = work.presentation(now:0.9,motionAllowed:false,availableWorkTiers:[1,2,3,4,5])
                try require(reducedWork.artwork == .workEatingTier1 && reducedWork.frame == 0 && !reducedWork.wantsAnimation,
                            "task_1 减弱动态未保持声明代表帧")
                let degraded = work.presentation(now:1.0,availableWorkTiers:[2,3,4,5])
                try require(degraded.artwork == .standing && degraded.node == "work_fallback_tier_1",
                            "task_1 缺失时未安全降级")
                checks.append("task_1 native identity, emote-loop frame selection, reduced motion and safe fallback")
            }
            if clips.contains(.workEatingTier2) {
                let tier2 = clips[.workEatingTier2]
                try require(tier2.fallback == nil && tier2.images.count == 16 && abs(tier2.total - 1.6) < 0.00001,
                            "task_2 精确素材加载失败")
                let work = PetBehavior(now:0); work.setWorkStatus("working",activeTaskCount:2,now:0)
                let full = work.presentation(now:0.4,availableWorkTiers:[2,3])
                try require(full.artwork == .workEatingTier2 && full.frame == 4 && image(for:full) === tier2.images[4],
                            "working + 2 未选择 task_2 精确帧")
                let reducedWork = work.presentation(now:0.9,motionAllowed:false,availableWorkTiers:[2,3])
                try require(reducedWork.artwork == .workEatingTier2 && reducedWork.frame == 0 && !reducedWork.wantsAnimation,
                            "task_2 减弱动态未固定声明代表帧")
                let degraded = work.presentation(now:1.0,availableWorkTiers:[3])
                try require(degraded.artwork == .standing && degraded.node == "work_fallback_tier_2",
                            "task_2 缺失时未安全降级")
                checks.append("task_2 native identity, exact frame selection, reduced motion and safe fallback")
            }
            if clips.contains(.workEatingTier3) {
                let tier3 = clips[.workEatingTier3]
                try require(tier3.fallback == nil && tier3.images.count == 24 && abs(tier3.total - 2.4) < 0.00001,
                            "task_3 循环素材加载失败")
                let work = PetBehavior(now:0); work.setWorkStatus("working",activeTaskCount:3,now:0)
                let full = work.presentation(now:0.4,availableWorkTiers:[2,3])
                try require(full.artwork == .workEatingTier3 && full.frame == 4 && full.wantsAnimation && image(for:full) === tier3.images[4],
                            "working + 3 未选择 task_3 循环帧")
                let reducedWork = work.presentation(now:0.9,motionAllowed:false,availableWorkTiers:[2,3])
                try require(reducedWork.artwork == .workEatingTier3 && reducedWork.frame == 0 && !reducedWork.wantsAnimation,
                            "task_3 减弱动态未保持声明代表帧")
                let degraded = work.presentation(now:1.0,availableWorkTiers:[2])
                try require(degraded.artwork == .standing && degraded.node == "work_fallback_tier_3",
                            "task_3 缺失时未安全降级")
                checks.append("task_3 native identity, emote-loop frame selection, reduced motion and safe fallback")
            }
            if clips.contains(.workEatingTier4) {
                let tier4 = clips[.workEatingTier4]
                try require(tier4.fallback == nil && tier4.images.count == 24 && abs(tier4.total - 2.4) < 0.00001,
                            "task_4 循环素材加载失败")
                let work = PetBehavior(now:0); work.setWorkStatus("working",activeTaskCount:4,now:0)
                let full = work.presentation(now:0.4,availableWorkTiers:[2,3,4])
                try require(full.artwork == .workEatingTier4 && full.frame == 4 && full.wantsAnimation && image(for:full) === tier4.images[4],
                            "working + 4 未选择 task_4 循环帧")
                let reducedWork = work.presentation(now:0.9,motionAllowed:false,availableWorkTiers:[2,3,4])
                try require(reducedWork.artwork == .workEatingTier4 && reducedWork.frame == 0 && !reducedWork.wantsAnimation,
                            "task_4 减弱动态未保持声明代表帧")
                let degraded = work.presentation(now:1.0,availableWorkTiers:[2,3])
                try require(degraded.artwork == .standing && degraded.node == "work_fallback_tier_4",
                            "task_4 缺失时未安全降级")
                checks.append("task_4 native identity, emote-loop frame selection, reduced motion and safe fallback")
            }
            if clips.contains(.workEatingTier5) {
                let tier5 = clips[.workEatingTier5]
                try require(tier5.fallback == nil && tier5.images.count == 24 && abs(tier5.total - 2.4) < 0.00001,
                            "task_5 循环素材加载失败")
                let work = PetBehavior(now:0); work.setWorkStatus("working",activeTaskCount:9,now:0)
                let full = work.presentation(now:0.4,availableWorkTiers:[2,3,4,5])
                try require(full.artwork == .workEatingTier5 && full.frame == 4 && full.wantsAnimation && image(for:full) === tier5.images[4],
                            "working + 5以上 未选择 task_5 循环帧")
                let reducedWork = work.presentation(now:0.9,motionAllowed:false,availableWorkTiers:[2,3,4,5])
                try require(reducedWork.artwork == .workEatingTier5 && reducedWork.frame == 0 && !reducedWork.wantsAnimation,
                            "task_5 减弱动态未保持声明代表帧")
                let degraded = work.presentation(now:1.0,availableWorkTiers:[2,3,4])
                try require(degraded.artwork == .standing && degraded.node == "work_fallback_tier_5",
                            "task_5 缺失时未安全降级")
                checks.append("task_5 native identity, capped count selection, emote-loop frame, reduced motion and safe fallback")
            }
            if clips.contains(.teaBreak) {
                let tea = clips[.teaBreak]
                try require(tea.fallback == nil && tea.images.count == 48 && abs(tea.total-4.8)<0.000001, "收工茶资源无效")
                let round = PetBehavior(now:0); round.setWorkStatus("working",activeTaskCount:3,now:0); round.setBase("round_ended",now:60)
                let sip = round.presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:true)
                try require(sip.node == "tea_break" && sip.artwork == .teaBreak && sip.frame == 12 && image(for:sip) === tea.images[12]
                            && tea.images[12] !== tea.images[0], "一轮结束没有显示喝茶")
                let stillTea = round.presentation(now:61.2,motionAllowed:false,availableWorkTiers:[1,2,3,4,5],teaAllowed:true)
                try require(stillTea.artwork == .teaBreak && stillTea.frame == 0 && !stillTea.wantsAnimation, "减弱动态下喝茶仍在动")
                let standingUp = round.presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:false)
                try require(standingUp.artwork == .standing && standingUp.node == "idle_relaxed", "收工茶不可用时没有回到站姿")
                try require(artworkRect(in:NSRect(x:0,y:0,width:160,height:160),artwork:.teaBreak) == artworkRect(in:NSRect(x:0,y:0,width:160,height:160),artwork:.workEatingTier3),
                            "收工茶与工作吃饭的位置不一致")
                checks.append("tea break native identity, 48-frame selection, reduced motion, standing fallback and the work meals' placement")
            }
            if clips.contains(.kotatsu) {
                let kotatsu = clips[.kotatsu], box = NSRect(x:0,y:0,width:160,height:160)
                try require(kotatsu.fallback == nil && kotatsu.images.count == 48 && abs(kotatsu.total-4.8)<0.000001, "被炉资源无效")
                // The same round end in January and in July: the kotatsu in winter only.
                func roundEnd(month: Int) -> PetBehavior {
                    let m = PetBehavior(now:0, breakUnit: { 0 }); m.clock = { PetClock(hour:15,month:month,day:15) }
                    m.setWorkStatus("working",activeTaskCount:3,now:0); _ = m.presentation(now:1,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,kotatsuAllowed:true)
                    m.setBase("round_ended",now:60); return m
                }
                let winter = roundEnd(month:1), summer = roundEnd(month:7)
                let bite = winter.presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,kotatsuAllowed:true)
                try require(bite.node == "kotatsu_break" && bite.artwork == .kotatsu && bite.frame == 12 && image(for:bite) === kotatsu.images[12]
                            && kotatsu.images[12] !== kotatsu.images[0], "冬天一轮结束没有进被炉")
                let stillIn = winter.presentation(now:61.2,motionAllowed:false,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,kotatsuAllowed:true)
                try require(stillIn.artwork == .kotatsu && stillIn.frame == 0 && !stillIn.wantsAnimation, "减弱动态下被炉仍在动")
                try require(summer.presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,kotatsuAllowed:true).artwork == .teaBreak, "夏天也进了被炉")
                try require(winter.presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,kotatsuAllowed:false).artwork == .teaBreak, "被炉不可用时没有回到喝茶")
                try require(artworkRect(in:box,artwork:.kotatsu) == artworkRect(in:box,artwork:.teaBreak), "被炉与收工茶的位置不一致")
                checks.append("kotatsu native identity, winter-only selection, reduced motion, tea fallback and the tea break's placement")
            }
            for (kind, month, label) in [(SeasonalBreak.dango, 4, "花见团子"), (.ice, 7, "刨冰"), (.potato, 11, "烤红薯")] where clips.contains(kind.artwork) {
                let loop = clips[kind.artwork], box = NSRect(x:0,y:0,width:160,height:160)
                try require(loop.fallback == nil && loop.images.count == 48 && abs(loop.total-4.8)<0.000001, label + "资源无效")
                // The same round end with a low and a high roll: the season's break, or the tea.
                func roundEnd(roll: Double, month: Int) -> PetBehavior {
                    let m = PetBehavior(now:0, breakUnit: { roll }); m.clock = { PetClock(hour:15,month:month,day:15) }
                    m.setWorkStatus("working",activeTaskCount:3,now:0); _ = m.presentation(now:1,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,seasonalAllowed:[kind])
                    m.setBase("round_ended",now:60); return m
                }
                let bite = roundEnd(roll:0,month:month).presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,seasonalAllowed:[kind])
                try require(bite.node == kind.node && bite.artwork == kind.artwork && bite.frame == 12 && image(for:bite) === loop.images[12]
                            && loop.images[12] !== loop.images[0], label + "没有在当季出现")
                let held = roundEnd(roll:0,month:month).presentation(now:61.2,motionAllowed:false,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,seasonalAllowed:[kind])
                try require(held.artwork == kind.artwork && held.frame == 0 && !held.wantsAnimation, "减弱动态下" + label + "仍在动")
                try require(roundEnd(roll:0.99,month:month).presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,seasonalAllowed:[kind]).artwork == .teaBreak, label + "掷到高点时没有喝茶")
                try require(roundEnd(roll:0,month:(month + 2) % 12 + 1).presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,seasonalAllowed:[kind]).artwork == .teaBreak, label + "出现在别的季节")
                try require(artworkRect(in:box,artwork:kind.artwork) == artworkRect(in:box,artwork:.teaBreak), label + "与收工茶的位置不一致")
                checks.append("\(kind.rawValue) break native identity, in-season selection by roll, reduced motion, tea otherwise and the tea break's placement")
            }
            if clips.contains(.breakSake) {
                let loop = clips[.breakSake], box = NSRect(x:0,y:0,width:160,height:160)
                try require(loop.fallback == nil && loop.images.count == 48 && abs(loop.total-4.8)<0.000001, "晚酌资源无效")
                // The same round end at nine in the evening and at three in the afternoon, in November.
                func roundEnd(roll: Double, hour: Int, allowed: Set<SeasonalBreak>) -> PetPresentation {
                    let m = PetBehavior(now:0, breakUnit: { roll }); m.clock = { PetClock(hour:hour,month:11,day:15) }
                    m.setWorkStatus("working",activeTaskCount:3,now:0); _ = m.presentation(now:1,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,seasonalAllowed:allowed)
                    m.setBase("round_ended",now:60); return m.presentation(now:61.2,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,seasonalAllowed:allowed)
                }
                let sip = roundEnd(roll:0.39,hour:21,allowed:[.sake,.potato])
                try require(sip.node == "sake_break" && sip.artwork == .breakSake && sip.frame == 12 && image(for:sip) === loop.images[12]
                            && loop.images[12] !== loop.images[0], "晚上收工没有晚酌")
                try require(roundEnd(roll:0.39,hour:15,allowed:[.sake]).artwork == .teaBreak, "下午也在喝酒")
                try require(roundEnd(roll:0.41,hour:21,allowed:[.sake]).artwork == .teaBreak, "掷到高点时没有喝茶")
                try require(roundEnd(roll:0.41,hour:21,allowed:[.sake,.potato]).artwork == (clips.contains(.breakPotato) ? .breakPotato : .teaBreak), "晚酌没掷中时没有轮到当季的休息")
                try require(artworkRect(in:box,artwork:.breakSake) == artworkRect(in:box,artwork:.teaBreak), "晚酌与收工茶的位置不一致")
                checks.append("sake break native identity, evening-only selection by roll, the season's break after it, tea otherwise and the tea break's placement")
            }
            if clips.contains(.guestMarisa) {
                let visit = clips[.guestMarisa]
                try require(visit.fallback == nil && visit.images.count == GuestVisit.packageFrames && visit.images[GuestVisit.flyIn.upperBound] !== visit.images[0]
                              && visit.images[GuestVisit.seated] === visit.images[0] && visit.images[GuestVisit.packageFrames - 1] === visit.images[0], "魔理沙来客资源无效")
                // A break after a round of work at three in the afternoon; the guest rolls once when it begins.
                func breakTime(roll: Double, hour: Int = 15, allowed: Bool = true) -> PetBehavior {
                    let m = PetBehavior(now:0, breakUnit: { 0.99 }, guestUnit: { roll }); m.idleAutonomy = false
                    m.clock = { PetClock(hour:hour,month:11,day:12) }
                    _ = m.presentation(now:1,teaAllowed:true,guestAllowed:allowed)
                    m.setWorkStatus("working",activeTaskCount:1,now:10); m.setBase("round_ended",now:100); return m
                }
                func show(_ m: PetBehavior, _ t: Double, motion: Bool = true, allowed: Bool = true) -> PetPresentation {
                    m.presentation(now:t,motionAllowed:motion,teaAllowed:true,guestAllowed:allowed)
                }
                let comes = breakTime(roll:0.1)
                try require(show(comes,105).guestFrame == nil && show(comes,106.05).guestFrame == 1 && show(comes,108).guestFrame == 21, "魔理沙没有按时来")
                try require(show(comes,108).artwork == .teaBreak, "来客时灵梦不在喝茶")
                try require(show(comes,113).guestFrame == GuestVisit.pour && show(comes,120.1).guestFrame == nil, "魔理沙喝完茶之后没有离开")
                try require(show(breakTime(roll:0.3),108).guestFrame == nil, "没掷中时魔理沙也来了")
                try require(show(breakTime(roll:0.1,hour:23),108).guestFrame == nil, "深夜魔理沙也来了")
                try require(show(breakTime(roll:0.1),108,motion:false).guestFrame == nil, "减弱动态下魔理沙仍然飞过")
                try require(show(breakTime(roll:0.1,allowed:false),108,allowed:false).guestFrame == nil, "没有素材时魔理沙也来了")
                // A second break the same day: she does not come again.
                comes.setBase("idle",now:200); comes.setWorkStatus("working",activeTaskCount:1,now:300); comes.setBase("round_ended",now:400)
                try require(show(comes,408).guestFrame == nil, "魔理沙一天来了两次")
                checks.append("guest native identity, Marisa comes six seconds into a tea break by roll, gets her cup poured, leaves after the visit, not at night, not twice a day, not under reduced motion, absent without drawings")
                // Drawn for real: the view at 160 px with the tea break, then with the seated scene in its place, as the host does.
                // It must change a fair number of pixels, all of them inside the region the visit's edits were allowed to change
                // (Marisa, Reimu's eyes, the teapot), so the scene is drawn in the break scene's rectangle and in register with it.
                if clips.contains(.teaBreak) {
                    let sample = PetView(frame:NSRect(x:0,y:0,width:160,height:160)); sample.owner = self
                    let keptArtwork = drawnArtwork; drawnArtwork = .teaBreak; defer { drawnArtwork = keptArtwork }
                    sample.image = clips[.teaBreak].images[0]
                    func render() -> NSBitmapImageRep {
                        let bitmap = sample.bitmapImageRepForCachingDisplay(in:sample.bounds)!
                        sample.cacheDisplay(in:sample.bounds,to:bitmap); return bitmap
                    }
                    let bare = render(); sample.image = visit.images[GuestVisit.seated]; let visited = render(); sample.image = clips[.teaBreak].images[0]
                    if let reportPath = option("--qa-report") {
                        try? visited.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:reportPath).deletingLastPathComponent().appendingPathComponent("native-guest-over-tea-160.png"))
                    }
                    let scale = CGFloat(bare.pixelsWide) / 160
                    var changed = 0, outside = 0
                    for y in 0..<bare.pixelsHigh { for x in 0..<bare.pixelsWide {
                        guard let a = bare.colorAt(x:x,y:y), let b = visited.colorAt(x:x,y:y) else { continue }
                        let d = abs(a.redComponent-b.redComponent) + abs(a.greenComponent-b.greenComponent) + abs(a.blueComponent-b.blueComponent) + abs(a.alphaComponent-b.alphaComponent)
                        guard d > 0.1 else { continue }
                        changed += 1
                        let cx = CGFloat(x) / scale / 160 * 596, cy = CGFloat(y) / scale / 160 * 596
                        // the edit's own region (x 180 on, y 120 down, less its feathered edge and the resampling at 160 px); left of it and
                        // above it the scene is the tea still
                        if cx < 168 || cy < 104 { outside += 1 }
                    } }
                    try require(changed > Int(800 * scale * scale) && outside == 0, "魔理沙没有画在收工茶画面的预期位置（变化 \(changed)，框外 \(outside)）")
                    checks.append("Marisa is really drawn at the tea table at 160 px: \(changed) device pixels change, all where the visit changes the scene")
                }
            }
            if clips.contains(.workInterlude) {
                let table = clips[.workInterlude]
                try require(table.fallback == nil && table.images.count == 11 && table.images.first === table.images.last
                            && table.images[3] !== table.images[0] && table.images[6] !== table.images[0] && table.images[9] !== table.images[0], "干活间隙资源无效")
                var k = 0
                let m = PetBehavior(now:0, interludeUnit: { defer { k += 1 }; return [0.1, 0.5][min(k, 1)] }); m.clock = { PetClock(hour:15,month:11,day:12) }
                func show(_ t: Double) -> PetPresentation { m.presentation(now:t,availableWorkTiers:[1,2,3,4,5],interludeAllowed:true) }
                _ = show(1); m.setWorkStatus("working",activeTaskCount:1,now:10)
                let early = show(99), coins = show(100), few = show(103), back = show(106.1)
                try require(early.node == "work_eating_task_1" && coins.node == "work_coins" && image(for:coins) === table.images[4]
                            && image(for:few) === table.images[6] && back.node == "work_eating_task_1", "干活间隙没有按时出现或没有回到吃饭")
                checks.append("work-interlude native identity: an 11-pose table; 90 s into light work a hit counts the offerings from it for 6 s, then the meal")
            }
            if clips.contains(.orbs) {
                let loop = clips[.orbs]
                try require(loop.fallback == nil && loop.images.count == 49 && loop.images[12] !== loop.images[0], "阴阳玉资源无效")
                func busy(tasks: Int, roll: Double, allowed: Bool = true) -> PetBehavior {
                    let m = PetBehavior(now:0, orbUnit: { roll }); m.setBase("idle",now:0)
                    _ = m.presentation(now:1,availableWorkTiers:[1,2,3,4,5],orbsAllowed:allowed)
                    m.setWorkStatus("working",activeTaskCount:tasks,now:10); return m
                }
                func show(_ m: PetBehavior, _ t: Double, motion: Bool = true, allowed: Bool = true) -> PetPresentation {
                    m.presentation(now:t,motionAllowed:motion,availableWorkTiers:[1,2,3,4,5],orbsAllowed:allowed)
                }
                let five = busy(tasks:5,roll:0.99); _ = show(five,10.25); let turning = show(five,11.45)
                try require(turning.artwork == .workEatingTier5 && turning.orbFrame == 12 && turning.orbAlpha == 1, "五项任务时阴阳玉没有浮出")
                try require(show(busy(tasks:3,roll:0),11.45).orbFrame == nil, "三项任务时也浮出了阴阳玉")
                try require(show(busy(tasks:4,roll:0.49),11.45).orbFrame != nil && show(busy(tasks:4,roll:0.5),11.45).orbFrame == nil, "四项任务时没有按掷点决定")
                let held = show(busy(tasks:5,roll:0),11.45,motion:false)
                try require(held.orbFrame == 0 && held.orbAlpha == 1, "减弱动态下阴阳玉仍在转")
                try require(show(busy(tasks:5,roll:0,allowed:false),11.45,allowed:false).orbFrame == nil, "没有素材时仍然浮出阴阳玉")
                five.setWorkStatus("working",activeTaskCount:2,now:60)
                try require(show(five,61).orbFrame == nil, "任务减少后阴阳玉没有收回")
                // Drawn for real: the view at 160 px with the busiest table and the orbs over it. The left orb's
                // centre (60, 322 of 596) must be an opaque red pixel (the bitmap's colour space darkens the sprite's red, so only its hue is checked), and empty without the orbs.
                let sample = PetView(frame:NSRect(x:0,y:0,width:160,height:160)); sample.owner = self
                let keptArtwork = drawnArtwork; drawnArtwork = .workEatingTier5; defer { drawnArtwork = keptArtwork }
                sample.image = clips[.workEatingTier5].images[0]
                func centre() -> NSColor? {
                    let bitmap = sample.bitmapImageRepForCachingDisplay(in:sample.bounds)!
                    sample.cacheDisplay(in:sample.bounds,to:bitmap)
                    if let reportPath = option("--qa-report"), sample.companion != nil {
                        try? bitmap.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:reportPath).deletingLastPathComponent().appendingPathComponent("native-orbs-over-tier5-160.png"))
                    }
                    let scale = CGFloat(bitmap.pixelsWide) / 160
                    return bitmap.colorAt(x:Int(60.0/596*160*scale),y:Int(322.0/596*160*scale))
                }
                let bare = centre()
                sample.companion = loop.images[0]; sample.companionAlpha = 1
                let withOrbs = centre()
                try require((bare?.alphaComponent ?? 1) < 0.05, "没有阴阳玉时那个位置不是空的")
                try require((withOrbs?.alphaComponent ?? 0) > 0.95 && (withOrbs?.redComponent ?? 0) > (withOrbs?.blueComponent ?? 1) + 0.3, "阴阳玉没有画在任务桌旁的预期位置")
                sample.companionAlpha = 0.5
                let faded = centre()
                try require(abs((faded?.alphaComponent ?? 0) - 0.5) < 0.1, "阴阳玉淡入时没有半透明")
                checks.append("orbs native identity, out at five tasks, by roll at four, never at three, reduced motion, absent without drawings and gone when work eases")
                checks.append("orbs are really drawn over the busiest table at 160 px: the left orb's centre is opaque with them, empty without, half shown mid-fade")
            }
            if clips.contains(.yawn) {
                let yawn = clips[.yawn]
                try require(yawn.fallback == nil && yawn.images.count == 5 && yawn.images[0] === yawn.images[4] && yawn.images[3] !== yawn.images[2]
                            && yawn.images[1] !== yawn.images[0] && yawn.images[2] !== yawn.images[1], "哈欠资源无效")
                let dozing = PetBehavior(now:0); dozing.setBase("idle",now:0); _ = dozing.presentation(now:0.1,yawnAllowed:true)
                dozing.click(now:1300)
                let peak = dozing.presentation(now:1301,yawnAllowed:true)
                try require(peak.node == "react_yawn" && peak.artwork == .yawn && image(for:peak) === yawn.images[3], "久站后点击没有打哈欠")
                try require(image(for:dozing.presentation(now:1301,motionAllowed:false,yawnAllowed:true)) === standing.images[0], "减弱动态下哈欠仍在动")
                let box = NSRect(x:0,y:0,width:160,height:160)
                try require(artworkRect(in:box,artwork:.yawn) == artworkRect(in:box,artwork:.standing), "哈欠与站姿的位置不一致")
                checks.append("standing yawn native identity, pose selection, reduced motion and the standing placement")
            }
            if clips.contains(.droop) {
                let droop = clips[.droop]
                try require(droop.fallback == nil && droop.images.count == 5 && droop.images[0] === droop.images[4] && droop.images[3] !== droop.images[2]
                            && droop.images[1] !== droop.images[0] && droop.images[2] !== droop.images[1], "垂头资源无效")
                let upset = PetBehavior(now:0); upset.setBase("working",now:0); upset.setBase("failed",now:10)
                let sigh = upset.presentation(now:11,droopAllowed:true)
                try require(sigh.node == "failed" && sigh.artwork == .droop && image(for:sigh) === droop.images[3], "出错时没有垂头")
                try require(image(for:upset.presentation(now:11,motionAllowed:false,droopAllowed:true)) === standing.images[0], "减弱动态下垂头仍在动")
                try require(image(for:upset.presentation(now:13,droopAllowed:true)) === standing.images[0], "叹完气没有回到站姿")
                let box = NSRect(x:0,y:0,width:160,height:160)
                try require(artworkRect(in:box,artwork:.droop) == artworkRect(in:box,artwork:.standing), "垂头与站姿的位置不一致")
                checks.append("failure droop native identity, pose selection, reduced motion, return and the standing placement")
            }
            for (artwork, label) in [(PetArtwork.gohei, "御币"), (.float, "飘浮"), (.sweep, "扫地"), (.sit, "坐下"), (.stretch, "伸懒腰"), (.delight, "喜色"), (.omikuji, "御神签"), (.rebattle, "符札"), (.execution, "梦想封印")] where clips.contains(artwork) {
                let table = clips[artwork], box = NSRect(x:0,y:0,width:160,height:160)
                try require(table.fallback == nil && table.images.count == (artwork == .gohei || artwork == .sit || artwork == .stretch || artwork == .delight || artwork == .omikuji || artwork == .rebattle ? 5 : (artwork == .execution ? 8 : 4)) && table.images.first === table.images.last
                            && table.images[1] !== table.images[0] && table.images[2] !== table.images[1], label + "资源无效")
                try require(artworkRect(in:box,artwork:artwork) == artworkRect(in:box,artwork:.standing), label + "与站姿的位置不一致")
            }
            if clips.contains(.stretch) {
                // A three-minute sitting, the tea break, then idle: she is on her feet and stretches once.
                let worker = PetBehavior(now:0); worker.setWorkStatus("working",activeTaskCount:1,now:0)
                _ = worker.presentation(now:1,teaAllowed:true,stretchAllowed:true); worker.setBase("round_ended",now:200)
                let tea = worker.presentation(now:201,teaAllowed:true,stretchAllowed:true); worker.setBase("idle",now:230)
                let rest = worker.presentation(now:230.4,teaAllowed:true,stretchAllowed:true), wide = worker.presentation(now:231.8,teaAllowed:true,stretchAllowed:true)
                try require(tea.artwork == .teaBreak && rest.node == "idle_stretch" && image(for:rest) === clips[.stretch].images[0]
                            && image(for:wide) === clips[.stretch].images[3], "收工起身后没有伸懒腰")
                try require(image(for:worker.presentation(now:231.8,motionAllowed:false,teaAllowed:true,stretchAllowed:true)) === standing.images[0], "减弱动态下伸懒腰仍在动")
                let after = worker.presentation(now:234,teaAllowed:true,stretchAllowed:true)
                try require(after.node == "idle_relaxed" && after.artwork == .standing, "伸完懒腰没有回到站姿")
                checks.append("stretch native identity, selection after the tea break, reduced motion, return and the standing placement")
            }
            if clips.contains(.delight) {
                // The first finished round of the day: after the tea she lights up instead of stretching.
                let keeper = PetBehavior(now:0); keeper.clock = { PetClock(hour:15,month:6,day:15) }; keeper.setWorkStatus("working",activeTaskCount:1,now:0)
                _ = keeper.presentation(now:1,teaAllowed:true,stretchAllowed:true,delightAllowed:true); keeper.setBase("round_ended",now:200)
                _ = keeper.presentation(now:201,teaAllowed:true,stretchAllowed:true,delightAllowed:true); keeper.setBase("idle",now:230)
                let lit = keeper.presentation(now:231.85,teaAllowed:true,stretchAllowed:true,delightAllowed:true)
                try require(keeper.visitorCount() == 1 && lit.node == "idle_delight" && image(for:lit) === clips[.delight].images[3], "第一位参拜客没有让她两眼放光")
                try require(image(for:keeper.presentation(now:231.85,motionAllowed:false,teaAllowed:true,stretchAllowed:true,delightAllowed:true)) === standing.images[0], "减弱动态下喜色仍在动")
                // The second round is no milestone: the stretch as before.
                keeper.setWorkStatus("working",activeTaskCount:1,now:300); keeper.setBase("round_ended",now:500); keeper.setBase("idle",now:530)
                let second = keeper.presentation(now:531.85,teaAllowed:true,stretchAllowed:true,delightAllowed:true)
                try require(keeper.visitorCount() == 2 && second.node == "idle_stretch", "第二位参拜客没有照常伸懒腰")
                checks.append("delight native identity, first-visitor selection, reduced motion, the stretch on ordinary rounds and the standing placement")
            }
            if clips.contains(.omikuji) {
                // The first click of the day draws a fortune; the second is an ordinary click.
                let shrine = PetBehavior(now:0, fortuneUnit: { 0 }); shrine.clock = { PetClock(hour:15,month:6,day:15) }; shrine.setBase("idle",now:0)
                _ = shrine.presentation(now:0.1,omikujiAllowed:true); shrine.click(now:1)
                let shake = shrine.presentation(now:1.05,omikujiAllowed:true), slip = shrine.presentation(now:2.5,omikujiAllowed:true)
                try require(shake.node == "react_omikuji" && image(for:shake) === clips[.omikuji].images[1] && image(for:slip) === clips[.omikuji].images[3]
                            && slip.caption == PetLines.fortune[.daikichi]![0] && shrine.todayFortune() == .daikichi, "当天第一下点击没有抽签")
                try require(image(for:shrine.presentation(now:2.5,motionAllowed:false,omikujiAllowed:true)) === standing.images[0], "减弱动态下抽签仍在动")
                _ = shrine.presentation(now:5,omikujiAllowed:true); shrine.click(now:10)
                try require(shrine.presentation(now:10.1,omikujiAllowed:true).node == "react_notice", "当天第二下点击又抽了一次签")
                checks.append("omikuji native identity, first-click-of-the-day draw, reduced motion, one draw a day and the standing placement")
            }
            if clips.contains(.rebattle) {
                // A failure, then work again: the talismans come out before she sits down.
                let fighter = PetBehavior(now:0, rebattleUnit: { 0 }); fighter.setWorkStatus("working",activeTaskCount:1,now:0)
                _ = fighter.presentation(now:1,availableWorkTiers:[1,2,3,4,5],rebattleAllowed:true); fighter.setBase("failed",now:100); fighter.setBase("idle",now:130)
                fighter.setWorkStatus("working",activeTaskCount:1,now:200)
                let fanned = fighter.presentation(now:200.85,availableWorkTiers:[1,2,3,4,5],rebattleAllowed:true)
                try require(fanned.node == "work_rebattle" && image(for:fanned) === clips[.rebattle].images[3], "失败后重来没有抽出符札")
                try require(image(for:fighter.presentation(now:200.85,motionAllowed:false,availableWorkTiers:[1,2,3,4,5],rebattleAllowed:true)) === standing.images[0], "减弱动态下符札仍在动")
                let seated = fighter.presentation(now:202,availableWorkTiers:[1,2,3,4,5],rebattleAllowed:true)
                try require(seated.node == "work_eating_task_1", "抽完符札没有坐下工作")
                checks.append("rebattle native identity, selection on a restart after failure, reduced motion, sitting down afterwards and the standing placement")
            }
            if clips.contains(.float) {
                // Sent to her corner she flies; the path is eased and ends exactly on the target.
                let flier = PetBehavior(now:0); flier.setBase("idle",now:0); _ = flier.presentation(now:0.1,floatAllowed:true); flier.beginFlight(now:1)
                let aloft = flier.presentation(now:1.1,floatAllowed:true)
                try require(aloft.node == "fly_home" && image(for:aloft) === clips[.float].images[1] && PetLines.flight.contains(aloft.caption), "回右下角时没有飞")
                flier.endFlight(now:1.6)
                try require(flier.presentation(now:1.7,floatAllowed:true).node == "drag_land", "飞到之后没有落地")
                let a = NSPoint(x:100,y:900), b = NSPoint(x:1200,y:12)
                try require(FlightPath.origin(from:a,to:b,progress:0) == a && FlightPath.origin(from:a,to:b,progress:1) == b && FlightPath.origin(from:a,to:b,progress:7) == b
                            && FlightPath.origin(from:a,to:b,progress:0.5) == NSPoint(x:650,y:456)
                            && FlightPath.origin(from:a,to:b,progress:0.2).x < 100 + 1100 * 0.2 && FlightPath.origin(from:a,to:b,progress:0.8).x > 100 + 1100 * 0.8, "飞行路线不对")
                try require(FlightPath.duration(distance:100) == 0.45 && FlightPath.duration(distance:5000) == 1.1 && abs(FlightPath.duration(distance:720) - 0.8) < 0.000001, "飞行时长不对")
                checks.append("flight to the corner: float drawings, her own words, landing, eased path and bounded duration")
            }
            if clips.contains(.gohei) {
                let cross = PetBehavior(now:0); cross.setBase("idle",now:0); _ = cross.presentation(now:0.1,goheiAllowed:true)
                for t in [1.0,1.1,1.2,1.3] { cross.click(now:t) }
                let raised = cross.presentation(now:1.8,goheiAllowed:true)
                try require(raised.node == "react_gohei" && image(for:raised) === clips[.gohei].images[3], "站姿第四下点击没有举御币")
                try require(image(for:cross.presentation(now:1.8,motionAllowed:false,goheiAllowed:true)) === standing.images[0], "减弱动态下御币仍在动")
                checks.append("gohei native identity, fourth-click selection, reduced motion and the standing placement")
            }
            if clips.contains(.execution) {
                let caster = PetBehavior(now:0, executionUnit: { 0 }); caster.setBase("idle",now:0)
                _ = caster.presentation(now:0.1,goheiAllowed:true,executionAllowed:true)
                for t in [1.0,1.1,1.2,1.3] { caster.click(now:t) }
                let table = clips[.execution], gohei = clips[.gohei]
                func at(_ t: Double, motion: Bool = true) -> PetPresentation { caster.presentation(now:t,motionAllowed:motion,goheiAllowed:true,executionAllowed:true) }
                let spell = at(2.8), burst = at(3.35), done = at(4.3)
                try require(spell.node == "react_execution" && image(for:spell) === table.images[4] && image(for:burst) === table.images[5]
                            && image(for:done) === table.images[6] && burst.shake != 0, "第四下点击掷中后没有放梦想封印")
                try require(image(for:at(2.8,motion:false)) === standing.images[0], "减弱动态下梦想封印仍在动")
                // Poses 1–3 are the approved gohei drawings, pixel for pixel.
                for i in 1...3 {
                    try require(table.images[i].tiffRepresentation == gohei.images[i].tiffRepresentation, "梦想封印第\(i)格不是批准的御币图")
                }
                // Drawn for real at 160 px: the burst shakes the picture sideways and nothing else.
                let sample = PetView(frame:NSRect(x:0,y:0,width:160,height:160)); sample.owner = self
                let keptArtwork = drawnArtwork; drawnArtwork = .execution; defer { drawnArtwork = keptArtwork }
                sample.image = table.images[5]
                func render() -> NSBitmapImageRep { let b = sample.bitmapImageRepForCachingDisplay(in:sample.bounds)!; sample.cacheDisplay(in:sample.bounds,to:b); return b }
                let still = render(); sample.shake = 3; let shaken = render(); sample.shake = 0
                let scale = CGFloat(still.pixelsWide) / 160, dx = Int(3 * scale)
                var same = 0, total = 0
                for y in stride(from:0, to:still.pixelsHigh, by:3) { for x in stride(from:0, to:still.pixelsWide - dx, by:3) {
                    total += 1; if still.colorAt(x:x,y:y) == shaken.colorAt(x:x + dx,y:y) { same += 1 }
                } }
                try require(Double(same) / Double(total) > 0.99, "梦想封印的震动不是整幅平移")
                if let reportPath = option("--qa-report") {
                    try? still.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:reportPath).deletingLastPathComponent().appendingPathComponent("native-execution-burst-160.png"))
                }
                checks.append("execution native identity: the fourth click's roll casts the seal, poses 1-3 are the gohei's, reduced motion, and the burst shake is a whole-picture shift")
            }
            if clips.contains(.float) {
                let carried = PetBehavior(now:0); carried.setBase("idle",now:0); carried.beginDrag(now:1)
                try require(image(for:carried.presentation(now:1.1,floatAllowed:true)) === clips[.float].images[1]
                            && image(for:carried.presentation(now:1.4,floatAllowed:true)) === clips[.float].images[2], "拖动时没有飘起来")
                try require(image(for:carried.presentation(now:1.4,motionAllowed:false,floatAllowed:true)) === clips[.float].images[1], "减弱动态下没有保持飘浮姿态")
                carried.endDrag(now:2)
                try require(image(for:carried.presentation(now:2.1,floatAllowed:true)) === standing.images[0], "放下后没有站好")
                checks.append("float native identity, drag selection, reduced motion hold, landing and the standing placement")
            }
            if clips.contains(.sweep) {
                let keeper = PetBehavior(now:0); keeper.remarksEnabled = true; keeper.clock = { PetClock(hour:9,month:11,day:11) }; keeper.setBase("idle",now:0)
                keeper.greet(now:1,sweep:true)
                let stroke = keeper.presentation(now:1.3,sweepAllowed:true)
                try require(stroke.node == "idle_sweep" && image(for:stroke) === clips[.sweep].images[1]
                            && image(for:keeper.presentation(now:1.7,sweepAllowed:true)) === clips[.sweep].images[2], "早晨问候没有扫地")
                try require(image(for:keeper.presentation(now:5,sweepAllowed:true)) === standing.images[0], "扫完没有回到站姿")
                checks.append("sweep native identity, morning greeting selection, return and the standing placement")
            }
            if clips.contains(.sit) {
                let down = DisplayBridge.plan(from:.standing,to:.table,authored:sitAvailable), up = DisplayBridge.plan(from:.table,to:.standing,authored:sitAvailable)
                try require(sitAvailable && down.first?.pose == .bend && down.contains { $0.pose == .crouch } && down.last?.pose == .incoming && up.first?.pose == .outgoing && up.last?.pose == .bend, "坐下和站起的顺序无效")
                checks.append("sit drawings native identity, the standing placement and the bridge order")
            }
            try require(reaction.image != nil && reaction.failure == nil, "生气表情加载失败")
            let model = PetBehavior(now:0); model.setBase("working",now:0)
            for t in [0.0,0.1,0.2,0.3] { model.click(now:t) }
            try require(image(for:model.presentation(now:0.4)) === reaction.image, "连点未选择已确认表情")
            try require(image(for:model.presentation(now:0.4,motionAllowed:false)) === standing.images[0], "减弱动态仍显示生气表情")
            model.setBase("needs_input",now:0.5)
            try require(image(for:model.presentation(now:1.6)) === standing.images[0], "反应结束未恢复最新工作状态")
            checks.append("verified annoyed artwork selection, reduced motion and restoration")
            if standing.images.count == 140 {
                let gaze = PetBehavior(now:0); gaze.setBase("idle",now:0)
                for t in [1.0,1.1,1.2] { gaze.click(now:t) }
                try require(image(for:gaze.presentation(now:1.3)) === standing.images[96] && standing.images[96] !== standing.images[0],
                            "三连点未显示半睁眼站姿")
                let relief = PetBehavior(now:0); relief.remarksEnabled = true
                relief.setBase("working",now:0); relief.setBase("round_ended",now:60)
                let breath = relief.presentation(now:60.3)
                try require(image(for:breath) === standing.images[97] && breath.caption == "这一轮收工了", "收工没有闭眼呼气或台词")
                try require(image(for:relief.presentation(now:60.3,motionAllowed:false)) === standing.images[0], "减弱动态下收工仍在动")
                checks.append("third-click stare and round-end breath use the approved standing eyelid drawings")
            }
            try require(clip.index(at: 0.6) == 6 && clip.index(at: 2.9) == 29 && clip.index(at: 4.0) == 0, "播放时间轴失败"); checks.append("chew, blink and loop timestamps")
            if !reduced { try require(frameIndex > 0 && timer != nil, "原生计时器未播放"); checks.append("actual timer advances animation") }
            // MacOps: the files may be missing, huge, half written or from a newer MacOps; none of that may hurt her.
            do {
                let dir = URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("reimu-macops-qa-\(UUID().uuidString)")
                try FileManager.default.createDirectory(at:dir, withIntermediateDirectories:true); defer { try? FileManager.default.removeItem(at:dir) }
                let feed = MacOpsFeed(root:dir)
                try require(feed.readTail().isEmpty && feed.loadSummary() == nil && !feed.eventsChanged(), "MacOps 文件不存在时读取不安全")
                try require(!MacOpsPanelModel(summary:nil, events:[], unread:[], root:dir).hasSummary, "MacOps 无数据时面板没有说明")
                func ev(_ id: String, _ time: String, _ kind: String, _ level: String) throws -> String {
                    let object: [String: Any] = ["id":id,"time":time,"source":"qa","kind":kind,"level":level,"title":"标题\(id)","text":"内容\(id)","ref":NSNull()]
                    return String(data:try JSONSerialization.data(withJSONObject:object),encoding:.utf8)!
                }
                let iso = ISO8601DateFormatter(), fresh = iso.string(from:Date()), old = iso.string(from:Date().addingTimeInterval(-86400))
                try ([try ev("a",old,"quota","warn"), "这一行不是 JSON", try ev("b",fresh,"quota","warn"), try ev("c",fresh,"cleanup_report","info")]
                     .joined(separator:"\n") + "\n").write(to:feed.eventsURL, atomically:true, encoding:.utf8)
                try require(feed.eventsChanged() && !feed.eventsChanged(), "MacOps 事件文件的变化检测不对")
                let all = feed.readTail()
                try require(all.map(\.id) == ["a","b","c"], "MacOps 事件解析不对（坏行应跳过）")
                try require(MacOpsFeed.unread(all,lastID:nil,lastTime:nil).map(\.id) == ["b","c"], "第一次运行应只算 12 小时内的事件")
                try require(MacOpsFeed.unread(all,lastID:"b",lastTime:fresh).map(\.id) == ["c"] && MacOpsFeed.unread(all,lastID:"c",lastTime:fresh).isEmpty,
                            "按已读 id 取新事件不对")
                try require(MacOpsFeed.unread(all,lastID:"轮转掉了",lastTime:old).map(\.id) == ["b","c"], "已读 id 不在尾部时应按时间取")
                let single = MacOpsFeed.line(for:[all[1]]), unknown = MacOpsFeed.line(for:[all[2]]), both = MacOpsFeed.line(for:[all[1],all[2]])
                let urgent = MacOpsFeed.line(for:[MacOpsEvent(id:"x",time:fresh,kind:"disk",level:.critical,title:"",text:""), all[2]])
                try require(single == ("额度快用完了！", .warn) && unknown == ("有条新消息", .info) && both == ("攒了2条提醒", .warn)
                            && urgent == ("2条提醒，有急的！", .critical), "MacOps 台词或合并不对")
                var big = ""; for i in 0..<12000 { big += try ev("pad\(i)",old,"disk","info") + "\n" }
                big += try ev("last",fresh,"disk","critical") + "\n"
                try big.write(to:feed.eventsURL, atomically:true, encoding:.utf8)
                let tail = feed.readTail()
                try require(big.utf8.count > 1_000_000 && tail.last?.id == "last" && tail.count < 12000 && tail.allSatisfy { $0.id.hasPrefix("pad") || $0.id == "last" },
                            "大文件没有只读尾部或尾部第一行没有丢弃")
                let summary: [String: Any] = ["updatedAt":fresh,"quota":["claude":["fiveHourPct":26,"weeklyPct":38],"codex":["primaryPct":94.0]],
                                              "roots":[["project":"Lean4Terria","id":"x","pct":21.1]],
                                              "projects":["Paley":["claude":6,"codex":68,"over":18,"maxPct":88.9]],
                                              "over":[["tool":"claude","id":"y","title":"某个对话","project":"Paley","pct":69.8,"limitPct":40]],
                                              "disk":["freeGiB":404.5,"totalGiB":926.4]]
                try JSONSerialization.data(withJSONObject:summary).write(to:feed.summaryURL)
                let shown = MacOpsPanelModel(summary:feed.loadSummary(), events:all, unread:["b"], root:dir)
                try require(shown.hasSummary && shown.quotas.map(\.pct) == [26, 38, 94] && shown.disk?.free == 404.5 && shown.brains.first?.label == "Lean4Terria"
                            && shown.brains.first?.pct == 21.1 && shown.over.count == 1 && shown.over[0].tool == "Claude" && shown.projects.first?.over == 18
                            && shown.unreadCount == 1 && shown.events.first?.id == "c" && shown.events.contains { $0.id == "b" && $0.unread && $0.text == "内容b" },
                            "MacOps 面板内容不全")
                // The real panel window holds the SwiftUI view.
                // A reminder about a conversation opens it: Codex threads in the Codex app, Claude Code sessions in the Claude app.
                let refLines = [#"{"id":"r1","time":"\#(fresh)","kind":"session_over","level":"warn","title":"t","text":"x","ref":{"tool":"codex","id":"01a250bf-e1ca-7a70-bb30-469a50d3bf7b","project":null,"pct":54.6}}"#,
                                #"{"id":"r2","time":"\#(fresh)","kind":"session_over","level":"warn","title":"t","text":"x","ref":{"tool":"claude","id":"local_309a21b5-496b-4aac-9ddb-e85f4979ea8a"}}"#,
                                #"{"id":"r3","time":"\#(fresh)","kind":"quota","level":"warn","title":"t","text":"x","ref":null}"#,
                                #"{"id":"r4","time":"\#(fresh)","kind":"session_over","level":"warn","title":"t","text":"x","ref":{"tool":"codex","id":"../settings?x=1"}}"#,
                                #"{"id":"r5","time":"\#(fresh)","kind":"session_over","level":"warn","title":"t","text":"x","ref":{"tool":"claude","id":"309a21b5-496b"}}"#]
                let refs = refLines.compactMap { MacOpsEvent(line: Substring($0)) }
                try require(refs.count == 5 && refs[0].link?.url.absoluteString == "codex://threads/01a250bf-e1ca-7a70-bb30-469a50d3bf7b"
                            && refs[1].link?.url.absoluteString == "claude://code/continue?session=local_309a21b5-496b-4aac-9ddb-e85f4979ea8a"
                            && refs[2].link == nil && refs[3].link == nil && refs[4].link == nil, "MacOps 提醒没有正确连到对话")
                let linked = MacOpsPanelModel(summary:feed.loadSummary(), events:refs, unread:[], root:dir)
                try require(linked.events.first { $0.id == "r1" }?.link?.tool == "codex" && linked.events.first { $0.id == "r3" }?.link == nil
                            && shown.over[0].link == nil && MacOpsLink(tool:"Claude", id:"local_abc-1")?.url.absoluteString == "claude://code/continue?session=local_abc-1",
                            "MacOps 面板的对话链接不对")
                macopsPanel.set(shown); try require(macopsPanel.hosting.fittingSize.height > 300, "MacOps 面板没有排版")
                // For review: the panel as the user would see it, light and dark, from the feed she was started with.
                if let reportPath = option("--qa-report") {
                    let review = MacOpsFeed(root:option("--macops-root").map { URL(fileURLWithPath:$0) } ?? MacOpsFeed.defaultRoot)
                    let model = MacOpsPanelModel(summary:review.loadSummary(), events:review.readTail(), unread:Set(review.readTail().suffix(1).map(\.id)), root:review.root)
                    for dark in [false, true] {
                        try? MainActor.assumeIsolated { MacOpsPanelController.render(model, dark:dark) }?.representation(using:.png,properties:[:])?
                            .write(to:URL(fileURLWithPath:reportPath).deletingLastPathComponent().appendingPathComponent(dark ? "native-macops-panel-dark.png" : "native-macops-panel.png"))
                    }
                }
                // Right after an alert a click opens the panel and clears the unread count; later, a click is a click again.
                macopsUnread = [all[1]]; macopsAlertedAt = now
                clicked(); try require(macopsPanel.isOpen && macopsUnread.isEmpty, "提醒后单击没有打开 MacOps 面板")
                macopsPanel.window.orderOut(nil); macopsUnread = [all[1]]; macopsAlertedAt = now - 60
                clicked(); try require(!macopsPanel.isOpen && macopsUnread.count == 1, "提醒过后很久单击仍打开了面板")
                macopsUnread = []; updateStatusTitle(); behavior.cancelTransient(now:now)
                checks.append("MacOps feed: missing files, change detection, read position by id then time, first-run window, bad lines, 1 MB+ tail, merged lines, panel text, conversation links, click opens the panel only right after an alert")
            }
            // Dot: its messages arrive only through `--dot-say`; the inbox is read like MacOps events and never logged.
            do {
                let dir = URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("reimu-dot-qa-\(UUID().uuidString)")
                defer { try? FileManager.default.removeItem(at:dir) }
                let feed = MacOpsFeed(root:dir)
                try require(feed.readTail().isEmpty && DotPanelModel(events:[], unread:[], root:dir).messages.isEmpty, "Dot 收件箱不存在时读取不安全")
                var refused = false
                do { try DotInbox.append(text:"  \n ", root:dir) } catch { refused = true }
                try require(refused && !FileManager.default.fileExists(atPath:feed.eventsURL.path), "空消息没有被拒绝")
                let first = try DotInbox.append(text:"论文第三节改完了，\n有两处\"引用\"要你确认。", title:"论文\n进度", level:nil, root:dir)
                let second = try DotInbox.append(text:String(repeating:"长", count:5000), title:String(repeating:"题", count:100), level:"warning", root:dir)
                let all = feed.readTail()
                try require(all.map(\.id) == [first, second] && all[0].text == "论文第三节改完了，\n有两处\"引用\"要你确认。" && all[0].title == "论文 进度"
                            && all[0].level == .info && all[0].source == "dot" && all[0].kind == "message" && all[0].date != nil
                            && all[1].text.count == DotInbox.maxText && all[1].title.count == DotInbox.maxTitle && all[1].level == .warn, "Dot 消息写入或读回不对")
                let written = try String(contentsOf:feed.eventsURL, encoding:.utf8)
                try require(written.split(separator:"\n").count == 2 && written.hasSuffix("\n"), "一条消息应只占一行")
                try require(MacOpsFeed.unread(all,lastID:nil,lastTime:nil).count == 2 && MacOpsFeed.unread(all,lastID:first,lastTime:nil).map(\.id) == [second]
                            && MacOpsFeed.unread(all,lastID:second,lastTime:nil).isEmpty, "Dot 已读位置不对")
                let one = DotInbox.line(for:[all[0]]), warned = DotInbox.line(for:[all[1]]), both = DotInbox.line(for:all)
                try require(one == ("Dot捎话来了", .info) && warned == ("Dot有事找你", .warn) && both == ("Dot留了2条话", .warn), "Dot 台词或合并不对")
                let shown = DotPanelModel(events:all, unread:[second], root:dir)
                try require(shown.messages.map(\.id) == [second, first] && shown.unreadCount == 1 && shown.total == 2 && shown.messages[1].title == "论文 进度"
                            && shown.path == feed.eventsURL.path, "Dot 面板内容不对")
                dotPanel.setDot(shown)
                try require(dotPanel.hosting.fittingSize.height > 150, "Dot 面板没有排版")
                // For review: the panel with made-up messages, light and dark. The user's real inbox is not drawn into review files.
                if let reportPath = option("--qa-report") {
                    let stamp = ISO8601DateFormatter().string(from:Date())
                    let sample = [MacOpsEvent(id:"s1",time:stamp,kind:"message",level:.info,title:"早上的整理",text:"昨天的三封邮件都回了；周五的评审改到下午三点。"),
                                  MacOpsEvent(id:"s2",time:stamp,kind:"message",level:.info,title:"",text:"第三节的证明补完了，\n引理 3.2 还差一个边界情形，我下午接着做。"),
                                  MacOpsEvent(id:"s3",time:stamp,kind:"message",level:.warn,title:"要你拿主意",text:"两种写法都能过审稿意见：A 改动小，B 更干净但要重跑实验。你定一个我就动手。")]
                    for dark in [false, true] {
                        try? MainActor.assumeIsolated { MacOpsPanelController.renderDot(DotPanelModel(events:sample, unread:["s3"], root:DotInbox.defaultRoot), dark:dark) }?
                            .representation(using:.png,properties:[:])?
                            .write(to:URL(fileURLWithPath:reportPath).deletingLastPathComponent().appendingPathComponent(dark ? "native-dot-panel-dark.png" : "native-dot-panel.png"))
                    }
                }
                // Right after she announced it a click opens the panel; later a click is a click; after both spoke, the later one wins.
                dotUnread = [all[0]]; dotAlertedAt = now
                clicked(); try require(dotPanel.isOpen && dotUnread.isEmpty, "Dot 捎话后单击没有打开面板")
                // Her words stay until she is clicked, however long that takes; with the switch off there are no words and a late click is a click.
                dotPanel.window.orderOut(nil); dotUnread = [all[0]]; dotAlertedAt = now - 3600
                let waiting = behavior.presentation(now:now, motionAllowed:false)
                try require(behavior.standingNotice == "Dot捎话来了" && waiting.caption == "Dot捎话来了", "Dot 的话没有留在头上")
                clicked(); try require(dotPanel.isOpen && dotUnread.isEmpty && behavior.standingNotice == nil, "留着的话被点后没有打开面板或没有收起")
                dotPanel.window.orderOut(nil)
                let wasOff = preferences.bool(forKey:"noDot"); preferences.set(true, forKey:"noDot")
                dotUnread = [all[0], all[1]]; dotAlertedAt = now - 3600
                try require(behavior.standingNotice == nil, "开关关掉后话仍留在头上")
                clicked(); try require(!dotPanel.isOpen && dotUnread.count == 2, "开关关掉时很久之后的单击仍打开了面板")
                preferences.set(wasOff, forKey:"noDot"); syncDotNotice()
                try require(behavior.standingNotice == "Dot留了2条话" && preferences.stringArray(forKey:"dotUnreadIDs") == [first, second], "未读的话没有合成一句或没有记下来")
                dotUnread = [all[0]]
                let news = MacOpsEvent(id:"m",time:"",kind:"quota",level:.warn,title:"",text:"")
                macopsUnread = [news]; macopsAlertedAt = now - 5; dotAlertedAt = now - 1
                clicked(); try require(dotPanel.isOpen && !macopsPanel.isOpen && macopsUnread.count == 1, "两边都说过话时单击没有打开后说的那个")
                dotPanel.window.orderOut(nil); dotUnread = [all[0]]; macopsAlertedAt = now - 1; dotAlertedAt = now - 5
                clicked(); try require(macopsPanel.isOpen && !dotPanel.isOpen && dotUnread.count == 1, "两边都说过话时单击没有打开后说的那个")
                macopsPanel.window.orderOut(nil); macopsUnread = []; dotUnread = []; macopsAlertedAt = -.infinity; dotAlertedAt = -.infinity
                updateStatusTitle(); behavior.cancelTransient(now:now)
                checks.append("Dot inbox: missing file, empty message refused, one line per message, cut to size, read position, her lines, panel text, her words stay until clicked and are remembered, click opens the panel of whoever spoke last")
            }
            let menu = makeMenu()
            let rows = menu.items.filter { !$0.isSeparatorItem }, folded = menu.items.compactMap(\.submenu)
            try require(rows.count <= 10 && folded.count == 3 && rows.last?.action == #selector(quit), "右键菜单顶层过长或缺少子菜单")
            try require(menu.items.contains { $0.action == #selector(showMacOps) } && folded[0].items.contains { $0.action == #selector(toggleMacOps) }, "右键菜单缺少 MacOps 状态或提醒开关")
            try require(!menu.items.contains { $0.action == #selector(showDot) } && folded[0].items.contains { $0.action == #selector(toggleDot) }
                        && folded[2].items.contains { $0.action == #selector(showDot) }, "右键菜单缺少 Dot 的话或它的开关")
            dotUnread = [MacOpsEvent(id:"menu",time:"",kind:"message",level:.info,title:"",text:"话")]
            try require(makeMenu().items.contains { $0.action == #selector(showDot) && $0.title.contains("1 条新的") }, "有未读的话时顶层菜单没有 Dot 的话")
            dotUnread = []
            try require(folded[0].items.contains { $0.action == #selector(toggleReduced) } && folded[0].items.contains { $0.action == #selector(toggleRemarks) }
                        && folded[1].items.contains { $0.action == #selector(resetPosition) } && folded[1].items.filter { $0.action == #selector(changeSize) }.count == 4
                        && folded[2].items.contains { $0.action == #selector(about) }, "右键子菜单内容不完整")
            checks.append("short context menu: one status line, four actions (MacOps status among them), three submenus and Quit")
            if interludeAvailable, let index = folded[0].items.firstIndex(where: { $0.action == #selector(toggleInterludes) }) {
                try require(folded[0].items[index].state == .on && interludeAllowed, "干活间隙开关默认没有打开")
                folded[0].performActionForItem(at: index); try require(!interludeEnabled && !interludeAllowed, "干活间隙开关关不掉")
                toggleInterludes(); try require(interludeEnabled && interludeAllowed, "干活间隙开关打不开")
                checks.append("the work-interlude switch under 行为 is on by default and really turns them off and on")
            } else if interludeAvailable { throw NSError(domain:"ReimuPet",code:1,userInfo:[NSLocalizedDescriptionKey:"行为菜单里没有干活间隙开关"]) }
            if guestAvailable, let index = folded[0].items.firstIndex(where: { $0.action == #selector(toggleGuests) }) {
                try require(folded[0].items[index].state == .on && guestAllowed, "来客开关默认没有打开")
                folded[0].performActionForItem(at: index); try require(!guestEnabled && !guestAllowed, "来客开关关不掉")
                toggleGuests(); try require(guestEnabled && guestAllowed, "来客开关打不开")
                checks.append("the guest switch under 行为 is on by default and really turns Marisa's visits off and on")
            } else if guestAvailable { throw NSError(domain:"ReimuPet",code:1,userInfo:[NSLocalizedDescriptionKey:"行为菜单里没有来客开关"]) }
            if executionAvailable, let index = folded[0].items.firstIndex(where: { $0.action == #selector(toggleExecution) }) {
                try require(folded[0].items[index].state == .on && executionAllowed, "梦想封印开关默认没有打开")
                folded[0].performActionForItem(at: index); try require(!executionEnabled && !executionAllowed, "梦想封印开关关不掉")
                toggleExecution(); try require(executionEnabled && executionAllowed, "梦想封印开关打不开")
                checks.append("the execution switch under 行为 is on by default and really turns it off and on")
            } else if executionAvailable { throw NSError(domain:"ReimuPet",code:1,userInfo:[NSLocalizedDescriptionKey:"行为菜单里没有梦想封印开关"]) }
            if orbsAvailable, let index = folded[0].items.firstIndex(where: { $0.action == #selector(toggleOrbs) }) {
                try require(folded[0].items[index].state == .on && orbsAllowed, "阴阳玉开关默认没有打开")
                folded[0].performActionForItem(at: index); try require(!orbsEnabled && !orbsAllowed, "阴阳玉开关关不掉")
                toggleOrbs(); try require(orbsEnabled && orbsAllowed, "阴阳玉开关打不开")
                checks.append("the orbs switch under 行为 is on by default and really turns them off and on")
            } else if orbsAvailable { throw NSError(domain:"ReimuPet",code:1,userInfo:[NSLocalizedDescriptionKey:"行为菜单里没有阴阳玉开关"]) }
            if !reduced, let index = menu.items.firstIndex(where: {$0.action == #selector(togglePause)}) {
                menu.performActionForItem(at: index); try require(paused && timer == nil, "暂停菜单失败")
                togglePause(); try require(!paused && timer != nil, "恢复失败"); checks.append("real menu pause and resume actions")
            }
            preferences.set(true, forKey: "reduced"); syncPlayback()
            try require(frameIndex == 0 && timer == nil, "减弱动态失败"); checks.append("reduced motion stops timer at frame zero")
            preferences.set(false, forKey: "reduced"); syncPlayback()
            sleepNow(); try require(timer == nil, "休眠未停计时器"); wakeNow(); checks.append("sleep/wake playback lifecycle")
            let old = panel.frame.origin
            moveDuringDrag(startOrigin: old, startPointer: NSPoint(x:100,y:100), endPointer: NSPoint(x:20,y:160))
            try require(panel.frame.origin == NSPoint(x:old.x-80,y:old.y+60), "拖动位移失败"); finishDrag(); checks.append("native window drag displacement and clamp")
            let size = item("320 px", #selector(changeSize)); size.tag = 320; changeSize(size)
            try require(panel.frame.width == 320 && preferences.double(forKey:"size") == 320, "大小记忆失败")
            let saved = panel.frame; place(defaultRect()); restorePosition()
            try require(panel.frame == saved, "位置恢复失败"); checks.append("resize and restore persisted position")
            let corner = NSPoint(x:panel.frame.minX + 1,y:panel.frame.maxY - 1)
            let center = NSPoint(x:panel.frame.midX,y:panel.frame.midY)
            try require(!solid(at:corner) && solid(at:center), "透明区鼠标穿透失败"); checks.append("alpha-based pointer hit testing")
            let meal = PetPresentation(node:"eat_onigiri",frame:0,caption:"",wantsAnimation:true,artwork:.eating)
            try require(image(for:meal) === clip.images[0], "喂食素材选择失败")
            displayedArtwork = .eating
            try require(displayedAlpha === clip.alpha && solid(at:center), "坐姿命中未随素材切换")
            displayedArtwork = .standing
            try require(displayedAlpha === standing.alpha, "站姿命中未恢复")
            checks.append("feeding and standing select their own image and alpha canvas")
            for side: CGFloat in [160,240,320,400,596] {
                let b=NSRect(x:0,y:0,width:side,height:side)
                let r=artworkRect(in:b,artwork:.eating)
                let seatedSupport=r.minY + (688-582)/688 * r.height
                let shoeSupport=side * (1254-1230)/1254
                try require(abs(seatedSupport-shoeSupport) < side/596, "站坐支撑线未对齐")
                try require(abs(r.width/r.height-1) < 0.000001, "坐姿非等比缩放")
            }
            checks.append("approved uniform seated placement and support edge across five sizes")
            // The derived rule must reproduce the approved seated placement, so a new pose
            // family needs two reviewed numbers rather than new placement code.
            let derived = ClipSpec(artwork:.eating,directory:"Pet",option:"--asset-root",
                side:688,frameCount:40,fps:10,stateSet:"reference_onigiri_example",state:"eat_blink",
                baseKey:"PetBaseSHA256",manifestKey:"PetManifestSHA256",
                placement:.supportAligned(scale:482.0/596,xFraction:(57 + 2.796511627906966)/596),
                supportEdge:582.0/688,frameFile:{ _ in "" })
            for side: CGFloat in [160,240,320,400,596] {
                let b=NSRect(x:0,y:0,width:side,height:side)
                let approved=artworkRect(in:b,artwork:.eating), rule=artworkRect(in:b,spec:derived)
                try require(abs(rule.minX-approved.minX) < 0.000001 &&
                            abs(rule.width-approved.width) < 0.000001, "派生摆放的横向或缩放不一致")
                try require(abs(rule.minY-approved.minY) < side/596, "派生摆放偏离已批准坐姿超过容差")
                let ruleSupport=rule.minY + (1 - derived.supportEdge) * rule.height
                try require(abs(ruleSupport - side * (1254-1230)/1254) < 0.000001, "派生摆放未对齐鞋线")
            }
            checks.append("derived support-aligned placement reproduces the approved seated rect")
            if ClipSpec.registry.contains(where:{$0.artwork == .slouch}) {
                let slouch=clips[.slouch]
                try require(slouch.fallback == nil && slouch.images.count == 140,"托腮素材验证失败")
                try require(slouch.index(at:6.4) == 128 && slouch.index(at:6.65) == 133,"托腮眨眼时序失败")
                let rest=PetBehavior(now:0); rest.setBase("idle",now:0); rest.previewSlouch(now:1)
                try require(image(for:rest.presentation(now:7.4)) === slouch.images[128],"托腮原生帧未选择")
                try require(image(for:rest.presentation(now:7.4,motionAllowed:false)) === slouch.images[0],"托腮减弱动态未冻结")
                displayedArtwork = .slouch
                try require(displayedAlpha === slouch.alpha,"托腮命中未切换")
                displayedArtwork = .standing
                for side:CGFloat in [160,240,320,400,596] {
                    let r=artworkRect(in:NSRect(x:0,y:0,width:side,height:side),artwork:.slouch)
                    try require(abs(r.minY+(1-568.0/596)*r.height-side*(1-1230.0/1254))<0.000001,"托腮支撑线失败")
                    try require(r.minY+(1-569.0/596)*r.height >= 0,"榻榻米被窗口底边裁剪")
                }
                let autoRest=PetBehavior(now:0,randomUnit:{0.27}); autoRest.setBase("idle",now:0)
                try require(image(for:autoRest.presentation(now:180)) === slouch.images[0],"自动托腮未选择原生素材")
                try require(image(for:autoRest.presentation(now:186.4)) === slouch.images[128],"自动托腮眨眼失败")
                try require(image(for:autoRest.presentation(now:194)) === standing.images[0],"自动托腮未恢复站姿")
                checks.append("automatic slouch native selection, blink and return")
                checks.append("slouch native selection, blink, reduced motion, hit mask and approved support alignment")
                let asked=PetBehavior(now:0); asked.setBase("needs_input",now:0)
                try require(image(for:asked.presentation(now:6.4,waitSlouchAllowed:true)) === slouch.images[128],"等确认未选择托腮素材")
                try require(image(for:asked.presentation(now:6.4,motionAllowed:false,waitSlouchAllowed:true)) === slouch.images[0],"等确认减弱动态未冻结")
                try require(image(for:asked.presentation(now:6.4)) === standing.images[0],"缺少托腮素材时等确认未保持站姿")
                checks.append("waiting for input shows the slouch loop, freezes under reduced motion and falls back to standing")
            }

            if ClipSpec.registry.contains(where:{$0.artwork == .sleeping}) {
                let sleep=clips[.sleeping]
                try require(sleep.fallback == nil && sleep.images.count == (nightSleepBuild ? 6 : (sleepChainPreview ? 5 : 1)),"睡姿素材失败")
                let m=PetBehavior(now:0); m.setBase("idle",now:0); m.previewSleep(now:1)
                try require(image(for:m.presentation(now:2)) === sleep.images[0],"睡姿选帧失败")
                try require(image(for:m.presentation(now:3,motionAllowed:false)) === sleep.images[0],"睡姿减弱动态失败")
                try require(image(for:m.presentation(now:61)) === standing.images[0],"睡姿到期未恢复")
                displayedArtwork = .sleeping
                try require(displayedAlpha === sleep.alpha,"睡姿命中区域失败")
                displayedArtwork = .standing
                for side:CGFloat in [160,240,320,400,596] {
                    let b=NSRect(x:0,y:0,width:side,height:side)
                    let r=artworkRect(in:b,artwork:.sleeping)
                    let visible=NSRect(x:r.minX+35.0/1254*r.width,y:r.minY+(1-1207.0/1254)*r.height,
                                       width:1186.0/1254*r.width,height:1156.0/1254*r.height)
                    try require(b.contains(visible),"睡姿可见区域裁剪")
                    try require(abs(visible.minY-side*(1-1230.0/1254))<0.000001,"睡姿支撑线失败")
                }
                if sleepChainPreview {
                    let chain=PetBehavior(now:0);chain.setBase("idle",now:0);chain.previewSleepChain(now:1)
                    for (time,index) in [(1.0,1),(2.0,2),(3.0,3),(4.0,0),(5.0,3),(5.6,0),(10.0,3),(11.0,1)] {
                        try require(image(for:chain.presentation(now:time)) === sleep.images[index],"睡眠短链选帧失败")
                    }
                    try require(image(for:chain.presentation(now:13)) === standing.images[0],"睡眠短链未恢复")
                    chain.previewSleepChain(now:14)
                    try require(image(for:chain.presentation(now:15,motionAllowed:false)) === sleep.images[0],"短链减弱动态未冻结")
                    checks.append("sleep preview chain native phase mapping, return and reduced motion")
                }
                checks.append("selected static sleep pose, reduced motion, expiry, hit mask and five-size support alignment")
                if nightSleepBuild {
                    let night=PetBehavior(now:0); night.clock = { PetClock(hour:1,month:11,day:11) }; night.idleAutonomy = false; night.setBase("idle",now:0)
                    _ = night.presentation(now:0.1,nightSleepAllowed:true)
                    let shown={ (t:Double,motion:Bool) in self.image(for:night.presentation(now:t,motionAllowed:motion,nightSleepAllowed:true)) }
                    try require(shown(1199,true) === standing.images[0],"不到二十分钟就睡了")
                    try require(shown(1200,true) === sleep.images[1] && shown(1201.5,true) === sleep.images[2] && shown(1202.6,true) === sleep.images[3],"入睡姿态顺序失败")
                    try require(shown(1210,true) === sleep.images[0] && shown(5000.8,true) === sleep.images[0],"没有保持睡姿")
                    try require(shown(1212,true) === sleep.images[4] && sleep.images[4] !== sleep.images[0] && shown(1213.5,true) === sleep.images[0],"睡着后没有呼吸起伏")
                    night.click(now:5001)
                    try require(shown(5001.2,true) === sleep.images[3] && shown(5002.9,true) === sleep.images[1],"点击没有叫醒她")
                    try require(shown(5003.5,true) === standing.images[0],"醒来后没有站起来")
                    _ = shown(5010,false)
                    try require(shown(6211,false) === sleep.images[0],"减弱动态下没有直接显示睡姿")
                    night.setBase("working",now:6300)
                    try require(night.presentation(now:6300.1,nightSleepAllowed:true).artwork != .sleeping,"开工没有叫醒她")
                    checks.append("night sleep native pose order, hold, breathing, click wake, reduced motion and work wake")
                }
            }
            let autonomous=PetBehavior(now:0,randomUnit:{0}); autonomous.setBase("idle",now:0)
            try require(image(for:autonomous.presentation(now:60)) === clip.images[0] &&
                        image(for:autonomous.presentation(now:64)) === clip.images[0], "挂机未播放两轮")
            try require(image(for:autonomous.presentation(now:68)) === standing.images[0], "挂机结束未回原站姿")
            checks.append("autonomous model selects actual native meal twice then original standing")
            if let reportPath=option("--qa-report") {
                let directory=URL(fileURLWithPath:reportPath).deletingLastPathComponent()
                for side: CGFloat in [160,596] {
                    let sample=PetView(frame:NSRect(x:0,y:0,width:side,height:side)); sample.owner=self
                    for art in ClipSpec.registry.map(\.artwork) {
                        displayedArtwork=art; sample.image=clips[art].images[0]
                        let bitmap=sample.bitmapImageRepForCachingDisplay(in:sample.bounds)!
                        sample.cacheDisplay(in:sample.bounds,to:bitmap)
                        try bitmap.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent("native-\(art.rawValue)-\(Int(side)).png"))
                    }
                }
                displayedArtwork = .standing
            }
            let negative = NSRect(x:-1920,y:-200,width:1920,height:1080)
            let fitted = fit(NSRect(x:-5000,y:2000,width:400,height:400), in:negative)
            try require(negative.contains(fitted), "副屏边界修复失败"); checks.append("negative-coordinate screen clamping")
            try require(fit(NSRect(x:0,y:0,width:400,height:400),in:NSRect(x:0,y:0,width:300,height:200)).height == 200, "小屏尺寸裁定失败")
            checks.append("small screen bounds")
            let petBefore = panel.frame, timerBefore = timer
            let buttonBefore = statusBubble.button.convert(statusBubble.button.bounds, to: nil)
                .offsetBy(dx: statusBubble.panel.frame.minX, dy: statusBubble.panel.frame.minY)
            statusBubble.button.performClick(nil)
            try require(!statusBubble.expanded && statusBubble.card.isHidden &&
                        preferences.bool(forKey:"statusBubbleCollapsed"), "收起按钮或偏好失败")
            try require(panel.frame == petBefore && timer === timerBefore &&
                        statusBubble.panel.frame == buttonBefore, "收起状态框移动了人物、按钮或重启了计时器")
            try require(statusBubble.panel.frame.width == 28, "收起后透明大窗口仍在占位")
            let restoredCollapsed = StatusBubbleController(expanded: !preferences.bool(forKey:"statusBubbleCollapsed"))
            try require(!restoredCollapsed.expanded, "状态框收起偏好恢复失败")
            statusBubble.button.performClick(nil)
            try require(statusBubble.expanded && !statusBubble.card.isHidden && panel.frame == petBefore,
                        "展开状态框失败")
            checks.append("real capsule button collapses/expands with stable pet, anchor and animation timer")
            let restoredBubble = StatusBubbleController(expanded: !preferences.bool(forKey:"statusBubbleCollapsed"))
            try require(restoredBubble.expanded, "状态框显示偏好恢复失败")
            checks.append("capsule expanded preference restores independently of character settings")
            let heldFrame = frameIndex
            statusBubble.update(WorkStatus(state:"working",active:2,unknown:1,providers:["codex"]))
            try require(statusBubble.card.titleField.stringValue == "Codex 工作状态" &&
                        statusBubble.card.detailField.stringValue == "工作中 · 2 项 · 另有 1 项待确认" &&
                        frameIndex == heldFrame && timer === timerBefore, "真实状态展示或动画独立性失败")
            statusBubble.update(WorkStatus(state:"round_ended",providers:["codex"]))
            try require(statusBubble.card.detailField.stringValue == "这一轮已结束", "结束被误写为任务成功")
            statusBubble.update(WorkStatus(state:"unknown",unknown:1))
            try require(statusBubble.card.titleField.stringValue == "工作状态" &&
                        statusBubble.card.detailField.stringValue == "工作状态待确认", "未知来源或状态文案不真实")
            checks.append("capsule shows observed counts, uncertainty and round-end without claiming task names or success")
            statusBubble.update(workStatus)
            let bubbleFrame = statusBubble.panel.frame, buttonFrame = statusBubble.button.frame
            let buttonPoint = NSPoint(x:bubbleFrame.minX+buttonFrame.midX,y:bubbleFrame.minY+buttonFrame.midY)
            let cornerPoint = NSPoint(x:bubbleFrame.minX+1,y:bubbleFrame.minY+1)
            try require(statusBubble.interactive(at:buttonPoint) && !statusBubble.interactive(at:cornerPoint),
                        "状态框透明区命中失败")
            checks.append("capsule circle accepts clicks while transparent corners pass through")
            for screen in [NSRect(x:0,y:0,width:1440,height:900), negative,
                           NSRect(x:0,y:0,width:300,height:200)] {
                for px in [screen.minX,screen.midX,screen.maxX-160] {
                    for py in [screen.minY,screen.midY,screen.maxY-160] {
                        let geometry = StatusBubbleLayout(pet:NSRect(x:px,y:py,width:160,height:160),screen:screen)
                        try require(screen.contains(geometry.expandedFrame) && screen.contains(geometry.collapsedFrame),
                                    "状态框屏幕边界失败")
                    }
                }
            }
            checks.append("27 capsule placements fit screen corners, negative display coordinates and small screens")
            let bottomPet = NSRect(x:100,y:0,width:160,height:160)
            let topPet = NSRect(x:100,y:740,width:160,height:160)
            let screen = NSRect(x:0,y:0,width:1440,height:900)
            try require(StatusBubbleLayout(pet:bottomPet,screen:screen).expandedFrame.minY > bottomPet.maxY &&
                        StatusBubbleLayout(pet:topPet,screen:screen).expandedFrame.maxY < topPet.minY,
                        "状态框上下避让失败")
            checks.append("capsule flips above/below at screen edges without repositioning pet")
            let compactSizes: [(CGFloat, CGFloat)] = [(160,208),(240,240),(320,280),(400,280)]
            for (side, width) in compactSizes {
                let compact = StatusBubbleLayout(pet:NSRect(x:100,y:200,width:side,height:side),screen:screen)
                try require(compact.expandedFrame.width == width && compact.card.height == 60 &&
                            compact.expandedFrame.height == 96 && compact.collapsedFrame.width == 28,
                            "紧凑状态框未随人物尺寸调整")
            }
            checks.append("compact capsule scales from 208 to 280 pt across all four pet sizes")
            do {
                let desk = NSRect(x:0,y:0,width:1440,height:900)
                for side in [CGFloat(160),400] {
                    let size = SpeechBalloonArt.fontSize(petWidth:side)
                    for line in PetLines.all { for style in [BalloonStyle.speech,.shout,.thought,.flat] {
                        let lines = BalloonStyle.wrap(line)
                        let body = NSRect(origin:NSPoint(x:200,y:200),size:SpeechBalloonArt.bodySize(lines,style:style,fontSize:size))
                        let outline = SpeechBalloonArt.shapes(style:style,body:body,tip:NSPoint(x:body.midX-20,y:body.minY-14),scale:size/12).outline
                        let text = SpeechBalloonArt.textSize(lines,fontSize:style == .shout ? size+1 : size)
                        let midY = body.midY - (style == .flat ? body.height*0.05 : 0)
                        for dx in [-0.5,0.5] { for dy in [-0.5,0.5] {
                            try require(outline.contains(NSPoint(x:body.midX+CGFloat(dx)*text.width,y:midY+CGFloat(dy)*text.height)),
                                        "台词「\(line)」超出\(style.rawValue)对话框")
                        } }
                    } }
                }
                let wide = NSSize(width:150,height:44)
                let middle = SpeechBalloonLayout(body:wide,pet:NSRect(x:600,y:300,width:160,height:160),screen:desk)
                try require(middle.side == .above && desk.contains(middle.frame) && middle.body.minY > middle.tip.y
                            && middle.tip.y < 460 && middle.tip.y > 440, "对话框没有放在头顶")
                let card = NSRect(x:576,y:468,width:208,height:96)
                let crowded = SpeechBalloonLayout(body:wide,pet:NSRect(x:600,y:300,width:160,height:160),screen:desk,avoid:card)
                try require(crowded.side != .above && !crowded.frame.intersects(card) && desk.contains(crowded.frame), "对话框盖住了任务状态框")
                let topRight = SpeechBalloonLayout(body:wide,pet:NSRect(x:1280,y:740,width:160,height:160),screen:desk)
                try require(topRight.side == .left && desk.contains(topRight.frame) && topRight.body.maxX < topRight.tip.x, "屏幕右上角的对话框没有朝向屏幕内侧")
                let topLeft = SpeechBalloonLayout(body:wide,pet:NSRect(x:0,y:740,width:160,height:160),screen:desk)
                try require(topLeft.side == .right && desk.contains(topLeft.frame), "屏幕左上角的对话框没有朝向屏幕内侧")
                let edge = SpeechBalloonLayout(body:wide,pet:NSRect(x:1280,y:300,width:160,height:160),screen:desk)
                try require(edge.side == .above && desk.contains(edge.frame), "贴右边缘时对话框跑出屏幕")
                let cramped = NSRect(x:0,y:0,width:200,height:200)
                let squeezed = SpeechBalloonLayout(body:wide,pet:NSRect(x:20,y:20,width:160,height:160),screen:cramped)
                try require(squeezed.frame.maxY <= cramped.maxY, "小屏幕上对话框超出顶部")
                try require(balloon.layout == nil && !balloon.panel.isVisible, "自检期间不应显示对话框")
                checks.append("every line fits inside all four manga balloons at the smallest and largest pet size")
                checks.append("balloon sits above the head, avoids the status card, faces inward at screen corners and stays on screen")
            }

            // Observation log: isolated temporary files only, never the real user log.
            let logRoot = URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("reimu-log-qa-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at:logRoot,withIntermediateDirectories:true)
            defer { try? FileManager.default.removeItem(at:logRoot) }
            let logPath = logRoot.appendingPathComponent("behavior.jsonl")
            let probe = PetLog(explicit:logPath.path,disabled:false)
            let traced = PetBehavior(now:0,randomUnit:{0})
            traced.onTrace = { kind, detail in probe.write(kind,detail) }
            traced.setBase("idle",now:0)
            _=traced.presentation(now:60)
            _=traced.presentation(now:68)
            probe.flush()
            let lines = try String(contentsOf:logPath,encoding:.utf8).split(separator:"\n").map(String.init)
            var decoded = [[String:Any]]()
            for line in lines where !line.isEmpty {
                guard let object = try JSONSerialization.jsonObject(with:Data(line.utf8)) as? [String:Any] else {
                    throw AssetFailure(message:"行为日志不是逐行 JSON")
                }
                try require(object["kind"] is String && object["at"] is String && object["uptime"] is Double,
                            "行为日志缺少必要字段")
                decoded.append(object)
            }
            let kinds = decoded.compactMap { $0["kind"] as? String }
            try require(kinds.contains("base") && kinds.contains("meal_attempt") &&
                        kinds.contains("action_start") && kinds.contains("action_end"),
                        "行为日志未记录挂机吃饭的完整生命周期")
            let attempt = decoded.first { $0["kind"] as? String == "meal_attempt" }
            try require(attempt?["hit"] as? String == "true" && attempt?["roll"] as? String == "0.000",
                        "行为日志未记录真实的随机结果")
            checks.append("behavior log records the real idle-meal lifecycle as one JSON object per line")

            let cap = 4096
            let bulk = PetLog(explicit:logPath.path,disabled:false,limit:cap)
            for index in 0..<400 { bulk.write("fill",["index":String(index)]) }
            bulk.flush()
            let rolled = logPath.appendingPathExtension("1")
            try require(FileManager.default.fileExists(atPath:rolled.path), "行为日志未轮转")
            let live = (try FileManager.default.attributesOfItem(atPath:logPath.path)[.size] as? Int) ?? -1
            let kept = (try FileManager.default.attributesOfItem(atPath:rolled.path)[.size] as? Int) ?? -1
            try require(live >= 0 && live <= cap + 1024 && kept > 0 && kept <= cap + 1024,
                        "轮转后的行为日志仍超出上限")
            bulk.write("after-roll",["ok":"true"]); bulk.flush()
            let resumed = try String(contentsOf:logPath,encoding:.utf8)
            try require(resumed.contains("after-roll"), "轮转后无法继续记录")
            checks.append("behavior log rotates at one bounded generation and keeps recording")

            let silent = PetLog(explicit:logRoot.appendingPathComponent("never.jsonl").path,disabled:true)
            silent.write("ignored"); silent.flush()
            try require(silent.url == nil && !FileManager.default.fileExists(atPath:logRoot.appendingPathComponent("never.jsonl").path),
                        "--no-behavior-log 未关闭记录")
            checks.append("--no-behavior-log writes nothing at all")

            let summaryModel = PetBehavior(now:0)
            behaviorNode = "idle_relaxed"
            workStatus = WorkStatus(state:"working",active:2,unknown:0,providers:["claude"])
            try require(idleMealSummary().contains("仅在已观察的闲置状态"), "非闲置摘要错误")
            workStatus = WorkStatus(state:"idle",active:0,unknown:0,providers:["claude"])
            behavior.setBase("idle",now:now)
            try require(idleMealSummary().contains("秒后尝试") || idleMealSummary().contains("下次检查即可尝试"),
                        "闲置摘要未报告真实倒计时")
            for node in PetBehavior.autonomousEpisodeNodes.sorted() {
                behaviorNode = node
                try require(idleMealSummary() == (node == PetAction.sweep.rawValue ? "挂机扫地：正在进行" : "挂机吃饭：正在进行"), "进行中摘要错误：" + node)
            }
            try require(PetBehavior.autonomousEpisodeNodes == [PetAction.idleMeal.rawValue,
                                                               PetAction.pauseChew.rawValue, PetAction.tableSlouch.rawValue,
                                                               PetAction.sweep.rawValue, PetAction.mealFrown.rawValue],
                        "挂机动作集合与动作池不一致")
            behaviorNode = "idle_relaxed"
            _=summaryModel
            checks.append("menu reports the real autonomy timer without predicting the random roll")

            try testPendingRequests()
            try testErrand()
            checks.append("errand: panel beside her and clear of her, the status card and Skydive's window; placed, blocked, manual, retract, cancel in flight, running, stopped and unclear phases; pasteboard only on 复制指令; no observed-task change")
            checks.append("input and approvals: fresh sessions only, exact local lookup, click priority, card, stale row, blocked ambiguous links, failed and successful dispatch, auto-close")
            let report: [String: Any] = ["status":"pass","checks":checks,"count":checks.count,
                "scope":"Native window/menu/timer behavior exercised programmatically; physical desktop review separate",
                "system_reduced_motion":NSWorkspace.shared.accessibilityDisplayShouldReduceMotion]
            if let path = option("--qa-report") { try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:path)) }
            print(String(data:try JSONSerialization.data(withJSONObject:report,options:[.sortedKeys]),encoding:.utf8)!)
            NSApp.terminate(nil)
        } catch { fputs("SELF TEST FAILED: \(error)\n",stderr); exit(2) }
    }
}

func option(_ name: String) -> String? {
    guard let i = CommandLine.arguments.firstIndex(of:name), i+1 < CommandLine.arguments.count else { return nil }
    return CommandLine.arguments[i+1]
}
// `ReimuPet --dot-say TEXT [--dot-title TITLE] [--dot-level info|warn|critical]` leaves a message for the running pet and
// exits; `--dot-say -` takes the text from standard input. This is how Dot (or anything else on this Mac) talks to her.
if let said = option("--dot-say") {
    let text = said == "-" ? String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self) : said
    do {
        let id = try DotInbox.append(text: text, title: option("--dot-title"), level: option("--dot-level"),
                                     root: option("--dot-root").map { URL(fileURLWithPath: $0) } ?? DotInbox.defaultRoot)
        print(id); exit(0)
    } catch {
        FileHandle.standardError.write(Data("ReimuPet --dot-say: \(error.localizedDescription)\n".utf8)); exit(1)
    }
}
if let path = option("--status-snapshot") {
    let now = option("--at").flatMap(Double.init) ?? Date().timeIntervalSince1970
    let status = WorkStatus.load(URL(fileURLWithPath:path),now:now)
    let result: [String:Any] = ["state":status.state,"active":status.active,"unknown":status.unknown,"providers":status.providers]
    print(String(data:try! JSONSerialization.data(withJSONObject:result,options:.sortedKeys),encoding:.utf8)!)
    exit(0)
}
if let path = option("--pack-frames") {
    // Build step only: slim the frames of an unsigned bundle whose Info.plist already pins its manifests.
    do {
        let pins = try FramePatches.pack(resources: URL(fileURLWithPath: path)) { FileHandle.standardError.write(Data(($0 + "\n").utf8)) }
        print(String(data: try JSONSerialization.data(withJSONObject: pins, options: .sortedKeys), encoding: .utf8)!)
        exit(0)
    } catch { FileHandle.standardError.write(Data("ReimuPet --pack-frames: \(error.localizedDescription)\n".utf8)); exit(1) }
}
if CommandLine.arguments.contains("--skydive-state") {
    // What the door sees right now (never the field's text). For checking a setup; changes nothing.
    print(String(data: try! JSONSerialization.data(withJSONObject: SkydiveAX.report(), options: [.prettyPrinted, .sortedKeys]), encoding: .utf8)!)
    exit(0)
}
let qa = CommandLine.arguments.contains("--self-test")
let resources = Bundle.main.resourceURL!
let reactionRoot = option("--reaction-root").map { URL(fileURLWithPath:$0) } ?? resources.appendingPathComponent("Reactions")
let reactionSHA = Bundle.main.object(forInfoDictionaryKey:"PetAnnoyedSHA256") as? String ?? ""
let reaction = ReactionArt.load(root:reactionRoot,sha:reactionSHA)
let poofSHA = Bundle.main.object(forInfoDictionaryKey:"PetPoofManifestSHA256") as? String
let poof = poofSHA.map { BridgeArt.load(root:option("--poof-root").map { URL(fileURLWithPath:$0) } ?? resources.appendingPathComponent("Poof"), manifestSHA:$0) }
do {
    var loaded = [PetArtwork: Clip]()
    for spec in ClipSpec.registry {
        let root = option(spec.option).map { URL(fileURLWithPath:$0) } ?? resources.appendingPathComponent(spec.directory)
        do {
            loaded[spec.artwork] = try Clip.load(root:root,spec:spec,
                baseSHA:Bundle.main.object(forInfoDictionaryKey:spec.baseKey) as? String ?? "",
                manifestSHA:Bundle.main.object(forInfoDictionaryKey:spec.manifestKey) as? String ?? "",
                patchesSHA:FramePatches.pinned(spec.directory))
        } catch where spec.artwork == .workEatingTier1 || spec.artwork == .workEatingTier2 || spec.artwork == .workEatingTier3 || spec.artwork == .workEatingTier4 || spec.artwork == .workEatingTier5 || spec.artwork == .teaBreak || spec.artwork == .kotatsu || spec.artwork == .breakDango || spec.artwork == .breakIce || spec.artwork == .breakPotato || spec.artwork == .breakSake || spec.artwork == .orbs || spec.artwork == .guestMarisa || spec.artwork == .workInterlude || spec.artwork == .yawn || spec.artwork == .droop || spec.artwork == .gohei || spec.artwork == .float || spec.artwork == .sweep || spec.artwork == .sit || spec.artwork == .stretch || spec.artwork == .delight || spec.artwork == .omikuji || spec.artwork == .rebattle || spec.artwork == .execution || (nightSleepBuild && spec.artwork == .sleeping) {
            guard let standing = loaded[.standing] else { throw error }
            loaded[spec.artwork] = Clip(base:standing.base,alpha:standing.alpha,images:[standing.base],
                                           durations:[0],fallback:error.localizedDescription)
        }
    }
    let clips = ClipSet(loaded)
    let clip = clips[.eating], standing = clips[.standing]
    if let sheet = option("--render-balloons") {
        // Review sheet only: the real drawings at 160 px with the balloon each kind of line gets.
        let samples: [(String, String, PetArtwork, Int)] = [
            ("嗯？来参拜的？", "react_notice", .standing, 0), ("……你很闲吗", "react_stare", .standing, 96),
            ("啧，再闹就退治你", "react_annoyed", .eating, 0), ("我自己会飞啦", "drag_float", .standing, 0),
            ("告一段落，喝茶", "idle_relaxed", .standing, 97), ("面汤要洒了！", "react_poke", .workEatingTier4, 0),
            ("有饭吃就是好日子", "react_notice", .workEatingTier3, 0), ("啧，出岔子了", "failed", .standing, 97),
            // Dot's announcement, which stays until she is clicked: standing, and over the bowl.
            (PetLines.dot[0], "idle_relaxed", .standing, 0), (PetLines.dotBatch(3, critical: true), "work_eating_task_3", .workEatingTier3, 0)]
        let cell = NSSize(width: 300, height: 290), columns = 5, rows = 2, scale = 2
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(cell.width) * columns * scale,
                                   pixelsHigh: Int(cell.height) * rows * scale, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        let zoom = NSAffineTransform(); zoom.scale(by: CGFloat(scale)); zoom.concat()
        for (index, sample) in samples.enumerated() {
            let area = NSRect(x: CGFloat(index % columns) * cell.width, y: CGFloat(rows - 1 - index / columns) * cell.height,
                              width: cell.width, height: cell.height)
            (index / columns == 0 ? NSColor(calibratedRed: 0.80, green: 0.84, blue: 0.90, alpha: 1)
                                  : NSColor(calibratedRed: 0.16, green: 0.19, blue: 0.25, alpha: 1)).setFill()
            area.fill()
            let pet = NSRect(x: area.minX + 50, y: area.minY + 14, width: 160, height: 160)
            let image = sample.1 == "react_annoyed" ? (reaction.image ?? clips[sample.2].images[0])
                : clips[sample.2].images[min(sample.3, clips[sample.2].images.count - 1)]
            image.draw(in: artworkRect(in: pet, artwork: sample.2), from: .zero, operation: .sourceOver, fraction: 1,
                       respectFlipped: false, hints: nil)
            let style = BalloonStyle.pick(text: sample.0, node: sample.1), lines = BalloonStyle.wrap(sample.0)
            let size = SpeechBalloonArt.fontSize(petWidth: pet.width)
            let alpha = sample.1 == "react_annoyed" ? (reaction.alpha ?? clips[sample.2].alpha) : clips[sample.2].alpha
            let unit = PetApp.opaqueUnitBounds(alpha), art = artworkRect(in: pet, artwork: sample.2)
            let character = NSRect(x: art.minX + unit.minX * art.width, y: art.minY + unit.minY * art.height,
                                   width: unit.width * art.width, height: unit.height * art.height)
            let layout = SpeechBalloonLayout(body: SpeechBalloonArt.bodySize(lines, style: style, fontSize: size),
                                             pet: character, screen: area.insetBy(dx: 2, dy: 2))
            SpeechBalloonArt.draw(lines, style: style, body: layout.body, tip: layout.tip, fontSize: size)
        }
        NSGraphicsContext.restoreGraphicsState()
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: sheet))
        print(sheet)
    } else if CommandLine.arguments.contains("--validate-assets") {
        var report:[String:Any] = ["status":clip.fallback == nil ? "animated" : "static-fallback","frames":clip.images.count,"duration":clip.total,"reason":clip.fallback ?? "none", "annoyed":reaction.image == nil ? "unavailable" : "verified", "annoyed_reason":reaction.failure ?? "none",
            "sleep_frames":ClipSpec.registry.contains(where:{$0.artwork == .sleeping}) ? clips[.sleeping].images.count : 0,
            "sleep_reason":ClipSpec.registry.contains(where:{$0.artwork == .sleeping}) ? (clips[.sleeping].fallback ?? "none") : "not packaged",
            "slouch_frames":ClipSpec.registry.contains(where:{$0.artwork == .slouch}) ? clips[.slouch].images.count : 0,
            "slouch_reason":ClipSpec.registry.contains(where:{$0.artwork == .slouch}) ? (clips[.slouch].fallback ?? "none") : "not packaged",
            "work_tier_1_frames":clips.contains(.workEatingTier1) ? clips[.workEatingTier1].images.count : 0,
            "work_tier_1_duration":clips.contains(.workEatingTier1) ? clips[.workEatingTier1].total : 0,
            "work_tier_1_reason":clips.contains(.workEatingTier1) ? (clips[.workEatingTier1].fallback ?? "none") : "not packaged",
            "work_tier_2_frames":clips.contains(.workEatingTier2) ? clips[.workEatingTier2].images.count : 0,
            "work_tier_2_duration":clips.contains(.workEatingTier2) ? clips[.workEatingTier2].total : 0,
            "work_tier_2_reason":clips.contains(.workEatingTier2) ? (clips[.workEatingTier2].fallback ?? "none") : "not packaged",
            "work_tier_3_frames":clips.contains(.workEatingTier3) ? clips[.workEatingTier3].images.count : 0,
            "work_tier_3_duration":clips.contains(.workEatingTier3) ? clips[.workEatingTier3].total : 0,
            "work_tier_3_reason":clips.contains(.workEatingTier3) ? (clips[.workEatingTier3].fallback ?? "none") : "not packaged",
            "work_tier_4_frames":clips.contains(.workEatingTier4) ? clips[.workEatingTier4].images.count : 0,
            "work_tier_4_duration":clips.contains(.workEatingTier4) ? clips[.workEatingTier4].total : 0,
            "work_tier_4_reason":clips.contains(.workEatingTier4) ? (clips[.workEatingTier4].fallback ?? "none") : "not packaged",
            "work_tier_5_frames":clips.contains(.workEatingTier5) ? clips[.workEatingTier5].images.count : 0,
            "work_tier_5_duration":clips.contains(.workEatingTier5) ? clips[.workEatingTier5].total : 0,
            "work_tier_5_reason":clips.contains(.workEatingTier5) ? (clips[.workEatingTier5].fallback ?? "none") : "not packaged",
            "poof_frames":poof?.puffs.count ?? 0, "poof_reason":poof.map { $0.failure ?? "none" } ?? "not packaged",
            "yawn_frames":clips.contains(.yawn) ? clips[.yawn].images.count : 0,
            "yawn_reason":clips.contains(.yawn) ? (clips[.yawn].fallback ?? "none") : "not packaged",
            "droop_frames":clips.contains(.droop) ? clips[.droop].images.count : 0,
            "droop_reason":clips.contains(.droop) ? (clips[.droop].fallback ?? "none") : "not packaged",
            "execution_frames":clips.contains(.execution) ? clips[.execution].images.count : 0,
            "execution_reason":clips.contains(.execution) ? (clips[.execution].fallback ?? "none") : "not packaged",
            "rebattle_frames":clips.contains(.rebattle) ? clips[.rebattle].images.count : 0,
            "rebattle_reason":clips.contains(.rebattle) ? (clips[.rebattle].fallback ?? "none") : "not packaged",
            "orbs_frames":clips.contains(.orbs) ? clips[.orbs].images.count : 0,
            "interlude_frames":clips.contains(.workInterlude) ? clips[.workInterlude].images.count : 0,
            "interlude_reason":clips.contains(.workInterlude) ? (clips[.workInterlude].fallback ?? "none") : "not packaged",
            "guest_frames":clips.contains(.guestMarisa) ? clips[.guestMarisa].images.count : 0,
            "guest_reason":clips.contains(.guestMarisa) ? (clips[.guestMarisa].fallback ?? "none") : "not packaged",
            "orbs_reason":clips.contains(.orbs) ? (clips[.orbs].fallback ?? "none") : "not packaged",
            "omikuji_frames":clips.contains(.omikuji) ? clips[.omikuji].images.count : 0,
            "omikuji_reason":clips.contains(.omikuji) ? (clips[.omikuji].fallback ?? "none") : "not packaged",
            "delight_frames":clips.contains(.delight) ? clips[.delight].images.count : 0,
            "delight_reason":clips.contains(.delight) ? (clips[.delight].fallback ?? "none") : "not packaged",
            "stretch_frames":clips.contains(.stretch) ? clips[.stretch].images.count : 0,
            "stretch_reason":clips.contains(.stretch) ? (clips[.stretch].fallback ?? "none") : "not packaged",
            "gohei_frames":clips.contains(.gohei) ? clips[.gohei].images.count : 0,
            "gohei_reason":clips.contains(.gohei) ? (clips[.gohei].fallback ?? "none") : "not packaged",
            "float_frames":clips.contains(.float) ? clips[.float].images.count : 0,
            "float_reason":clips.contains(.float) ? (clips[.float].fallback ?? "none") : "not packaged",
            "sweep_frames":clips.contains(.sweep) ? clips[.sweep].images.count : 0,
            "sweep_reason":clips.contains(.sweep) ? (clips[.sweep].fallback ?? "none") : "not packaged",
            "sit_frames":clips.contains(.sit) ? clips[.sit].images.count : 0,
            "sit_reason":clips.contains(.sit) ? (clips[.sit].fallback ?? "none") : "not packaged",
            "dango_frames":clips.contains(.breakDango) ? clips[.breakDango].images.count : 0,
            "dango_reason":clips.contains(.breakDango) ? (clips[.breakDango].fallback ?? "none") : "not packaged",
            "ice_frames":clips.contains(.breakIce) ? clips[.breakIce].images.count : 0,
            "ice_reason":clips.contains(.breakIce) ? (clips[.breakIce].fallback ?? "none") : "not packaged",
            "potato_frames":clips.contains(.breakPotato) ? clips[.breakPotato].images.count : 0,
            "potato_reason":clips.contains(.breakPotato) ? (clips[.breakPotato].fallback ?? "none") : "not packaged",
            "sake_frames":clips.contains(.breakSake) ? clips[.breakSake].images.count : 0,
            "sake_reason":clips.contains(.breakSake) ? (clips[.breakSake].fallback ?? "none") : "not packaged",
            "kotatsu_frames":clips.contains(.kotatsu) ? clips[.kotatsu].images.count : 0,
            "kotatsu_duration":clips.contains(.kotatsu) ? clips[.kotatsu].total : 0,
            "kotatsu_reason":clips.contains(.kotatsu) ? (clips[.kotatsu].fallback ?? "none") : "not packaged",
            "tea_break_frames":clips.contains(.teaBreak) ? clips[.teaBreak].images.count : 0,
            "tea_break_duration":clips.contains(.teaBreak) ? clips[.teaBreak].total : 0,
            "tea_break_reason":clips.contains(.teaBreak) ? (clips[.teaBreak].fallback ?? "none") : "not packaged",
            "standing_frames":standing.images.count,"standing_duration":standing.total,"standing_reason":standing.fallback ?? "none"]
        if CommandLine.arguments.contains("--verify-frame-patches") {
            let (count, failures) = FramePatches.verify(clips)
            report["patched_frames"] = count; report["patch_reason"] = failures.isEmpty ? "none" : failures.joined(separator: "; ")
        }
        print(String(data:try JSONSerialization.data(withJSONObject:report,options:[.sortedKeys]),encoding:.utf8)!)
    } else {
        let prefs = qa ? UserDefaults(suiteName:option("--qa-domain") ?? appID + ".qa")! : UserDefaults.standard
        let app = NSApplication.shared
        let delegate = PetApp(clips:clips,reaction:reaction,preferences:prefs,qa:qa)
        delegate.bridgeArt = poof
        app.delegate = delegate; app.run()
    }
} catch {
    fputs("ASSET ERROR: \(error.localizedDescription)\n",stderr)
    if !CommandLine.arguments.contains("--validate-assets") {
        _ = NSApplication.shared
        let alert = NSAlert(); alert.messageText = "灵梦桌宠无法启动"
        alert.informativeText = "静态基准图片缺失或损坏。请重新复制完整的应用。\n\n\(error.localizedDescription)"
        alert.runModal()
    }
    exit(1)
}
