import Foundation

@main
enum ChatActivityStatus {
    static func main() {
        let home = URL(string: "chrome://doubao-chat/chat")!
        let desktop = URL(string: "chrome://doubao-chat/chat/123")!
        let web = URL(string: "https://www.doubao.com/chat/456")!
        precondition(ChatActivityReader.isChatURL(home, browser: false))
        precondition(ChatActivityReader.isChatURL(desktop, browser: false))
        precondition(ChatActivityReader.isChatURL(web, browser: true))
        for rejected in ["https://www.doubao.com/settings", "https://www.doubao.com.example/chat",
                         "http://www.doubao.com/chat", "chrome://doubao-chat/chat", "https://www.doubao.com/chatbot"] {
            precondition(!ChatActivityReader.isChatURL(URL(string: rejected)!, browser: true))
        }

        let reader = ChatActivityReader()
        let start = Date(timeIntervalSince1970: 100)
        func update(_ url: URL, _ fingerprint: Int, at seconds: TimeInterval, replying: Bool = false) -> AgentStatus {
            reader.update(.chat(.init(conversation: url, fingerprint: fingerprint, isReplying: replying)),
                          now: start.addingTimeInterval(seconds))
        }
        let initial = update(home, 0, at: 0)
        precondition(initial.state == .idle && initial.sessionID == "desktop-chat")
        precondition(update(desktop, 2, at: 1, replying: true).state == .working)
        let desktopStarted = reader.historyUpdate!
        precondition(desktopStarted.ended == false && desktopStarted.web == false)
        precondition(update(desktop, 2, at: 10, replying: true).state == .working && reader.historyUpdate == nil)
        precondition(update(desktop, 3, at: 11).state == .idle && reader.historyUpdate == nil)
        _ = update(desktop, 3, at: 13)
        let desktopEnded = reader.historyUpdate!
        precondition(desktopEnded.ended == true && desktopEnded.id == desktopStarted.id)

        precondition(update(web, 3, at: 14).state == .idle)
        precondition(update(web, 4, at: 15).state == .working)
        let webStarted = reader.historyUpdate!
        precondition(webStarted.web && webStarted.ended == false)
        precondition(update(web, 4, at: 21).state == .idle && reader.historyUpdate == nil)
        precondition(update(web, 5, at: 23).state == .working && reader.historyUpdate == nil)
        precondition(reader.update(.notForeground, now: start.addingTimeInterval(24)).state == .offline)
        precondition(reader.historyUpdate == nil && update(web, 6, at: 25).state == .idle)
        precondition(update(web, 7, at: 26).state == .working && reader.historyUpdate == nil)

        var history = ActivityHistory(startedAt: start)
        precondition(history.update([desktopStarted.activity, webStarted.activity], now: start.addingTimeInterval(25)).isEmpty)
        precondition(history.update([desktopEnded.activity], now: start.addingTimeInterval(26)).isEmpty)
        let saved = try! JSONDecoder().decode([DoubaoReply].self, from: JSONEncoder().encode(history.savedDoubaoReplies))
        let restored = ActivityHistory(startedAt: start.addingTimeInterval(27), savedDoubaoReplies: saved)
        precondition(restored.recent.count == 2 && restored.recent.first?.status.doubaoReply?.ended == false)
        precondition(restored.recent.last?.status.doubaoReply?.ended == true)
        precondition(ActivityHistory(startedAt: start.addingTimeInterval(1900), savedDoubaoReplies: saved).recent.isEmpty)
        precondition(ActivityHistory(startedAt: start.addingTimeInterval(27),
                                     clearedAt: start.addingTimeInterval(26), savedDoubaoReplies: saved).recent.isEmpty)
        precondition(reader.update(.chat(.init(conversation: web, fingerprint: 8)),
            now: start.addingTimeInterval(30), after: start.addingTimeInterval(28)).state == .working)
        precondition(reader.historyUpdate?.id != webStarted.id)

        let deepSeekHome = URL(string: "https://chat.deepseek.com/")!
        let deepSeekChat = URL(string: "https://chat.deepseek.com/a/chat/s/123")!
        for url in [deepSeekHome, deepSeekChat] {
            precondition(ChatActivityReader.isChatURL(url, browser: true, provider: .deepSeekWeb))
            precondition(!ChatActivityReader.isChatURL(url, browser: false, provider: .deepSeekWeb))
            precondition(!ChatActivityReader.isChatURL(url, browser: true))
        }
        for rejected in ["https://chat.deepseek.com/sign_in", "https://chat.deepseek.com/a/chat/s",
                         "https://chat.deepseek.com/a/chat/s/abc/extra", "https://chat.deepseek.com.example/",
                         "http://chat.deepseek.com/", web.absoluteString] {
            precondition(!ChatActivityReader.isChatURL(URL(string: rejected)!, browser: true, provider: .deepSeekWeb))
        }
        let deepSeek = ChatActivityReader(provider: .deepSeekWeb)
        let original = ChatActivityReader.ChatSample(conversation: deepSeekChat, fingerprint: 1)
        let changed = ChatActivityReader.ChatSample(conversation: deepSeekChat, fingerprint: 2)
        precondition(deepSeek.update(.chat(original), now: start).state == .idle)
        precondition(deepSeek.update(.chat(changed), now: start.addingTimeInterval(1)).state == .working)
        precondition(deepSeek.update(.chat(changed), now: start.addingTimeInterval(9)).state == .idle)
        for (provider, allowed, rejected) in [
            (ChatActivityReader.Provider.chatGPTWeb,
             ["https://chatgpt.com/", "https://chatgpt.com/c/123", "https://chatgpt.com/g/project/c/123"],
             ["https://chatgpt.com/auth/login", "https://chatgpt.com/share/123", "https://chatgpt.com.example/c/123"]),
            (ChatActivityReader.Provider.geminiWeb,
             ["https://gemini.google.com/app", "https://gemini.google.com/app/123", "https://gemini.google.com/u/0/app/123"],
             ["https://gemini.google.com/share/123", "https://gemini.google.com/u/no/app", "https://gemini.google.com.example/app"])
        ] {
            for value in allowed {
                let url = URL(string: value)!
                precondition(ChatActivityReader.isChatURL(url, browser: true, provider: provider))
                precondition(!ChatActivityReader.isChatURL(url, browser: false, provider: provider))
            }
            for value in rejected {
                precondition(!ChatActivityReader.isChatURL(URL(string: value)!, browser: true, provider: provider))
            }
            let browserReader = ChatActivityReader(provider: provider)
            let url = URL(string: allowed[1])!
            precondition(browserReader.update(.chat(.init(conversation: url, fingerprint: 1)), now: start).state == .idle)
            precondition(browserReader.update(.chat(.init(conversation: url, fingerprint: 2, isReplying: true)),
                                              now: start.addingTimeInterval(1)).state == .working)
            let afterControl = browserReader.update(.chat(.init(conversation: url, fingerprint: 2)),
                                                     now: start.addingTimeInterval(2))
            precondition(afterControl.state == (provider == .geminiWeb ? .working : .idle))
        }
        let gemini = ChatActivityReader(provider: .geminiWeb)
        let geminiHome = URL(string: "https://gemini.google.com/app")!
        let geminiChat = URL(string: "https://gemini.google.com/app/123")!
        _ = gemini.update(.chat(.init(conversation: geminiHome, fingerprint: 1, isReplying: true)), now: start)
        precondition(gemini.update(.chat(.init(conversation: geminiChat, fingerprint: 1)),
                                   now: start.addingTimeInterval(1)).state == .working)
        precondition(gemini.update(.chat(.init(conversation: geminiChat, fingerprint: 1)),
                                   now: start.addingTimeInterval(8)).state == .idle)
        precondition(ChatActivityReader.Provider.chatGPTWeb.matchesComposer(identifier: nil, labels: ["询问 ChatGPT"]))
        precondition(ChatActivityReader.Provider.geminiWeb.matchesComposer(identifier: nil, labels: ["为 Gemini 输入提示"]))
        precondition(!ChatActivityReader.Provider.geminiWeb.matchesComposer(identifier: nil, labels: ["搜索"]))
        precondition(Prefs.standardLinkedPlatforms.isDisjoint(with: [.doubao, .deepSeekWeb, .chatGPTWeb, .geminiWeb]))
        print("Doubao completion evidence, paused and unfocused activity, no duplicate history, restore, and cutoff passed.")
    }
}
