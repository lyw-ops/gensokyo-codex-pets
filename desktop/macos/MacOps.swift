import AppKit
import SwiftUI

/// MacOps (~/Documents/MacOps) watches this Mac — AI sessions over their context line, quotas, the disk — and
/// writes what it finds to ~/.local/share/macops/state/. Reimu tells the user about it. This file only reads
/// those files; nothing here writes to MacOps.
/// The conversation an event or an over-the-line entry is about, as a link that opens it in its own app:
/// a Codex thread in the Codex app, a Claude Code session in the Claude app. Only ids of the shape each app
/// accepts make a link; anything else (no ref, another tool, an odd id) is simply not clickable.
struct MacOpsLink: Equatable {
    let tool: String, id: String, url: URL
    init?(tool: String?, id: String?) {
        guard let tool = tool?.lowercased(), let id, id.count <= 80 else { return nil }
        let plain = id.unicodeScalars.allSatisfy { ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || $0 == "-" || $0 == "_" }
        guard plain else { return nil }
        switch tool {
        case "codex":
            guard !id.isEmpty, !id.contains("_"), let url = URL(string: "codex://threads/\(id)") else { return nil }
            self.url = url
        case "claude":
            guard id.hasPrefix("local_"), id.count > 6, !id.dropFirst(6).contains("_"),
                  let url = URL(string: "claude://code/continue?session=\(id)") else { return nil }
            self.url = url
        default: return nil
        }
        self.tool = tool; self.id = id
    }
    init?(ref: Any?) {
        guard let d = ref as? [String: Any] else { return nil }
        self.init(tool: d["tool"] as? String, id: d["id"] as? String)
    }
    var app: String { tool == "codex" ? "Codex" : "Claude" }
}

struct MacOpsEvent: Equatable {
    let id: String, time: String, source: String, kind: String, level: MacOpsLevel, title: String, text: String
    var link: MacOpsLink? = nil
    var date: Date? { MacOpsFeed.date(time) }

    /// One line of events.jsonl, or nil when the line is not a usable event.
    init?(line: Substring) {
        guard let data = line.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: data),
              let d = object as? [String: Any], let id = d["id"] as? String, !id.isEmpty else { return nil }
        self.id = id
        time = d["time"] as? String ?? ""
        source = d["source"] as? String ?? ""
        kind = d["kind"] as? String ?? ""
        level = MacOpsLevel(d["level"] as? String)
        title = d["title"] as? String ?? ""
        text = d["text"] as? String ?? ""
        link = MacOpsLink(ref: d["ref"])
    }
    init(id: String, time: String, kind: String, level: MacOpsLevel, title: String, text: String, link: MacOpsLink? = nil) {
        self.id = id; self.time = time; source = "test"; self.kind = kind; self.level = level; self.title = title; self.text = text; self.link = link
    }
}

enum MacOpsLevel: Int, Comparable {
    case info = 0, warn, critical
    /// Anything MacOps adds later that is not a known level is treated as information.
    init(_ name: String?) {
        switch name?.lowercased() {
        case "critical", "error": self = .critical
        case "warn", "warning": self = .warn
        default: self = .info
        }
    }
    static func < (a: MacOpsLevel, b: MacOpsLevel) -> Bool { a.rawValue < b.rawValue }
    var mark: String { self == .critical ? "‼︎" : (self == .warn ? "⚠︎" : "·") }
    var name: String { self == .critical ? "critical" : (self == .warn ? "warn" : "info") }
}

final class MacOpsFeed {
    static let defaultRoot = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/share/macops/state")
    /// Only the end of the event stream is read; a reader that fell further behind than this starts from what is there.
    static let tailBytes = 256 * 1024
    /// On the very first run nothing has been read yet: events from the last twelve hours still count as news.
    static let firstRunWindow: TimeInterval = 12 * 3600
    let root: URL
    var eventsURL: URL { root.appendingPathComponent("events.jsonl") }
    var summaryURL: URL { root.appendingPathComponent("summary.json") }
    private var seenEvents: (size: UInt64, modified: Date)?
    init(root: URL) { self.root = root }

