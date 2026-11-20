import AppKit
import SwiftUI

/// Dot is the user's cloud agent in the Codex app. What it tells the user stays in the cloud: nothing on this Mac holds
/// the words, so there is nothing here to read them from. Instead Dot is asked to leave its messages itself.
/// `ReimuPet --dot-say …` appends one JSON object per line to ~/.local/share/reimu-pet/dot/events.jsonl, in the shape
/// MacOps uses for its events, and the running pet reads that file the way it reads MacOps. Nothing in this file talks
/// to Codex or to the network, and the words are never written to the behavior log.
enum DotInbox {
    static let defaultRoot = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/share/reimu-pet/dot")
    /// Longer messages are cut: the panel is a note from Dot, not a document viewer.
    static let maxText = 4000, maxTitle = 60

    enum Failure: LocalizedError {
        case empty, unwritable(String)
        var errorDescription: String? {
            switch self {
            case .empty: return "the message is empty"
            case .unwritable(let path): return "cannot append to \(path)"
            }
        }
    }

    /// Appends one message as one line and returns its id. The line is written with a single append, so a reader never
    /// sees half of it and two writers never interleave.
    @discardableResult
    static func append(text raw: String, title rawTitle: String? = nil, level: String? = nil, root: URL = defaultRoot,
                       now: Date = Date()) throws -> String {
        let text = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxText))
        guard !text.isEmpty else { throw Failure.empty }
        let title = String((rawTitle ?? "").split(whereSeparator: \.isNewline).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces).prefix(maxTitle))
        let stamp = ISO8601DateFormatter(); stamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let id = "dot-" + UUID().uuidString.lowercased()
        let object: [String: Any] = ["id": id, "time": stamp.string(from: now), "source": "dot", "kind": "message",
                                     "level": MacOpsLevel(level).name, "title": title, "text": text]
        var line = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]); line.append(0x0A)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let path = root.appendingPathComponent("events.jsonl").path
        let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o600)
        guard descriptor >= 0 else { throw Failure.unwritable(path) }
        defer { close(descriptor) }
        let written = line.withUnsafeBytes { write(descriptor, $0.baseAddress, $0.count) }
        guard written == line.count else { throw Failure.unwritable(path) }
        return id
    }

    /// What she says for new messages. She announces them in her own words; Dot's words are in the panel.
    static func line(for batch: [MacOpsEvent]) -> (text: String, level: MacOpsLevel) {
        let level = batch.map(\.level).max() ?? .info
        return (batch.count == 1 ? PetLines.dot[level.rawValue] : PetLines.dotBatch(batch.count, critical: level == .critical), level)
    }
}

/// What the Dot panel shows: the newest messages first. Plain values, so it can be checked without a window.
struct DotPanelModel {
    struct Message: Identifiable { let id: String; let time: String; let level: MacOpsLevel; let title: String; let text: String; let unread: Bool }
    static let shown = 30
    var messages = [Message](), total = 0, path = ""
    var unreadCount: Int { messages.filter(\.unread).count }

    init(events tail: [MacOpsEvent], unread: Set<String>, root: URL) {
        path = root.appendingPathComponent("events.jsonl").path
        total = tail.count
        messages = tail.suffix(DotPanelModel.shown).reversed().map {
            Message(id: $0.id, time: MacOpsFeed.hhmm($0.time), level: $0.level, title: $0.title, text: $0.text, unread: unread.contains($0.id))
        }
    }
}

struct DotPanelView: View {
    let model: DotPanelModel
    /// Off only for review images: the offscreen renderer draws nothing inside a ScrollView.
    var scrolls = true
    var body: some View {
        if scrolls { ScrollView { sections } } else { sections }
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if model.messages.isEmpty {
                box {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("还没有消息").font(.system(size: 13, weight: .semibold))
                        Text("Dot 的话存在云端，灵梦自己读不到。要 Dot 在这台 Mac 上把话写进下面这个文件，她才看得见。")
                            .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            ForEach(model.messages) { message in box { row(message) } }
            Text(model.path).font(.system(size: 10)).foregroundStyle(.tertiary).lineLimit(1).truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .center).padding(.top, 2)
        }
        .padding(.horizontal, 14).padding(.top, 34).padding(.bottom, 14)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Dot 的话").font(.system(size: 20, weight: .bold, design: .rounded))
                Text(model.total > model.messages.count ? "最近 \(model.messages.count) 条 · 共 \(model.total) 条" : "共 \(model.total) 条")
                    .font(.system(size: 11, design: .rounded)).monospacedDigit().foregroundStyle(.secondary)
            }
            Spacer()
            if model.unreadCount > 0 {
                Text("\(model.unreadCount) 条新的").font(.system(size: 11, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Color(nsColor: .systemBlue).opacity(0.18)))
                    .foregroundStyle(Color(nsColor: .systemBlue))
            }
        }
    }

    private func box<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
    }

    private func row(_ m: DotPanelModel.Message) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: m.level == .critical ? "xmark.octagon.fill" : (m.level == .warn ? "exclamationmark.triangle.fill" : "bubble.left.fill"))
                    .font(.system(size: 11))
                    .foregroundStyle(m.level == .critical ? Color(nsColor: .systemRed) : (m.level == .warn ? Color(nsColor: .systemOrange) : Color.secondary))
                Text(m.title.isEmpty ? "Dot" : m.title).font(.system(size: 13, weight: m.unread ? .semibold : .medium)).lineLimit(1)
                if m.unread { Circle().fill(Color(nsColor: .systemBlue)).frame(width: 6, height: 6) }
                Spacer(minLength: 4)
                Text(m.time).font(.system(size: 11, design: .rounded)).monospacedDigit().foregroundStyle(.tertiary)
            }
            Text(m.text).font(.system(size: 13)).lineSpacing(2).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Dot's messages use the same kind of window as the MacOps panel, in a window of their own.
extension MacOpsPanelController {
    static func forDot() -> MacOpsPanelController {
        let controller = MacOpsPanelController()
        controller.window.title = "Dot 的话 · 灵梦"
        controller.window.setContentSize(NSSize(width: 380, height: 460))
        return controller
    }
    func setDot(_ model: DotPanelModel) { hosting.rootView = AnyView(DotPanelView(model: model)) }
    func showDot(_ model: DotPanelModel, near pet: NSRect?) {
        setDot(model)
        if !window.isVisible, let pet, let screen = NSScreen.screens.first(where: { $0.frame.intersects(pet) }) ?? NSScreen.main {
            let area = screen.visibleFrame, size = window.frame.size
            var x = pet.minX - size.width - 12; if x < area.minX { x = pet.maxX + 12 }
            let y = min(max(pet.midY - size.height / 2, area.minY), area.maxY - size.height)
            window.setFrameOrigin(NSPoint(x: min(max(x, area.minX), area.maxX - size.width), y: y))
        }
        window.orderFrontRegardless()
    }
    func updateDot(_ model: DotPanelModel) { if window.isVisible { setDot(model) } }
    /// The panel drawn on a plain window background, for review images.
    @MainActor static func renderDot(_ model: DotPanelModel, dark: Bool, width: CGFloat = 380) -> NSBitmapImageRep? {
        let view = DotPanelView(model: model, scrolls: false)
            .frame(width: width)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.colorScheme, dark ? .dark : .light)
        let renderer = ImageRenderer(content: view); renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: image)
    }
}
