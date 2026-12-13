import AppKit
import SwiftUI

struct RequestTarget: Equatable {
    let link: MacOpsLink
    let title: String
}

/// The hook stores only the first 128 bits of SHA-256. Match local IDs in memory on demand.
/// The Claude CLI ID identifies the hook, but only a desktop local_ ID can open the conversation.
struct RequestDirectory {
    let home: URL
    private struct Thread: Decodable { let id: String; let thread_name: String? }
    private struct ClaudeSession: Decodable {
        let sessionId: String
        let cliSessionId, lastAssistantCliSessionId, title: String?
        let isArchived: Bool?
    }

    func resolve(_ requests: [WorkSession]) -> [String: RequestTarget] {
        let wanted = Set(requests.map(\.id))
        var matches = [String: RequestTarget](), ambiguous = Set<String>()
        func match(_ provider: String, _ observed: String?, _ desktop: String, _ title: String?) {
            guard let observed, !observed.isEmpty else { return }
            let key = provider + ":" + digest(Data(observed.utf8)).prefix(32)
            guard wanted.contains(key), let link = MacOpsLink(tool: provider, id: desktop) else { return }
            if let previous = matches[key], previous.link != link { ambiguous.insert(key); return }
            if title == nil && matches[key] != nil { return }
            let name = title?.split(whereSeparator: \.isWhitespace).joined(separator: " ") ?? ""
            matches[key] = RequestTarget(link: link, title: name.isEmpty ? "对话 · \(desktop.suffix(8))" : String(name.prefix(160)))
        }
        let decoder = JSONDecoder()
        if requests.contains(where: { $0.provider == "codex" }) {
            let root = home.appendingPathComponent(".codex")
            if let handle = try? FileHandle(forReadingFrom: root.appendingPathComponent("session_index.jsonl")) {
                defer { try? handle.close() }
                let limit: UInt64 = 4 * 1024 * 1024
                if let size = try? handle.seekToEnd(), (try? handle.seek(toOffset: size > limit ? size - limit : 0)) != nil,
                   let data = try? handle.read(upToCount: Int(limit)) {
                    // The last entry for an ID has its latest title.
                    for line in data.split(separator: 10) {
                        guard let thread = try? decoder.decode(Thread.self, from: line) else { continue }
                        match("codex", thread.id, thread.id, thread.thread_name)
                    }
                }
            }
            // A brand new thread may not have a title yet. Look only at filenames, never transcript contents.
            if requests.contains(where: { $0.provider == "codex" && matches[$0.id] == nil }) {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "yyyy/MM/dd"
                for day in [Date(), Date().addingTimeInterval(-86400)] {
                    let dir = root.appendingPathComponent("sessions/" + formatter.string(from: day))
                    for file in (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [] {
                        guard file.hasPrefix("rollout-"), file.hasSuffix(".jsonl") else { continue }
                        let id = String(file.dropLast(6).suffix(36))
                        guard UUID(uuidString: id) != nil else { continue }
                        match("codex", id, id, nil)
                    }
                }
            }
        }
        if requests.contains(where: { $0.provider == "claude" }) {
            let root = home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")
            let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
            if let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles) {
                for case let url as URL in files {
                    guard url.lastPathComponent.hasPrefix("local_"), url.pathExtension == "json",
                          let attrs = try? url.resourceValues(forKeys: keys), attrs.isRegularFile == true,
                          attrs.isSymbolicLink != true, let size = attrs.fileSize, size <= 1024 * 1024,
                          let data = try? Data(contentsOf: url),
                          let session = try? decoder.decode(ClaudeSession.self, from: data),
                          session.isArchived != true, session.sessionId == url.deletingPathExtension().lastPathComponent
                    else { continue }
                    for id in Set([session.cliSessionId, session.lastAssistantCliSessionId, session.sessionId]) {
                        match("claude", id, session.sessionId, session.title)
                    }
                }
            }
        }
        for key in ambiguous { matches.removeValue(forKey: key) }
        return matches
    }
}

struct RequestPanelView: View {
    let requests: [WorkSession]
    let targets: [String: RequestTarget]
    var loading = false
    var failed: String?
    var scrolls = true
    var refresh: () -> Void = {}
    var open: (WorkSession, MacOpsLink) -> Void = { _, _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("输入或审批请求").font(.system(size: 18, weight: .bold, design: .rounded))
                Text("\(requests.count)").font(.system(size: 12, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                Spacer()
                Button(action: refresh) { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.plain).foregroundStyle(.secondary).disabled(loading).help("重新查找对话").accessibilityLabel("重新查找对话")
            }
            if scrolls { ScrollView { rows } } else { rows }
        }
        .padding(.horizontal, 16).padding(.top, scrolls ? 4 : 34).padding(.bottom, 12)
    }