    /// True when events.jsonl looks different from the last call (size or modification time); false when it is missing.
    func eventsChanged() -> Bool {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: eventsURL.path),
              let size = (attributes[.size] as? NSNumber)?.uint64Value, let modified = attributes[.modificationDate] as? Date
        else { seenEvents = nil; return false }
        defer { seenEvents = (size, modified) }
        return seenEvents.map { $0.size != size || $0.modified != modified } ?? true
    }

    /// The events at the end of the stream, oldest first. A missing or unreadable file is an empty stream; a line cut in
    /// half by the tail window, or one that is not an event, is skipped.
    func readTail(limit: Int = MacOpsFeed.tailBytes) -> [MacOpsEvent] {
        guard let handle = try? FileHandle(forReadingFrom: eventsURL) else { return [] }
        defer { try? handle.close() }
        guard let size = try? handle.seekToEnd() else { return [] }
        let start = size > UInt64(limit) ? size - UInt64(limit) : 0
        guard (try? handle.seek(toOffset: start)) != nil, let data = try? handle.readToEnd(), !data.isEmpty else { return [] }
        var text = String(decoding: data, as: UTF8.self)[...]
        if start > 0 {   // the first line is only the end of one
            guard let newline = text.firstIndex(of: "\n") else { return [] }
            text = text[text.index(after: newline)...]
        }
        return text.split(separator: "\n").compactMap { MacOpsEvent(line: $0) }
    }

    /// What has not been read yet. `lastID` is the last event already taken; when it has fallen out of the tail, its
    /// time decides; with neither, it is the first run and only recent events count.
    static func unread(_ events: [MacOpsEvent], lastID: String?, lastTime: String?, now: Date = Date()) -> [MacOpsEvent] {
        if let lastID, let index = events.lastIndex(where: { $0.id == lastID }) { return Array(events[(index + 1)...]) }
        if let lastTime, let after = date(lastTime) { return events.filter { ($0.date ?? .distantFuture) > after } }
        let since = now.addingTimeInterval(-firstRunWindow)
        return events.filter { ($0.date ?? .distantPast) >= since }
    }

    func loadSummary() -> [String: Any]? {
        guard let data = try? Data(contentsOf: summaryURL), let object = try? JSONSerialization.jsonObject(with: data) else { return nil }
        return object as? [String: Any]
    }

    static func date(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter(), fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return plain.date(from: text) ?? fractional.date(from: text)
    }

    /// The one line she says for a batch of new events, and how loudly. Several events become one line, never several balloons.
    static func line(for batch: [MacOpsEvent]) -> (text: String, level: MacOpsLevel) {
        let level = batch.map(\.level).max() ?? .info
        guard batch.count == 1, let event = batch.first else { return (PetLines.macopsBatch(batch.count, critical: level == .critical), level) }
        let lines = PetLines.macops[event.kind] ?? PetLines.macopsByLevel
        return (lines[min(level.rawValue, lines.count - 1)], level)
    }

    // MARK: the status panel's text

    static func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }
    static func percent(_ value: Any?) -> String {
        guard let v = number(value) else { return "—" }
        return v.rounded() == v ? "\(Int(v))%" : String(format: "%.1f%%", v)
    }
    static func hhmm(_ text: String?) -> String {
        guard let text, let d = date(text) else { return "—" }
        let f = DateFormatter(); f.dateFormat = Calendar.current.isDateInToday(d) ? "HH:mm" : "MM-dd HH:mm"; return f.string(from: d)
    }
}

/// What the status panel shows, read once from summary.json and the event tail. Plain values, so it can be checked without a window.
struct MacOpsPanelModel {
    struct Meter: Identifiable { let id: String; let label: String; let pct: Double?; let warn: Double; let critical: Double; var note: String? = nil }
    struct Project: Identifiable { let id: String; let claude: Int; let codex: Int; let over: Int; let maxPct: Double? }
    struct Over: Identifiable { let id: String; let tool: String; let project: String; let title: String; let pct: Double?; let limit: Double?; var link: MacOpsLink? = nil }
    struct Event: Identifiable { let id: String; let time: String; let level: MacOpsLevel; let title: String; let text: String; let unread: Bool; var link: MacOpsLink? = nil }
    var hasSummary = false
    var updated = "—", minutesAgo: Int? = nil
    var quotas = [Meter](), brains = [Meter](), projects = [Project](), over = [Over](), events = [Event]()
    var disk: (free: Double, total: Double)? = nil
    var root = ""
    var unreadCount: Int { events.filter(\.unread).count }

