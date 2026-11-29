import AppKit
import ApplicationServices

/// Observes the visible chat through macOS Accessibility. Chat text is only
/// used to compute an in-memory fingerprint and is never shown or written.
final class ChatActivityReader {
    enum Provider {
        case doubao, deepSeekWeb, chatGPTWeb, geminiWeb

        var displayName: String {
            switch self {
            case .doubao: return "豆包"
            case .deepSeekWeb: return "DeepSeek 网页"
            case .chatGPTWeb: return "ChatGPT 网页"
            case .geminiWeb: return "Gemini 网页"
            }
        }

        var site: String {
            switch self {
            case .doubao: return "豆包客户端或 doubao.com"
            case .deepSeekWeb: return "chat.deepseek.com"
            case .chatGPTWeb: return "chatgpt.com"
            case .geminiWeb: return "gemini.google.com"
            }
        }

        var foregroundMessage: String {
            self == .doubao ? "请切回豆包客户端或网页对话" : "请在前台打开\(displayName)对话"
        }

        func matchesComposer(identifier: String?, labels: [String]) -> Bool {
            switch self {
            case .doubao: return false
            case .deepSeekWeb:
                return identifier == "chat-input" || labels.contains { $0.localizedCaseInsensitiveContains("DeepSeek") }
            case .chatGPTWeb:
                return identifier == "prompt-textarea" || labels.contains {
                    ["询问 ChatGPT", "询问任何问题", "问任何问题", "Ask ChatGPT", "Ask anything", "Message ChatGPT"].contains($0)
                }
            case .geminiWeb:
                return labels.contains {
                    ["为 Gemini 输入提示", "输入提示", "Enter a prompt for Gemini", "Ask Gemini", "Enter a prompt here"].contains($0)
                }
            }
        }
    }

    private let provider: Provider

    init(provider: Provider = .doubao) {
        self.provider = provider
    }

    struct ChatSample: Equatable {
        let conversation: URL
        let fingerprint: Int
        var isReplying = false

        var sessionID: String { conversation.scheme == "https" ? "web-chat" : "desktop-chat" }
        var sessionTitle: String { conversation.scheme == "https" ? "网页对话" : "客户端对话" }
    }

    enum Observation {
        case closed, notForeground, permissionNeeded, chatUnavailable
        case chat(ChatSample)
    }

    private var lastSample: ChatSample?
    private var lastChange: Date?
    private var streaming = false
    private var doubaoReplies: [URL: DoubaoReply] = [:]
    private var stopMissingSince: Date?
    private(set) var historyUpdate: DoubaoReply?
    private var quietInterval: TimeInterval { provider == .doubao ? 5 : 7 }
    static let permissionMessage = "请在系统设置中授权辅助功能"

    @discardableResult
    static func requestAccessibility() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    func refresh(after cutoff: Date?, now: Date = Date()) -> [AgentStatus] {
        let status = update(observe(), now: now, after: cutoff)
        return [status] + (historyUpdate.map { [$0.activity.status] } ?? [])
    }

    func update(_ observation: Observation, now: Date, after cutoff: Date? = nil) -> AgentStatus {
        historyUpdate = nil
        guard case let .chat(sample) = observation else {
            lastSample = nil
            lastChange = nil
            streaming = false
            stopMissingSince = nil
            switch observation {
            case .closed:
                return AgentStatus(connectionMessage: "请打开豆包客户端")
            case .permissionNeeded:
                return AgentStatus(connectionMessage: Self.permissionMessage)
            case .notForeground:
                return AgentStatus(connectionMessage: provider.foregroundMessage)
            default:
                return AgentStatus(connectionMessage: provider.foregroundMessage)
            }
        }

        defer { lastSample = sample }
        let previous = lastSample.flatMap { prior -> ChatSample? in
            if prior.conversation == sample.conversation { return prior }
            // Gemini can create the conversation URL before the first reply finishes.
            let home = prior.conversation.pathComponents
            let conversation = sample.conversation.pathComponents
            let homeSegment = provider == .doubao ? "chat" : "app"
            if (provider == .geminiWeb || provider == .doubao) && streaming &&
                prior.conversation.host == sample.conversation.host && prior.conversation.scheme == sample.conversation.scheme &&
                home.last == homeSegment && conversation.count == home.count + 1 && conversation.starts(with: home) {
                if let active = doubaoReplies.removeValue(forKey: prior.conversation) {
                    doubaoReplies[sample.conversation] = active
                }
                return prior
            }
            return nil
        }
        if previous == nil {
            lastChange = nil
            streaming = false
            stopMissingSince = nil
        }
        let changed = previous.map { sample.fingerprint != $0.fingerprint } ?? false
        if provider == .doubao {
            updateDoubaoHistory(sample, previous: previous, changed: changed, now: now, after: cutoff)
        }
        let completed = streaming && !sample.isReplying && (
            (provider != .geminiWeb && previous?.isReplying == true) ||
            (!changed && lastChange.map { now.timeIntervalSince($0) >= quietInterval } == true)
        )
        var status = AgentStatus(state: .idle, sessionID: sample.sessionID, sessionTitle: sample.sessionTitle)
        if completed {
            lastChange = nil
            streaming = false
        } else if sample.isReplying || changed {
            if previous?.isReplying != true || changed { lastChange = now }
            streaming = true
        }
        if streaming, let lastChange {
            status.state = .working
            status.toolDetail = "正在回话"
            status.lastActivity = lastChange
        }
        return status
    }

