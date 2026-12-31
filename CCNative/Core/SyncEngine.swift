import Foundation
import UIKit

extension Notification.Name {
    static let ccMessagesChanged = Notification.Name("cc.messagesChanged")
    static let ccOpenConversation = Notification.Name("cc.openConversation")
    static let ccAuthChanged = Notification.Name("cc.authChanged")
    static let ccSquareChanged = Notification.Name("cc.squareChanged")
}

/// 数据中枢：本地库当「事实来源」，网络只做增量。
/// 打开 App 的第一屏（会话列表、聊天记录）全部来自 SQLite，不走网络，所以没有白屏和转圈。
@MainActor
final class SyncEngine: ObservableObject {
    static let shared = SyncEngine()

    @Published private(set) var me: CCUser?
    @Published private(set) var conversations: [ConvRow] = []
    /// 已读回执：convId → [uid: 已读到的消息时间]。对应网页版 conv.reads
    @Published private(set) var readsMap: [String: [String: Int]] = [:]
    @Published private(set) var friends: [CCUser] = []
    /// 正在输入：convId -> (昵称, 到期时间)
    @Published var typing: [String: (name: String, until: Date)] = [:]
    @Published private(set) var connected = false
    @Published private(set) var syncing = false
    @Published private(set) var requestCount = 0
    @Published var openConvId: String?
    @Published var toast: String?

    var isLoggedIn: Bool { CCAPI.token != nil }
    var unreadTotal: Int { conversations.reduce(0) { $0 + $1.unread } }
    var myId: String { me?.id ?? "" }

    private var streamTask: Task<Void, Never>?
    private var booted = false

    // MARK: - 启动

    func boot() {
        #if targetEnvironment(simulator)
        // 截图二进制：只读本地演示库，一个网络请求都不发（假 token 会被服务端 401，导致顶部弹「登录已失效」）
        if CCSimSeed.enabled {
            booted = true
            CCSimSeed.installIfNeeded()
            LocalDB.shared.open()
            readsMap = CCSimSeed.seedReads
            if let json = LocalDB.shared.meta("me"), let data = json.data(using: .utf8),
               let u = try? JSONDecoder().decode(CCUser.self, from: data) {
                me = u
                LocalDB.shared.setMyId(u.id)
            }
            reloadLocal()
            return
        }
        #endif
        guard !booted else { return }
        booted = true
        LocalDB.shared.open()
        if let json = LocalDB.shared.meta("me"), let data = json.data(using: .utf8),
           let u = try? JSONDecoder().decode(CCUser.self, from: data) {
            me = u
            LocalDB.shared.setMyId(u.id)
        }
        reloadLocal()
        if isLoggedIn {
            refreshIfNeeded()
            startRealtime()
        }
    }

    func reloadLocal() {
        conversations = LocalDB.shared.conversations()
        friends = LocalDB.shared.friends()
    }

    private func saveMe() {
        if let id = me?.id { LocalDB.shared.setMyId(id) }
        guard let me, let data = try? JSONEncoder().encode(me), let s = String(data: data, encoding: .utf8) else { return }
        LocalDB.shared.setMeta("me", s)
    }

    // MARK: - 登录 / 退出

    func login(account: String, password: String) async throws {
        let r = try await CCAPI.shared.login(account: account, password: password)
        CCAPI.token = r.token
        me = r.user
        saveMe()
        try await bootstrap()
        startRealtime()
        PushManager.shared.onLoginSuccess()
        NotificationCenter.default.post(name: .ccAuthChanged, object: nil)
    }

    func logout() {
        streamTask?.cancel()
        streamTask = nil
        connected = false
        if let t = PushManager.shared.deviceToken {
            Task { try? await CCAPI.shared.unregisterPush(token: t) }
        }
        CCAPI.token = nil
        LocalDB.shared.wipeAccountData()
        me = nil
        conversations = []
        friends = []
        openConvId = nil
        NotificationCenter.default.post(name: .ccAuthChanged, object: nil)
    }

    // MARK: - 全量 / 增量