    init(summary: [String: Any]?, events tail: [MacOpsEvent], unread: Set<String>, root url: URL, now: Date = Date()) {
        root = url.path
        events = tail.suffix(12).reversed().map { Event(id: $0.id, time: MacOpsFeed.hhmm($0.time), level: $0.level,
                                                         title: $0.title.isEmpty ? $0.kind : $0.title, text: $0.text, unread: unread.contains($0.id),
                                                         link: $0.link) }
        guard let summary else { return }
        hasSummary = true
        let n = MacOpsFeed.number
        updated = MacOpsFeed.hhmm(summary["updatedAt"] as? String)
        if let u = summary["updatedAt"] as? String, let d = MacOpsFeed.date(u) { minutesAgo = max(0, Int(now.timeIntervalSince(d) / 60)) }
        let quota = summary["quota"] as? [String: Any] ?? [:]
        let claude = quota["claude"] as? [String: Any] ?? [:], codex = quota["codex"] as? [String: Any] ?? [:]
        quotas = [Meter(id: "c5", label: "Claude · 5 小时", pct: n(claude["fiveHourPct"]), warn: 80, critical: 95),
                  Meter(id: "cw", label: "Claude · 每周", pct: n(claude["weeklyPct"]), warn: 80, critical: 95),
                  Meter(id: "xw", label: "Codex · 每周", pct: n(codex["primaryPct"]), warn: 80, critical: 95)]
        if n(codex["secondaryPct"]) != nil { quotas.append(Meter(id: "x2", label: "Codex · 次级", pct: n(codex["secondaryPct"]), warn: 80, critical: 95)) }
        let d = summary["disk"] as? [String: Any] ?? [:]
        if let free = n(d["freeGiB"]), let total = n(d["totalGiB"]), total > 0 { disk = (free, total) }
        brains = (summary["roots"] as? [[String: Any]] ?? []).enumerated().map { i, r in
            Meter(id: "b\(i)", label: r["project"] as? String ?? "?", pct: n(r["pct"]), warn: 40, critical: 50)
        }
        let p = summary["projects"] as? [String: Any] ?? [:]
        projects = p.keys.map { name in
            let v = p[name] as? [String: Any] ?? [:]
            return Project(id: name, claude: Int(n(v["claude"]) ?? 0), codex: Int(n(v["codex"]) ?? 0), over: Int(n(v["over"]) ?? 0), maxPct: n(v["maxPct"]))
        }.sorted { ($0.maxPct ?? 0) > ($1.maxPct ?? 0) }
        over = (summary["over"] as? [[String: Any]] ?? []).enumerated().map { i, o in
            Over(id: (o["id"] as? String ?? "") + "#\(i)", tool: (o["tool"] as? String ?? "") == "codex" ? "Codex" : "Claude",
                 project: o["project"] as? String ?? "?", title: o["title"] as? String ?? (o["id"] as? String ?? ""), pct: n(o["pct"]), limit: n(o["limitPct"]),
                 link: MacOpsLink(tool: o["tool"] as? String, id: o["id"] as? String))
        }.sorted { ($0.pct ?? 0) > ($1.pct ?? 0) }
    }
}

// MARK: the panel

private func tone(_ pct: Double?, warn: Double, critical: Double) -> Color {
    guard let pct else { return .secondary }
    return pct >= critical ? Color(nsColor: .systemRed) : (pct >= warn ? Color(nsColor: .systemOrange) : Color(nsColor: .systemGreen))
}
private let digits = Font.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()

private struct Card<Content: View>: View {
    let title: String, symbol: String
    var trailing: String? = nil
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Text(title).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                Spacer()
                if let trailing { Text(trailing).font(.system(size: 11, design: .rounded)).monospacedDigit().foregroundStyle(.tertiary) }
            }
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.045)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
    }
}

private struct Bar: View {
    let fraction: Double, color: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule().fill(color).frame(width: max(4, g.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: 6)
    }
}

private struct MeterRow: View {
    let meter: MacOpsPanelModel.Meter
    var body: some View {
        let color = tone(meter.pct, warn: meter.warn, critical: meter.critical)
        VStack(spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(meter.label).font(.system(size: 13)).lineLimit(1)
                Spacer()
                Text((meter.note.map { $0 + " " } ?? "") + (meter.pct.map { MacOpsFeed.percent($0) } ?? "—")).font(digits)
                    .foregroundStyle(meter.pct == nil ? Color.secondary : color)
            }
            Bar(fraction: (meter.pct ?? 0) / 100, color: color)
        }
    }
}