    private func updateDoubaoHistory(_ sample: ChatSample, previous: ChatSample?, changed: Bool,
                                     now: Date, after cutoff: Date?) {
        let ageLimit = max(cutoff ?? .distantPast, now.addingTimeInterval(-1800))
        doubaoReplies = doubaoReplies.filter { $0.value.activityAt > ageLimit }
        let url = sample.conversation
        if sample.isReplying {
            stopMissingSince = nil
        } else if previous?.isReplying == true || (stopMissingSince != nil && changed) {
            stopMissingSince = now
        }
        if sample.isReplying || changed {
            let current = doubaoReplies[url]
            // Without a generation control we cannot distinguish multiple rounds in the same conversation.
            if current == nil || (current?.ended == true && sample.isReplying) {
                let record = DoubaoReply(activityAt: now, web: url.scheme == "https", id: UUID(), ended: false)
                doubaoReplies[url] = record
                historyUpdate = record
            }
        }
        if let since = stopMissingSince, !sample.isReplying, !changed, now.timeIntervalSince(since) >= 2,
           var record = doubaoReplies[url], record.ended != true {
            record.ended = true
            doubaoReplies[url] = record
            historyUpdate = record
            stopMissingSince = nil
        }
        if doubaoReplies.count > 32, let oldest = doubaoReplies.min(by: { $0.value.activityAt < $1.value.activityAt }) {
            doubaoReplies.removeValue(forKey: oldest.key)
        }
    }

    private static let browserIDs: Set<String> = [
        "com.google.Chrome", "com.microsoft.edgemac", "com.apple.Safari", "org.mozilla.firefox",
    ]

    static func isChatURL(_ url: URL, browser: Bool, provider: Provider = .doubao) -> Bool {
        var path = Array(url.pathComponents.dropFirst())
        if provider == .doubao {
            guard path.first == "chat" else { return false }
            if browser { return url.scheme == "https" && ["www.doubao.com", "doubao.com"].contains(url.host ?? "") }
            return url.scheme == "chrome" && url.host == "doubao-chat"
        }
        guard browser, url.scheme == "https", url.host == provider.site else { return false }
        switch provider {
        case .doubao: return false
        case .deepSeekWeb:
            return path.isEmpty || (path.count == 4 && path.prefix(3).elementsEqual(["a", "chat", "s"]))
        case .chatGPTWeb:
            if path.count >= 2 && path.first == "g" { path.removeFirst(2) }
            return path.isEmpty || (path.count == 2 && path.first == "c")
        case .geminiWeb:
            if path.count >= 3 && path.first == "u" && Int(path[1]) != nil { path.removeFirst(2) }
            return (1...2).contains(path.count) && path.first == "app"
        }
    }

