import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

struct ConvRow: Identifiable, Hashable {
    var convId: String
    var type: String
    var title: String
    var peerId: String
    var peerAccount: String
    var peerAvatar: Int
    var peerAvatarImage: String
    var official: Bool
    var online: Bool
    var lastText: String
    var lastType: String
    var lastAt: Int
    var unread: Int
    var updatedAt: Int
    /// 群里有人 @ 我时的提醒人（读完即清，与网页版一致）
    var atMeBy: String = ""

    var id: String { convId }
    var isGroup: Bool { type == "group" }
}

struct MsgRow: Identifiable, Hashable {
    var id: String
    var convId: String
    var fromId: String
    var fromName: String
    var type: String
    var text: String
    var url: String
    var localPath: String
    var createdAt: Int
    var dur: Int
    var recalled: Bool
    var pending: Bool
    /// 红包 id / 转账 id / 游戏 id 等附属引用
    var ref: String = ""
    /// 通话记录消息：answered/canceled/rejected/busy/hangup/missed + 通话秒数
    var callStatus: String = ""
    var callDur: Int = 0
    /// 这条消息 @ 了我：聊天里给气泡加淡琥珀描边（网页版 .msg.at-me）
    var mentionsMe: Bool = false
}

/// 本地库：会话、消息、好友、键值元数据都落在 App 沙盒里的 cc.sqlite。
/// 进 App 直接读这里，网络只负责「补差量」，所以不会再出现网页版那种每次都要等接口才出内容。
final class LocalDB {
    static let shared = LocalDB()

    private var db: OpaquePointer?
    /// 当前登录用户 id：写入消息时用来判断「这条是不是 @ 我」
    private var dbMyId: String = ""
    private let q = DispatchQueue(label: "cn.yccmhq.cc.db")