    func bootstrap() async throws {
        syncing = true
        defer { syncing = false }
        let b = try await CCAPI.shared.bootstrap()
        me = b.user
        saveMe()
        LocalDB.shared.saveFriends(b.friends)
        LocalDB.shared.saveConversations(b.conversations)
        var rm: [String: [String: Int]] = [:]
        for c in b.conversations { if let r = c.reads, !r.isEmpty { rm[c.convId] = r } }
        readsMap = rm
        requestCount = b.requestCount ?? 0
        LocalDB.shared.lastSyncAt = b.serverTime ?? Int(Date().timeMillis)
        reloadLocal()
    }

    func refreshIfNeeded() {
        #if targetEnvironment(simulator)
        if CCSimSeed.enabled { return }
        #endif
        guard isLoggedIn else { return }
        Task {
            do {
                try await bootstrap()
            } catch {
                toast = error.localizedDescription
            }
            await deltaSync()
        }
    }

    func deltaSync() async {
        #if targetEnvironment(simulator)
        if CCSimSeed.enabled { return }
        #endif
        guard isLoggedIn, !syncing else { return }
        syncing = true
        defer { syncing = false }
        let since = LocalDB.shared.lastSyncAt
        do {
            let r = try await CCAPI.shared.sync(since: since, convId: openConvId)
            LocalDB.shared.saveConversations(r.conversations)
            for c in r.conversations where (c.reads?.isEmpty == false) {
                readsMap[c.convId] = c.reads
            }
            if let msgs = r.msgs, !msgs.isEmpty {
                LocalDB.shared.saveMessages(msgs)
                for m in msgs where m.convId != openConvId {
                    LocalDB.shared.touchConversation(convId: m.convId, preview: m.preview, type: m.type, at: m.createdAt)
                    if (m.mentions ?? []).contains(myId), !myId.isEmpty {
                        LocalDB.shared.setAtMe(convId: m.convId, by: m.fromName ?? "有人")
                    }
                }
            }
            if let now = r.now { LocalDB.shared.lastSyncAt = now }
            if let rc = r.requestCount { requestCount = rc }
            reloadLocal()
            NotificationCenter.default.post(name: .ccMessagesChanged, object: nil)
        } catch {
            // 差量失败不打扰用户，实时通道会自动重连
        }
    }

    // MARK: - 实时通道（SSE）