/// A row that opens its conversation when clicked: highlighted under the pointer, with a small arrow saying where it goes.
/// Without a link it is the plain row.
/// (A plain class rather than `@State`: the command-line build has no SwiftUI macro plugin.)
private final class Hover: ObservableObject { @Published var on = false }
struct Linked<Content: View>: View {
    let link: MacOpsLink?, open: (MacOpsLink) -> Void
    @ViewBuilder let content: Content
    @StateObject private var hover = Hover()
    var body: some View {
        if let link {
            Button { open(link) } label: {
                HStack(alignment: .top, spacing: 6) {
                    content
                    Image(systemName: "arrow.up.forward.app").font(.system(size: 11, weight: .medium))
                        .foregroundStyle(hover.on ? Color.accentColor : Color.secondary.opacity(0.6)).padding(.top, 2)
                }
                .padding(.horizontal, 6).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(hover.on ? 0.08 : 0)))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, -6).padding(.vertical, -4)
            .help("在 \(link.app) 里打开这个对话")
            .onHover { inside in
                hover.on = inside
                (inside ? NSCursor.pointingHand : NSCursor.arrow).set()
            }
        } else {
            content
        }
    }
}

struct MacOpsPanelView: View {
    let model: MacOpsPanelModel
    /// What a click on a row with a conversation does; the panel itself never opens anything.
    var open: (MacOpsLink) -> Void = { _ in }
    /// Off only for review images: the offscreen renderer draws nothing inside a ScrollView.
    var scrolls = true
    var body: some View {
        if scrolls { ScrollView { sections } } else { sections }
    }
    private var sections: some View {
            VStack(alignment: .leading, spacing: 12) {
                header
                if !model.hasSummary {
                    Card(title: "还没有数据", symbol: "tray") {
                        Text("找不到或读不了 summary.json。MacOps 的看门狗每 5 分钟写一次。").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                } else {
                    Card(title: "额度", symbol: "gauge.with.dots.needle.67percent") { VStack(spacing: 10) { ForEach(model.quotas) { MeterRow(meter: $0) } } }
                    if let disk = model.disk {
                        let used = ((1 - disk.free / disk.total) * 100).rounded()
                        Card(title: "磁盘", symbol: "internaldrive") {
                            MeterRow(meter: .init(id: "disk", label: String(format: "空闲 %.1f GiB · 共 %.0f GiB", disk.free, disk.total), pct: used,
                                                  warn: 85, critical: 95, note: "已用"))
                        }
                    }
                    if !model.brains.isEmpty {
                        Card(title: "项目大脑 · 上下文", symbol: "brain") { VStack(spacing: 10) { ForEach(model.brains) { MeterRow(meter: $0) } } }
                    }
                    if !model.projects.isEmpty { projectsCard }
                    overCard
                }
                eventsCard
                Text(model.root).font(.system(size: 10)).foregroundStyle(.tertiary).lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .center).padding(.top, 2)
            }
            .padding(.horizontal, 14).padding(.top, 34).padding(.bottom, 14)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("MacOps").font(.system(size: 20, weight: .bold, design: .rounded))
                Text(model.hasSummary ? "更新于 \(model.updated)" + (model.minutesAgo.map { " · \($0) 分钟前" } ?? "") : "等待 MacOps 数据")
                    .font(.system(size: 11, design: .rounded)).monospacedDigit().foregroundStyle(.secondary)
            }
            Spacer()
            if model.unreadCount > 0 {
                Text("\(model.unreadCount) 条新提醒").font(.system(size: 11, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Color(nsColor: .systemOrange).opacity(0.18)))
                    .foregroundStyle(Color(nsColor: .systemOrange))
            }
        }
    }

    private var projectsCard: some View {
        Card(title: "项目会话", symbol: "square.stack.3d.up") {
            VStack(spacing: 7) {
                ForEach(model.projects) { p in
                    HStack(spacing: 8) {
                        Text(p.id).font(.system(size: 13)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        Text("Claude \(p.claude)").frame(width: 66, alignment: .trailing)
                        Text("Codex \(p.codex)").frame(width: 62, alignment: .trailing)
                        Text("超线 \(p.over)").frame(width: 48, alignment: .trailing)
                            .foregroundStyle(p.over > 0 ? Color(nsColor: .systemOrange) : Color.secondary)
                        Text(p.maxPct.map { MacOpsFeed.percent($0) } ?? "—").font(digits).frame(width: 52, alignment: .trailing)
                            .foregroundStyle(tone(p.maxPct, warn: 60, critical: 85))
                    }
                    .font(.system(size: 11, design: .rounded)).monospacedDigit().foregroundStyle(.secondary)
                }
            }
        }
    }

    private var overCard: some View {
        Card(title: "超线对话", symbol: "exclamationmark.bubble", trailing: "\(model.over.count) 个") {
            if model.over.isEmpty { Text("没有").font(.system(size: 12)).foregroundStyle(.secondary) }
            VStack(spacing: 8) {
                ForEach(model.over.prefix(10)) { o in
                    Linked(link: o.link, open: open) { HStack(alignment: .top, spacing: 10) {
                        Text(o.pct.map { MacOpsFeed.percent($0) } ?? "—").font(digits)
                            .foregroundStyle(tone(o.pct, warn: 0, critical: 85)).frame(width: 52, alignment: .leading)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(o.title).font(.system(size: 13)).lineLimit(1).truncationMode(.tail)
                            Text("\(o.tool) · \(o.project) · 线 \(o.limit.map { MacOpsFeed.percent($0) } ?? "—")")
                                .font(.system(size: 11, design: .rounded)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    } }
                }
                if model.over.count > 10 {
                    Text("另有 \(model.over.count - 10) 个").font(.system(size: 11)).foregroundStyle(.tertiary).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var eventsCard: some View {
        Card(title: "最近提醒", symbol: "bell") {
            if model.events.isEmpty { Text("没有").font(.system(size: 12)).foregroundStyle(.secondary) }
            VStack(spacing: 8) {
                ForEach(model.events) { e in
                    Linked(link: e.link, open: open) { HStack(alignment: .top, spacing: 8) {
                        Image(systemName: e.level == .critical ? "xmark.octagon.fill" : (e.level == .warn ? "exclamationmark.triangle.fill" : "info.circle.fill"))
                            .font(.system(size: 12))
                            .foregroundStyle(e.level == .critical ? Color(nsColor: .systemRed) : (e.level == .warn ? Color(nsColor: .systemOrange) : Color.secondary))
                            .frame(width: 16)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 6) {
                                Text(e.title).font(.system(size: 13, weight: e.unread ? .semibold : .regular)).lineLimit(1)
                                if e.unread { Circle().fill(Color(nsColor: .systemBlue)).frame(width: 6, height: 6) }
                                Spacer(minLength: 4)
                                Text(e.time).font(.system(size: 11, design: .rounded)).monospacedDigit().foregroundStyle(.tertiary)
                            }
                            if !e.text.isEmpty { Text(e.text).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2) }
                        }
                    } }
                }
            }
        }
    }
}

/// A small translucent window above the others, like the pet; it closes like any window and its text can be selected.
/// The panel floats and is usually not the key window; its rows must answer the first click, not spend it on focus.
private final class FirstClickHostingView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class MacOpsPanelController: NSObject {
    let window: NSPanel
    let hosting: NSHostingView<AnyView>
    /// Called when a row with a conversation is clicked; the owner opens it.
    var onOpen: ((MacOpsLink) -> Void)?
    override init() {
        window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 400, height: 600),
                         styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "MacOps 状态 · 灵梦"
        window.titleVisibility = .hidden; window.titlebarAppearsTransparent = true; window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false; window.level = .floating; window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.minSize = NSSize(width: 340, height: 320)
        let blur = NSVisualEffectView(); blur.material = .popover; blur.blendingMode = .behindWindow; blur.state = .active
        hosting = FirstClickHostingView(rootView: AnyView(EmptyView()))
        hosting.frame = blur.bounds; hosting.autoresizingMask = [.width, .height]
        blur.addSubview(hosting)
        window.contentView = blur
        super.init()
    }
    var isOpen: Bool { window.isVisible }
    func set(_ model: MacOpsPanelModel) { hosting.rootView = AnyView(MacOpsPanelView(model: model, open: { [weak self] in self?.onOpen?($0) })) }
    func show(_ model: MacOpsPanelModel, near pet: NSRect?) {
        set(model)
        showNear(pet)
    }
    func showNear(_ pet: NSRect?) {
        if !window.isVisible, let pet, let screen = NSScreen.screens.first(where: { $0.frame.intersects(pet) }) ?? NSScreen.main {
            let area = screen.visibleFrame, size = window.frame.size
            var x = pet.minX - size.width - 12; if x < area.minX { x = pet.maxX + 12 }
            let y = min(max(pet.midY - size.height / 2, area.minY), area.maxY - size.height)
            window.setFrameOrigin(NSPoint(x: min(max(x, area.minX), area.maxX - size.width), y: y))
        }
        window.orderFrontRegardless()
    }
    func update(_ model: MacOpsPanelModel) { if window.isVisible { set(model) } }
    /// The panel drawn on a plain window background, for review images.
    @MainActor static func render(_ model: MacOpsPanelModel, dark: Bool, width: CGFloat = 400) -> NSBitmapImageRep? {
        let view = MacOpsPanelView(model: model, scrolls: false)
            .frame(width: width)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.colorScheme, dark ? .dark : .light)
        let renderer = ImageRenderer(content: view); renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: image)
    }
}