    private var dbURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CC", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("cc.sqlite")
    }

    var databasePath: String { dbURL.path }

    func open() {
        q.sync {
            guard db == nil else { return }
            if sqlite3_open(dbURL.path, &db) != SQLITE_OK { return }
            exec("PRAGMA journal_mode=WAL;")
            exec("PRAGMA synchronous=NORMAL;")
            exec("PRAGMA temp_store=MEMORY;")
            exec("""
            CREATE TABLE IF NOT EXISTS conv(
              convId TEXT PRIMARY KEY, type TEXT, title TEXT, peerId TEXT, peerAccount TEXT,
              peerAvatar INTEGER DEFAULT 0, peerAvatarImage TEXT, official INTEGER DEFAULT 0,
              online INTEGER DEFAULT 0, lastText TEXT, lastType TEXT, lastAt INTEGER DEFAULT 0,
              unread INTEGER DEFAULT 0, updatedAt INTEGER DEFAULT 0);
            """)
            exec("""
            CREATE TABLE IF NOT EXISTS msg(
              id TEXT PRIMARY KEY, convId TEXT, fromId TEXT, fromName TEXT, type TEXT, text TEXT,
              url TEXT, localPath TEXT, createdAt INTEGER DEFAULT 0, dur INTEGER DEFAULT 0,
              recalled INTEGER DEFAULT 0, pending INTEGER DEFAULT 0, ref TEXT,
              callStatus TEXT DEFAULT '', callDur INTEGER DEFAULT 0);
            """)
            // 老库补列（红包/转账/游戏等消息的引用 id）
            exec("ALTER TABLE msg ADD COLUMN ref TEXT DEFAULT '';")
            exec("ALTER TABLE msg ADD COLUMN callStatus TEXT DEFAULT '';")
            exec("ALTER TABLE msg ADD COLUMN callDur INTEGER DEFAULT 0;")
            exec("ALTER TABLE msg ADD COLUMN mentionsMe INTEGER DEFAULT 0;")
            exec("ALTER TABLE conv ADD COLUMN atMe TEXT DEFAULT '';")
            exec("CREATE INDEX IF NOT EXISTS idx_msg_conv ON msg(convId, createdAt);")
            exec("""
            CREATE TABLE IF NOT EXISTS friend(
              id TEXT PRIMARY KEY, account TEXT, nickname TEXT, avatar INTEGER DEFAULT 0,
              avatarImage TEXT, official INTEGER DEFAULT 0, officialTitle TEXT,
              vip INTEGER DEFAULT 0, remark TEXT, signature TEXT, online INTEGER DEFAULT 0);
            """)
            exec("CREATE TABLE IF NOT EXISTS meta(k TEXT PRIMARY KEY, v TEXT);")
        }
    }

    private func exec(_ sql: String) {
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    private func bindText(_ stmt: OpaquePointer?, _ idx: Int32, _ value: String) {
        value.withCString { cs in
            sqlite3_bind_text(stmt, idx, cs, -1, SQLITE_TRANSIENT)
        }
    }

    func setMyId(_ id: String) {
        guard !id.isEmpty else { return }
        dbMyId = id
    }

    /// 群里有人 @ 我：会话列表上挂提醒（与网页版 conv.atMe 一致）
    func setAtMe(convId: String, by: String) {
        guard !by.isEmpty else { return }
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "UPDATE conv SET atMe=? WHERE convId=?", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, by)
            bindText(stmt, 2, convId)
            sqlite3_step(stmt)
        }
    }

    /// 读过会话就清掉「有人 @ 你」提醒
    func clearAtMe(convId: String) {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "UPDATE conv SET atMe='' WHERE convId=?", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, convId)
            sqlite3_step(stmt)
        }
    }

    // MARK: - 元数据

    func meta(_ key: String) -> String? {
        q.sync {
            var out: String?
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT v FROM meta WHERE k=? LIMIT 1", -1, &stmt, nil) == SQLITE_OK else { return nil }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, key)
            if sqlite3_step(stmt) == SQLITE_ROW, let c = sqlite3_column_text(stmt, 0) {
                out = String(cString: c)
            }
            return out
        }
    }

    func setMeta(_ key: String, _ value: String) {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "INSERT INTO meta(k,v) VALUES(?,?) ON CONFLICT(k) DO UPDATE SET v=excluded.v", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, key)
            bindText(stmt, 2, value)
            sqlite3_step(stmt)
        }
    }

    var lastSyncAt: Int {
        get { Int(meta("lastSyncAt") ?? "0") ?? 0 }
        set { setMeta("lastSyncAt", String(newValue)) }
    }

    // MARK: - 会话

    func saveConversations(_ list: [CCConversation]) {
        guard !list.isEmpty else { return }
        q.sync {
            for c in list {
                let peer = c.peer
                let lm = c.lastMessage
                var stmt: OpaquePointer?
                let sql = """
                INSERT INTO conv(convId,type,title,peerId,peerAccount,peerAvatar,peerAvatarImage,official,online,lastText,lastType,lastAt,unread,updatedAt,atMe)
                VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
                ON CONFLICT(convId) DO UPDATE SET
                  type=excluded.type,
                  title=CASE WHEN excluded.title <> '' THEN excluded.title ELSE conv.title END,
                  peerId=CASE WHEN excluded.peerId <> '' THEN excluded.peerId ELSE conv.peerId END,
                  peerAccount=CASE WHEN excluded.peerAccount <> '' THEN excluded.peerAccount ELSE conv.peerAccount END,
                  peerAvatar=excluded.peerAvatar,
                  peerAvatarImage=CASE WHEN excluded.peerAvatarImage <> '' THEN excluded.peerAvatarImage ELSE conv.peerAvatarImage END,
                  official=excluded.official,
                  online=excluded.online,
                  lastText=CASE WHEN excluded.lastAt >= conv.lastAt THEN excluded.lastText ELSE conv.lastText END,
                  lastType=CASE WHEN excluded.lastAt >= conv.lastAt THEN excluded.lastType ELSE conv.lastType END,
                  lastAt=MAX(conv.lastAt, excluded.lastAt),
                  unread=excluded.unread,
                  updatedAt=MAX(conv.updatedAt, excluded.updatedAt),
                  atMe=CASE WHEN excluded.atMe <> '' THEN excluded.atMe ELSE conv.atMe END
                """
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { continue }
                bindText(stmt, 1, c.convId)
                bindText(stmt, 2, c.type)
                bindText(stmt, 3, c.title ?? peer?.remark ?? peer?.nickname ?? "")
                bindText(stmt, 4, peer?.id ?? "")
                bindText(stmt, 5, peer?.account ?? "")
                sqlite3_bind_int(stmt, 6, Int32(peer?.avatar ?? 0))
                bindText(stmt, 7, peer?.avatarImage ?? "")
                sqlite3_bind_int(stmt, 8, ((peer?.official ?? false) ? 1 : 0))
                sqlite3_bind_int(stmt, 9, ((peer?.online ?? false) ? 1 : 0))
                bindText(stmt, 10, lm?.preview ?? "")
                bindText(stmt, 11, lm?.type ?? "")
                sqlite3_bind_int64(stmt, 12, Int64(lm?.createdAt ?? 0))
                sqlite3_bind_int(stmt, 13, Int32(c.unread ?? 0))
                sqlite3_bind_int64(stmt, 14, Int64(c.updatedAt ?? lm?.createdAt ?? 0))
                bindText(stmt, 15, c.atMe?.displayName ?? "")
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
                // 已在串行队列里，直接走内部插入，不能再调带 q.sync 的方法（会自锁）
                if let m = lm { insertMessage(m, localPath: "", pending: false) }
            }
        }
    }

    func conversations() -> [ConvRow] {
        q.sync {
            var out: [ConvRow] = []
            var stmt: OpaquePointer?
            let sql = "SELECT convId,type,title,peerId,peerAccount,peerAvatar,peerAvatarImage,official,online,lastText,lastType,lastAt,unread,updatedAt,atMe FROM conv ORDER BY updatedAt DESC, lastAt DESC"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }
            while sqlite3_step(stmt) == SQLITE_ROW {
                func str(_ i: Int32) -> String {
                    guard let c = sqlite3_column_text(stmt, i) else { return "" }
                    return String(cString: c)
                }
                out.append(ConvRow(
                    convId: str(0), type: str(1), title: str(2), peerId: str(3), peerAccount: str(4),
                    peerAvatar: Int(sqlite3_column_int(stmt, 5)), peerAvatarImage: str(6),
                    official: sqlite3_column_int(stmt, 7) == 1, online: sqlite3_column_int(stmt, 8) == 1,
                    lastText: str(9), lastType: str(10), lastAt: Int(sqlite3_column_int64(stmt, 11)),
                    unread: Int(sqlite3_column_int(stmt, 12)), updatedAt: Int(sqlite3_column_int64(stmt, 13)),
                    atMeBy: str(14)
                ))
            }
            return out
        }
    }

    func convTitle(_ convId: String) -> String? {
        q.sync {
            var stmt: OpaquePointer?
            var out: String?
            guard sqlite3_prepare_v2(db, "SELECT title FROM conv WHERE convId=? LIMIT 1", -1, &stmt, nil) == SQLITE_OK else { return nil }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, convId)
            if sqlite3_step(stmt) == SQLITE_ROW, let c = sqlite3_column_text(stmt, 0) { out = String(cString: c) }
            return out
        }
    }

    /// 保证会话一定在列表里（官方号私聊、临时会话用）
    func ensureConversation(convId: String, title: String, type: String, peerId: String, peerAvatarImage: String, avatar: Int) {
        if convTitle(convId) != nil { return }
        q.sync {
            var stmt: OpaquePointer?
            let sql = "INSERT OR IGNORE INTO conv(convId,type,title,peerId,peerAvatar,peerAvatarImage,official,online,lastText,lastType,lastAt,unread,updatedAt) VALUES(?,?,?,?,?,?,0,0,'','',0,0,?)"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, convId)
            bindText(stmt, 2, type)
            bindText(stmt, 3, title)
            bindText(stmt, 4, peerId)
            sqlite3_bind_int(stmt, 5, Int32(avatar))
            bindText(stmt, 6, peerAvatarImage)
            sqlite3_bind_int64(stmt, 7, Int64(Date().timeMillis))
            sqlite3_step(stmt)
        }
    }

    func clearUnread(convId: String) {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "UPDATE conv SET unread=0 WHERE convId=?", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, convId)
            sqlite3_step(stmt)
        }
    }

    func bumpUnread(convId: String, delta: Int = 1) {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "UPDATE conv SET unread=unread+? WHERE convId=?", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int(stmt, 1, Int32(delta))
            bindText(stmt, 2, convId)
            sqlite3_step(stmt)
        }
    }

    func touchConversation(convId: String, preview: String, type: String, at: Int) {
        q.sync {
            var stmt: OpaquePointer?
            let sql = "UPDATE conv SET lastText=?, lastType=?, lastAt=?, updatedAt=? WHERE convId=?"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, preview)
            bindText(stmt, 2, type)
            sqlite3_bind_int64(stmt, 3, Int64(at))
            sqlite3_bind_int64(stmt, 4, Int64(at))
            bindText(stmt, 5, convId)
            sqlite3_step(stmt)
        }
    }

    func totalUnread() -> Int {
        q.sync {
            var stmt: OpaquePointer?
            var n = 0
            guard sqlite3_prepare_v2(db, "SELECT COALESCE(SUM(unread),0) FROM conv", -1, &stmt, nil) == SQLITE_OK else { return 0 }
            defer { sqlite3_finalize(stmt) }
            if sqlite3_step(stmt) == SQLITE_ROW { n = Int(sqlite3_column_int(stmt, 0)) }
            return n
        }
    }

    // MARK: - 消息

    func saveMessage(_ m: CCMessage, localPath: String = "") {
        q.sync { insertMessage(m, localPath: localPath, pending: false) }
    }

    func saveMessages(_ list: [CCMessage]) {
        guard !list.isEmpty else { return }
        q.sync {
            for m in list { insertMessage(m, localPath: "", pending: false) }
        }
    }

    private func insertMessage(_ m: CCMessage, localPath: String, pending: Bool) {
        var stmt: OpaquePointer?
        let sql = """
        INSERT INTO msg(id,convId,fromId,fromName,type,text,url,localPath,createdAt,dur,recalled,pending,ref,callStatus,callDur,mentionsMe)
        VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
        ON CONFLICT(id) DO UPDATE SET
          text=excluded.text, url=excluded.url,
          localPath=CASE WHEN excluded.localPath <> '' THEN excluded.localPath ELSE msg.localPath END,
          recalled=excluded.recalled, pending=excluded.pending, ref=excluded.ref,
          callStatus=excluded.callStatus, callDur=excluded.callDur,
          mentionsMe=MAX(msg.mentionsMe, excluded.mentionsMe)
        """
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, m.id)
        bindText(stmt, 2, m.convId)
        bindText(stmt, 3, m.from)
        bindText(stmt, 4, m.fromName ?? "")
        bindText(stmt, 5, m.type)
        bindText(stmt, 6, m.text ?? "")
        bindText(stmt, 7, m.url ?? "")
        bindText(stmt, 8, localPath)
        sqlite3_bind_int64(stmt, 9, Int64(m.createdAt))
        sqlite3_bind_int(stmt, 10, Int32(m.dur ?? 0))
        sqlite3_bind_int(stmt, 11, ((m.recalled ?? false) ? 1 : 0))
        sqlite3_bind_int(stmt, 12, (pending ? 1 : 0))
        bindText(stmt, 13, m.packetId ?? m.transferId ?? m.gameId ?? "")
        bindText(stmt, 14, m.callStatus ?? "")
        sqlite3_bind_int(stmt, 15, Int32(m.callDur ?? 0))
        let atMe = (m.from != dbMyId) && ((m.mentions ?? []).contains(dbMyId))
        sqlite3_bind_int(stmt, 16, (atMe ? 1 : 0))
        sqlite3_step(stmt)
    }

    func messages(convId: String, limit: Int = 60, before: Int? = nil) -> [MsgRow] {
        q.sync {
            var out: [MsgRow] = []
            var stmt: OpaquePointer?
            let sql = before == nil
                ? "SELECT id,convId,fromId,fromName,type,text,url,localPath,createdAt,dur,recalled,pending,ref,callStatus,callDur,mentionsMe FROM msg WHERE convId=? ORDER BY createdAt DESC, id DESC LIMIT ?"
                : "SELECT id,convId,fromId,fromName,type,text,url,localPath,createdAt,dur,recalled,pending,ref,callStatus,callDur,mentionsMe FROM msg WHERE convId=? AND createdAt<? ORDER BY createdAt DESC, id DESC LIMIT ?"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, convId)
            if let b = before { sqlite3_bind_int64(stmt, 2, Int64(b)) }
            sqlite3_bind_int(stmt, before == nil ? 2 : 3, Int32(limit))
            while sqlite3_step(stmt) == SQLITE_ROW {
                func str(_ i: Int32) -> String {
                    guard let c = sqlite3_column_text(stmt, i) else { return "" }
                    return String(cString: c)
                }
                out.append(MsgRow(
                    id: str(0), convId: str(1), fromId: str(2), fromName: str(3), type: str(4),
                    text: str(5), url: str(6), localPath: str(7),
                    createdAt: Int(sqlite3_column_int64(stmt, 8)), dur: Int(sqlite3_column_int(stmt, 9)),
                    recalled: sqlite3_column_int(stmt, 10) == 1, pending: sqlite3_column_int(stmt, 11) == 1,
                    ref: str(12), callStatus: str(13),
                    callDur: Int(sqlite3_column_int(stmt, 14)),
                    mentionsMe: sqlite3_column_int(stmt, 15) == 1
                ))
            }
            return Array(out.reversed())
        }
    }

    func oldestMessageAt(convId: String) -> Int? {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT MIN(createdAt) FROM msg WHERE convId=?", -1, &stmt, nil) == SQLITE_OK else { return nil }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, convId)
            guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
            if sqlite3_column_type(stmt, 0) == SQLITE_NULL { return nil }
            return Int(sqlite3_column_int64(stmt, 0))
        }
    }

    func setLocalPath(messageId: String, path: String) {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "UPDATE msg SET localPath=? WHERE id=?", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, path)
            bindText(stmt, 2, messageId)
            sqlite3_step(stmt)
        }
    }

    func markRecalled(messageId: String) {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "UPDATE msg SET recalled=1, text='', url='' WHERE id=?", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, messageId)
            sqlite3_step(stmt)
        }
    }

    func clearMessages(convId: String) {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "DELETE FROM msg WHERE convId=?", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, convId)
            sqlite3_step(stmt)
        }
    }

    func deleteMessage(id: String) {
        q.sync {
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "DELETE FROM msg WHERE id=?", -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, id)
            sqlite3_step(stmt)
        }
    }

    // MARK: - 好友

    func saveFriends(_ list: [CCUser]) {
        guard !list.isEmpty else { return }
        q.sync {
            for u in list {
                var stmt: OpaquePointer?
                let sql = """
                INSERT INTO friend(id,account,nickname,avatar,avatarImage,official,officialTitle,vip,remark,signature,online)
                VALUES(?,?,?,?,?,?,?,?,?,?,?)
                ON CONFLICT(id) DO UPDATE SET
                  account=excluded.account, nickname=excluded.nickname, avatar=excluded.avatar,
                  avatarImage=CASE WHEN excluded.avatarImage <> '' THEN excluded.avatarImage ELSE friend.avatarImage END,
                  official=excluded.official, officialTitle=excluded.officialTitle, vip=excluded.vip,
                  remark=excluded.remark, signature=excluded.signature, online=excluded.online
                """
                guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { continue }
                bindText(stmt, 1, u.id)
                bindText(stmt, 2, u.account ?? "")
                bindText(stmt, 3, u.nickname ?? "")
                sqlite3_bind_int(stmt, 4, Int32(u.avatar ?? 0))
                bindText(stmt, 5, u.avatarImage ?? "")
                sqlite3_bind_int(stmt, 6, ((u.official ?? false) ? 1 : 0))
                bindText(stmt, 7, u.officialTitle ?? "")
                sqlite3_bind_int(stmt, 8, (u.isVIP ? 1 : 0))
                bindText(stmt, 9, u.remark ?? "")
                bindText(stmt, 10, u.signature ?? "")
                sqlite3_bind_int(stmt, 11, ((u.online ?? false) ? 1 : 0))
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        }
    }

    func friends() -> [CCUser] {
        q.sync {
            var out: [CCUser] = []
            var stmt: OpaquePointer?
            let sql = "SELECT id,account,nickname,avatar,avatarImage,official,officialTitle,vip,remark,signature,online FROM friend ORDER BY official DESC, nickname COLLATE NOCASE ASC"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }
            while sqlite3_step(stmt) == SQLITE_ROW {
                func str(_ i: Int32) -> String {
                    guard let c = sqlite3_column_text(stmt, i) else { return "" }
                    return String(cString: c)
                }
                var u = CCUser(id: str(0), account: str(1), nickname: str(2))
                u.avatar = Int(sqlite3_column_int(stmt, 3))
                u.avatarImage = str(4)
                u.official = sqlite3_column_int(stmt, 5) == 1
                u.officialTitle = str(6)
                u.remark = str(8)
                u.signature = str(9)
                u.online = sqlite3_column_int(stmt, 10) == 1
                out.append(u)
            }
            return out
        }
    }

    /// 退出登录时只清「账号数据」，不动媒体缓存文件（重新登录还能直接用）
    func wipeAccountData() {
        q.sync {
            exec("DELETE FROM msg;")
            exec("DELETE FROM conv;")
            exec("DELETE FROM friend;")
            exec("DELETE FROM meta;")
        }
    }

    func messageCount() -> Int {
        q.sync {
            var stmt: OpaquePointer?
            var n = 0
            guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM msg", -1, &stmt, nil) == SQLITE_OK else { return 0 }
            defer { sqlite3_finalize(stmt) }
            if sqlite3_step(stmt) == SQLITE_ROW { n = Int(sqlite3_column_int(stmt, 0)) }
            return n
        }
    }
}

extension Date {
    var timeMillis: Int64 { Int64((timeIntervalSince1970 * 1000).rounded()) }
}