    func startRealtime() {
        #if targetEnvironment(simulator)
        if CCSimSeed.enabled { return }
        #endif
        guard isLoggedIn else { return }
        streamTask?.cancel()
        streamTask = Task { [weak self] in
            var backoff: UInt64 = 1_000_000_000
            while !Task.isCancelled {
                do {
                    try await self?.consumeStream()
                    backoff = 1_000_000_000
                } catch {
                    // 掉线：退避后重连，最多 15 秒一次
                }
                await MainActor.run { self?.connected = false }
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: backoff)
                backoff = min(backoff * 2, 15_000_000_000)
            }
        }
    }

    func stopRealtime() {
        streamTask?.cancel()
        streamTask = nil
        connected = false
    }

    private func consumeStream() async throws {
        let req = CCAPI.shared.makeRequest("/stream", timeout: 120)
        let (bytes, resp) = try await URLSession.shared.bytes(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
            throw CCAPIError(message: "实时通道连接失败")
        }
        connected = true
        var event = ""
        for try await line in bytes.lines {
            if Task.isCancelled { break }
            if line.hasPrefix("event:") {
                event = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("data:") {
                let raw = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                if !raw.isEmpty { handle(event: event, data: raw) }
                event = ""
            }
        }
        connected = false
    }

    private func handle(event: String, data: String) {
        guard let raw = data.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any] else { return }

        switch event {
        case "message":
            guard let mObj = obj["message"],
                  let mData = try? JSONSerialization.data(withJSONObject: mObj),
                  let m = try? JSONDecoder().decode(CCMessage.self, from: mData) else { return }
            LocalDB.shared.saveMessage(m)
            if LocalDB.shared.convTitle(m.convId) == nil {
                // 陌生会话（比如刚被拉进群）：补一次全量，把会话信息拿全
                Task { try? await bootstrap() }
            }
            LocalDB.shared.touchConversation(convId: m.convId, preview: m.preview, type: m.type, at: m.createdAt)
            if m.from != myId, (m.mentions ?? []).contains(myId), m.convId != openConvId {
                LocalDB.shared.setAtMe(convId: m.convId, by: m.fromName ?? "有人")
            }
            if m.convId == openConvId {
                LocalDB.shared.clearUnread(convId: m.convId)
                Task { try? await CCAPI.shared.markRead(convId: m.convId) }
            } else if m.from != myId {
                LocalDB.shared.bumpUnread(convId: m.convId)
            }
            if m.type == "image", let u = m.url, !u.isEmpty {
                Task { await CCImageStore.shared.persistForMessage(u, messageId: m.id) }
            }
            reloadLocal()
            NotificationCenter.default.post(name: .ccMessagesChanged, object: m.convId)

        case "call":
            let payload = obj
            Task { @MainActor in CallManager.shared.onSignal(payload) }

        case "typing":
            guard let cid = obj["convId"] as? String,
                  let uid = obj["userId"] as? String, uid != myId else { return }
            let name = (obj["nickname"] as? String) ?? "对方"
            typing[cid] = (name, Date().addingTimeInterval(2.6))
            let target = cid
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_700_000_000)
                if let t = typing[target], t.until <= Date() { typing[target] = nil }
            }

        case "friend", "request":
            requestCount = (obj["count"] as? Int) ?? requestCount
            Task { try? await bootstrap() }

        case "square":
            NotificationCenter.default.post(name: .ccSquareChanged, object: nil)

        case "read":
            if let cid = obj["convId"] as? String,
               let reads = obj["reads"] as? [String: Int] {
                readsMap[cid] = reads
            }
            NotificationCenter.default.post(name: .ccMessagesChanged, object: obj["convId"])

        case "ready", "ping":
            connected = true

        default:
            break
        }
    }

    // MARK: - 消息

    func ensureMessages(_ convId: String) async {
        LocalDB.shared.clearAtMe(convId: convId)
        do {
            let page = try await CCAPI.shared.messages(convId: convId, limit: 80)
            LocalDB.shared.saveMessages(page.messages)
            reloadLocal()
            NotificationCenter.default.post(name: .ccMessagesChanged, object: convId)
            for m in page.messages where m.type == "image" {
                if let u = m.url, !u.isEmpty {
                    await CCImageStore.shared.persistForMessage(u, messageId: m.id)
                }
            }
        } catch {
            toast = error.localizedDescription
        }
    }

    @discardableResult
    func loadOlder(_ convId: String) async -> Bool {
        guard let oldest = LocalDB.shared.oldestMessageAt(convId: convId) else { return false }
        do {
            let page = try await CCAPI.shared.messages(convId: convId, limit: 60, before: oldest)
            guard !page.messages.isEmpty else { return false }
            LocalDB.shared.saveMessages(page.messages)
            NotificationCenter.default.post(name: .ccMessagesChanged, object: convId)
            return page.hasMore ?? false
        } catch {
            return false
        }
    }

    func send(text: String, to convId: String) async throws {
        let r = try await CCAPI.shared.sendText(convId: convId, text: text)
        LocalDB.shared.saveMessage(r.message)
        LocalDB.shared.touchConversation(convId: convId, preview: r.message.preview, type: r.message.type, at: r.message.createdAt)
        LocalDB.shared.clearUnread(convId: convId)
        reloadLocal()
        NotificationCenter.default.post(name: .ccMessagesChanged, object: convId)
    }

    func send(image: UIImage, to convId: String) async throws {
        guard let data = image.jpegData(compressionQuality: 0.72) else {
            throw CCAPIError(message: "图片处理失败")
        }
        let up = try await CCAPI.shared.uploadJPEG(data)
        let r = try await CCAPI.shared.sendImage(convId: convId, uploadURL: up.url)
        if let u = r.message.url, !u.isEmpty {
            CCImageStore.shared.store(image, for: u)
            LocalDB.shared.setLocalPath(messageId: r.message.id, path: CCImageStore.shared.localFile(for: u).path)
        }
        LocalDB.shared.saveMessage(r.message)
        LocalDB.shared.touchConversation(convId: convId, preview: r.message.preview, type: r.message.type, at: r.message.createdAt)
        reloadLocal()
        NotificationCenter.default.post(name: .ccMessagesChanged, object: convId)
    }

    func markRead(_ convId: String) async {
        LocalDB.shared.clearUnread(convId: convId)
        LocalDB.shared.clearAtMe(convId: convId)
        reloadLocal()
        try? await CCAPI.shared.markRead(convId: convId)
    }

    // MARK: - 钱 / 语音 / 其他类型的发送

    /// 服务端余额是「分」，这里统一回写
    func applyBalance(_ fen: Double) {
        guard var u = me else { return }
        u.balance = fen
        me = u
        saveMe()
    }

    /// 已经拿到服务端返回的消息对象（红包、转账、语音等），统一落库并刷新
    func acceptSent(_ msg: CCMessage, convId: String) {
        LocalDB.shared.saveMessage(msg)
        LocalDB.shared.touchConversation(convId: convId, preview: msg.preview,
                                         type: msg.type, at: msg.createdAt)
        LocalDB.shared.clearUnread(convId: convId)
        reloadLocal()
        NotificationCenter.default.post(name: .ccMessagesChanged, object: convId)
    }

    func send(text: String, mentions: [String], to convId: String) async throws {
        let r = try await CCAPI.shared.sendText(convId: convId, text: text, mentions: mentions)
        acceptSent(r.message, convId: convId)
    }

    func sendVoice(fileURL: URL, dur: Int, to convId: String) async throws {
        guard let data = try? Data(contentsOf: fileURL) else {
            throw CCAPIError(message: "录音文件读取失败")
        }
        let b64 = data.base64EncodedString()
        let up = try await CCAPI.shared.call("/upload", method: "POST",
                                             body: ["data": "data:audio/mp4;base64,\(b64)"],
                                             as: CCUploadResult.self)
        let r = try await CCAPI.shared.sendVoice(convId: convId, url: up.url, dur: dur)
        acceptSent(r.message, convId: convId)
        try? FileManager.default.removeItem(at: fileURL)
    }

    func recall(messageId: String, convId: String) async {
        do {
            try await CCAPI.shared.recallMessage(id: messageId, convId: convId)
            LocalDB.shared.markRecalled(messageId: messageId)
            NotificationCenter.default.post(name: .ccMessagesChanged, object: convId)
        } catch {
            toast = error.localizedDescription
        }
    }

    /// 一对一会话 id 规则（和服务端一致：d:小id:大id）
    func convId(with peer: CCUser) -> String {
        "d:" + [myId, peer.id].sorted().joined(separator: ":")
    }

    /// 进入聊天前把会话行补齐：本地还没有这条会话时，用好友资料补一个壳，
    /// 避免「点进去是空白标题」。视图构建期间不做写库，放到 task 里调用。
    func ensureConversation(convId: String) {
        guard LocalDB.shared.convTitle(convId) == nil else { return }
        if convId.hasPrefix("d:") {
            let parts = convId.dropFirst(2).split(separator: ":").map(String.init)
            let peerId = parts.first(where: { $0 != myId }) ?? parts.last ?? ""
            if let u = friends.first(where: { $0.id == peerId }) {
                let title = (u.remark?.isEmpty == false) ? (u.remark ?? "") : u.displayName
                LocalDB.shared.ensureConversation(convId: convId, title: title, type: "direct",
                                                  peerId: u.id, peerAvatarImage: u.avatarImage ?? "",
                                                  avatar: u.avatar ?? 0)
                reloadLocal()
            }
        }
    }
}