    private func observe() -> Observation {
        guard AXIsProcessTrusted() else { return .permissionNeeded }
        let desktopID = "com.bot.pc.doubao"
        guard let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier else { return .notForeground }
        let browser = Self.browserIDs.contains(id)
        guard id == desktopID || browser else {
            if provider != .doubao { return .notForeground }
            return NSRunningApplication.runningApplications(withBundleIdentifier: desktopID).isEmpty ? .closed : .notForeground
        }

        guard provider == .doubao || browser else { return .notForeground }
        let application = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(application, 0.25)
        let focusedWindow: AXUIElement? = attribute(application, kAXFocusedWindowAttribute)
        guard let window = focusedWindow ?? attribute(application, kAXMainWindowAttribute),
              attribute(window, kAXMinimizedAttribute) != true else { return .chatUnavailable }

        guard let page = find(in: window, limit: 180, where: {
            guard role($0) == "AXWebArea", let url: URL = attribute($0, kAXURLAttribute) else { return false }
            return Self.isChatURL(url, browser: browser, provider: provider)
        }),
              let url: URL = attribute(page, kAXURLAttribute),
              Self.isChatURL(url, browser: browser, provider: provider) else { return .chatUnavailable }
        let editor: AXUIElement
        switch provider {
        case .doubao:
            guard let doubaoEditor = find(in: page, limit: 500, where: isChatEditor) else { return .chatUnavailable }
            editor = doubaoEditor
        case .deepSeekWeb, .chatGPTWeb, .geminiWeb:
            guard find(in: page, limit: 1000, where: isWebComposer) != nil else { return .chatUnavailable }
            editor = page
        }
        let replying = find(in: editor, limit: provider == .doubao ? 400 : 1000, where: isReplyControl) != nil
        let fingerprint = transcriptFingerprint(editor)
        let currentURL: URL? = attribute(page, kAXURLAttribute)
        guard app.isActive, currentURL == url else { return .notForeground }
        return .chat(ChatSample(conversation: url, fingerprint: fingerprint, isReplying: replying))
    }

    private func isChatEditor(_ element: AXUIElement) -> Bool {
        guard role(element) == kAXGroupRole else { return false }
        let description: String? = attribute(element, kAXDescriptionAttribute)
        let title: String? = attribute(element, kAXTitleAttribute)
        return description == "doc_editor" || title == "doc_editor"
            || attribute(element, kAXIdentifierAttribute) == "doc_editor"
    }

    private func isWebComposer(_ element: AXUIElement) -> Bool {
        guard let role = role(element), role == kAXTextAreaRole || role == kAXTextFieldRole else { return false }
        let identifier: String? = attribute(element, kAXIdentifierAttribute)
        let labels = [kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute].compactMap {
            (attribute(element, $0) as String?)?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return provider.matchesComposer(identifier: identifier, labels: labels)
    }

    private func isReplyControl(_ element: AXUIElement) -> Bool {
        guard role(element) == kAXButtonRole else { return false }
        let labels = ["停止", "停止生成", "停止回答", "停止回复", "停止回答内容", "Stop", "Stop generating",
                      "Stop response", "Stop streaming", "Stop generating response"]
        return [kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute].contains { name in
            guard let label: String = attribute(element, name) else { return false }
            return labels.contains(label)
        }
    }

    private func transcriptFingerprint(_ editor: AXUIElement) -> Int {
        var pending = [editor]
        var remaining = 300
        var count = 0
        var hash = Hasher()
        while remaining > 0, count < 40, let element = pending.popLast() {
            remaining -= 1
            switch role(element) {
            case kAXStaticTextRole:
                if let text: String = attribute(element, kAXValueAttribute) {
                    hash.combine(text)
                    count += 1
                }
            case kAXTextAreaRole, kAXTextFieldRole, kAXButtonRole, "AXLink", "AXLandmarkNavigation":
                break
            default:
                pending.append(contentsOf: children(element).suffix(40))
            }
        }
        return hash.finalize()
    }

    private func find(in root: AXUIElement, limit: Int, where matches: (AXUIElement) -> Bool) -> AXUIElement? {
        var pending = [root]
        var index = 0
        while index < pending.count, index < limit {
            let element = pending[index]
            index += 1
            if matches(element) { return element }
            let available = limit - pending.count
            if available > 0 { pending.append(contentsOf: children(element).prefix(available)) }
        }
        return nil
    }

    private func role(_ element: AXUIElement) -> String? { attribute(element, kAXRoleAttribute) }

    private func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(element, kAXChildrenAttribute) ?? []
    }

    private func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }
}