    private var rows: some View {
        VStack(spacing: 8) {
            ForEach(requests) { request in
                let target = targets[request.id]
                let app = request.provider == "codex" ? "Codex" : "Claude Code"
                Linked(link: target?.link, open: { open(request, $0) }) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Text(app).fontWeight(.semibold)
                                .foregroundStyle(request.provider == "codex" ? Color.accentColor : Color(nsColor: .systemOrange))
                            Text(Date(timeIntervalSince1970: request.updated_at), style: .time)
                                .monospacedDigit().foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            if failed == request.id {
                                Text("打开失败，点此重试").foregroundStyle(.red)
                            } else if target != nil {
                                Text("打开对话").foregroundStyle(.secondary)
                            }
                        }.font(.system(size: 12))
                        Text(target?.title ?? (loading ? "正在查找对话…" : "未找到对应的桌面对话，可刷新重试"))
                            .font(.system(size: 14, weight: .medium)).lineLimit(1)
                            .foregroundStyle(target == nil ? Color.secondary : Color.primary)
                            .help(target?.title ?? "")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 12).frame(height: 64)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.055)))
            }
        }
    }
}

/// Reads run off the UI thread. A response must still belong to the same visible list.
final class RequestPanel: NSObject, NSWindowDelegate {
    let panel = MacOpsPanelController()
    let directory: RequestDirectory
    var onOpen: ((WorkSession, MacOpsLink) -> Bool)?
    private let queue = DispatchQueue(label: "reimu.request-directory", qos: .userInitiated)
    private var revision = 0
    private(set) var requests = [WorkSession]()
    private(set) var targets = [String: RequestTarget]()
    private(set) var failed: String?
    private(set) var loading = false

    init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        directory = RequestDirectory(home: home)
        super.init()
        panel.window.title = "输入或审批请求 · 灵梦"
        panel.window.minSize = NSSize(width: 340, height: 150)
        // Use the system title bar above the content. Only offscreen previews need to reserve its space.
        panel.window.styleMask.remove(.fullSizeContentView)
        panel.window.delegate = self
    }
    var isOpen: Bool { panel.isOpen }
    func show(_ pending: [WorkSession], near pet: NSRect?) {
        guard !pending.isEmpty else { close(); return }
        requests = pending
        if !isOpen {
            panel.window.setContentSize(NSSize(width: 380, height: 50 + 72 * min(5, pending.count)))
        }
        refresh()
        panel.showNear(pet)
    }
    func close() { panel.window.close() }
    func windowWillClose(_ notification: Notification) {
        revision += 1
        requests = []; targets = [:]; failed = nil; loading = false
        panel.hosting.rootView = AnyView(EmptyView())
    }
    private func refresh() {
        revision += 1
        let ticket = revision, pending = requests
        failed = nil; loading = true; targets = [:]; draw()
        queue.async { [directory, weak self] in
            let matches = directory.resolve(pending)
            RunLoop.main.perform(inModes: [.common]) { [weak self] in
                guard let self, self.revision == ticket, self.isOpen else { return }
                self.targets = matches; self.loading = false; self.draw()
            }
        }
    }
    func open(_ request: WorkSession, _ link: MacOpsLink) {
        guard isOpen, requests.contains(request), targets[request.id]?.link == link else { return }
        if onOpen?(request, link) == true { close() }
        else if requests.contains(request) { failed = request.id; draw() }
    }
    private func draw() {
        panel.hosting.rootView = AnyView(RequestPanelView(requests: requests, targets: targets, loading: loading,
            failed: failed, refresh: { [weak self] in self?.refresh() }, open: { [weak self] in self?.open($0, $1) }))
    }
}

extension PetApp {
    /// Native self-test, with a disposable directory and a URL sink. Never send test IDs to other apps.
    func testPendingRequests() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let codex = tmp.appendingPathComponent(".codex")
        let claude = tmp.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions/a/b")
        let snapshot = tmp.appendingPathComponent("snapshot.json")
        let oldStatus = workStatus, oldOpen = openRequestURL
        defer {
            requestPanel?.close(); requestPanel = nil; openRequestURL = oldOpen
            workStatus = oldStatus; statusBubble.update(workStatus)
            try? FileManager.default.removeItem(at: tmp)
        }
        try FileManager.default.createDirectory(at: codex, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: claude, withIntermediateDirectories: true)
        let index = """
        {"id":"thread-1","thread_name":"旧标题"}
        not json
        {"id":"thread-1","thread_name":"整理项目文档"}
        {"id":"../settings","thread_name":"无效"}
        """
        try Data(index.utf8).write(to: codex.appendingPathComponent("session_index.jsonl"))
        func writeClaude(_ id: String) throws {
            let data = try JSONSerialization.data(withJSONObject: ["cliSessionId":"cli-1", "sessionId":id,
                "lastAssistantCliSessionId":"cli-2", "title":"检查构建结果"])
            try data.write(to: claude.appendingPathComponent(id + ".json"))
        }
        try writeClaude("local_test-1")
        let time = Date().timeIntervalSince1970
        func entry(_ provider: String, _ id: String, _ age: Double, _ state: String = "needs_input") -> [String: Any] {
            ["provider":provider, "session":String(digest(Data(id.utf8)).prefix(32)), "state":state, "updated_at":time-age]
        }
        let sessions = [entry("claude","cli-2",120), entry("codex","thread-1",0), entry("codex","thread-2",601),
                        entry("claude","cli-3",0,"working"), entry("claude","cli-4",0,"round_ended")]
        try JSONSerialization.data(withJSONObject:["schema_version":1,"stale_seconds":600,"sessions":sessions]).write(to:snapshot)
        workStatus = WorkStatus.load(snapshot, now: time)
        try require(workStatus.pending.map(\.provider) == ["codex","claude"] && workStatus.active == 1 &&
                    workStatus.unknown == 1 && WorkStatus.load(snapshot, now:time+601).pending.isEmpty, "过期待处理会话未过滤")
        let first = workStatus.pending[0], second = workStatus.pending[1]
        let controller = RequestPanel(home: tmp)
        requestPanel = controller
        var opened = [String](), success = false
        openRequestURL = { opened.append($0.absoluteString); return success }
        let notice = MacOpsEvent(id:"notice",time:"",kind:"quota",level:.warn,title:"",text:"")
        macopsUnread = [notice]; macopsAlertedAt = now
        clicked()
        try require(controller.isOpen && !macopsPanel.isOpen && macopsUnread == [notice] && opened.isEmpty,
                    "单击应先显示列表并保留其他提醒")
        macopsUnread = []; macopsAlertedAt = -.infinity
        func waitForLookup() throws {
            let until = Date().addingTimeInterval(3)
            while controller.loading && Date() < until { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
            try require(!controller.loading, "查找对话超时")
        }
        try waitForLookup()
        guard let a = controller.targets[first.id], let b = controller.targets[second.id] else {
            throw AssetFailure(message: "未能匹配两种来源的对话")
        }
        try require(a.title == "整理项目文档" && b.link.id == "local_test-1", "对话标题或桌面 ID 不正确")
        if let path = option("--qa-report") {
            try MainActor.assumeIsolated {
                for dark in [false, true] {
                    let view = RequestPanelView(requests: controller.requests, targets: controller.targets, scrolls: false)
                        .frame(width: 380).background(Color(nsColor: .windowBackgroundColor))
                        .environment(\.colorScheme, dark ? .dark : .light)
                    let renderer = ImageRenderer(content: view); renderer.scale = 2
                    guard let image = renderer.cgImage else { throw AssetFailure(message: "请求面板渲染失败") }
                    let file = URL(fileURLWithPath: path).deletingLastPathComponent()
                        .appendingPathComponent(dark ? "native-requests-dark.png" : "native-requests.png")
                    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: file)
                }
            }
        }
        controller.open(first, b.link)
        try require(opened.isEmpty, "不允许交叉打开另一个会话")
        controller.open(second, b.link)
        try require(controller.isOpen && controller.failed == second.id &&
                    opened == ["claude://code/continue?session=local_test-1"], "打开失败后面板应留在原处")
        success = true
        controller.open(first, a.link)
        try require(!controller.isOpen && opened.last == "codex://threads/thread-1", "打开对话后面板未收起")
        workStatus.pending = [second]; statusBubble.update(workStatus); statusBubble.card.performClick(nil)
        try waitForLookup()
        try require(controller.isOpen && controller.requests == [second] && controller.targets.count == 1, "状态框不能打开单条请求")
        workStatus.pending = []
        controller.open(second, b.link)
        try require(opened.count == 2, "已处理的请求仍然跳转")
        workStatus.pending = [second]; applyWorkState(WorkStatus(state:"idle"))
        try require(!controller.isOpen && !statusBubble.card.isEnabled, "请求消失时面板未关闭")
        try writeClaude("local_test-2")
        let bad = WorkSession(provider:"codex",session:String(digest(Data("../settings".utf8)).prefix(32)),state:"needs_input",updated_at:time)
        try require(controller.directory.resolve([second, bad]).isEmpty, "重复映射或非法 ID 必须不可点")
    }
}
