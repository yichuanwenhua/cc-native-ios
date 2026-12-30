import Foundation

// MARK: - 用户

struct CCUser: Codable, Identifiable {
    var id: String
    var account: String?
    var nickname: String?
    var signature: String?
    var region: String?
    var avatar: Int?
    var avatarImage: String?
    var balance: Double?
    var lucky: Bool?
    var official: Bool?
    var officialType: String?
    var officialTitle: String?
    var vip: CCAny?
    var cover: CCAny?
    var createdAt: Int?
    // 好友列表里才会带上的两个字段
    var online: Bool?
    var remark: String?

    var displayName: String { nickname ?? account ?? "用户" }
    var avatarIndex: Int { avatar ?? 0 }
    var onlineNow: Bool { online ?? false }

    var isVIP: Bool {
        guard let o = vip?.objectValue else { return false }
        if o["active"]?.boolValue == true { return true }
        if let m = o["months"]?.intValue, m > 0 { return true }
        if let d = o["days"]?.intValue, d > 0 { return true }
        return false
    }

    /// 会员等级名（网页版 vip.level）
    var vipLevelName: String? { vip?.objectValue?["level"]?.stringValue }
    /// 会员到期日（网页版 vip.expiresAt，秒）
    var vipExpiresAt: Int? {
        guard let n = vip?.objectValue?["expiresAt"]?.intValue, n > 0 else { return nil }
        // 兼容毫秒时间戳
        return n > 1_000_000_000_000 ? n / 1000 : n
    }
    /// 到期显示：与网页版 fmtDay 一致，形如「2026-12-31」
    var vipExpireText: String? {
        guard let t = vipExpiresAt else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(t)))
    }

    var isOfficialAccount: Bool {
        (official ?? false) || (officialType?.isEmpty == false)
    }

    var officialTypeValue: String { officialType ?? (official == true ? "platform" : "") }
}

// MARK: - 消息

struct CCMessage: Codable, Identifiable, Hashable {
    var id: String
    var convId: String
    var from: String
    var fromName: String?
    var fromAvatar: Int?
    var fromAvatarImage: String?
    var type: String
    var text: String?
    var url: String?
    var packetId: String?
    var createdAt: Int
    var dur: Int?
    var recalled: Bool?
    var mentions: [String]?
    var giftStatus: String?
    var callStatus: String?
    var callDur: Int?
    var callFrom: String?
    var extra: CCAny?

    var isMine: Bool { false } // 占位，渲染层用会话里的自己 id 判断

    /// 转账消息的 transferId 放在 extra 里
    var transferId: String? { extra?.objectValue?["transferId"]?.stringValue }

    /// 小游戏邀请卡片：gameId 在 extra 里
    var gameId: String? { extra?.objectValue?["gameId"]?.stringValue }

    /// 会话列表里的一句话预览
    var preview: String {
        if recalled == true { return "消息已撤回" }
        switch type {
        case "text": return text ?? ""
        case "image": return "[图片]"
        case "voice": return "[语音] \(dur ?? 0)\""
        case "video": return "[视频]"
        case "packet", "redpacket": return "[红包]"
        case "transfer": return "[转账]"
        case "gift": return "[会员卡]"
        case "call":
            if callStatus == "answered" { return "[语音通话] 通话 \(fmtCallDur(callDur ?? 0))" }
            return "[语音通话] " + (callStatus == "missed" ? "未接听" : "已结束")
        case "system": return text ?? ""
        default: return text?.isEmpty == false ? text! : "[消息]"
        }
    }
}

// MARK: - 会话

struct CCPeer: Codable {
    var id: String
    var nickname: String?
    var remark: String?
    var avatar: Int?
    var avatarImage: String?
    var online: Bool?
    var account: String?
    var official: Bool?
    var officialTitle: String?
    var vip: CCAny?
    var rainbow: Bool?
}

/// 群里有人 @ 我：服务端在会话上挂一条提醒，读完即清
struct CCAtRef: Codable {
    var id: String?
    var by: String?
    var name: String?
    var at: Int?
    var displayName: String { (by?.isEmpty == false ? by! : (name ?? "有人")) }
}

struct CCConversation: Codable {
    var convId: String
    var type: String
    var title: String?
    var peer: CCPeer?
    var lastMessage: CCMessage?
    var unread: Int?
    var updatedAt: Int?
    var reads: [String: Int]?
    var atMe: CCAtRef?
}

// MARK: - 朋友圈

struct CCMomentLike: Codable, Hashable {
    var id: String
    var name: String?
}

struct CCMomentComment: Codable, Hashable {
    var id: String?
    var from: String?
    var name: String?
    var text: String?
    var at: Int?
}

struct CCMoment: Codable, Identifiable {
    var id: String
    var from: String
    var fromName: String?
    var fromAvatar: Int?
    var fromAvatarImage: String?
    var vip: Bool?
    var vipLabel: String?
    var official: Bool?
    var officialType: String?
    var text: String?
    var images: [String]?
    var at: Int
    var likes: [CCMomentLike]?
    var comments: [CCMomentComment]?
}

// MARK: - 同频聊天（广场）

struct CCSquareMessage: Codable, Identifiable {
    var id: String
    var from: String
    var type: String
    var text: String?
    var url: String?
    var recalled: Bool?
    var createdAt: Int
    var fromName: String?
    var fromAvatar: Int?
    var fromAvatarImage: String?
    var vip: Bool?
    var official: Bool?
}

// MARK: - 接口返回体

struct CCBootstrap: Codable {
    var user: CCUser
    var friends: [CCUser]
    var conversations: [CCConversation]
    var requestCount: Int?
    var outgoingCount: Int?
    var cardCount: Int?
    var serverTime: Int?
}

struct CCMsgPage: Codable {
    var messages: [CCMessage]
    var convId: String?
    var hasMore: Bool?
    var reads: [String: Int]?
    var roamDays: Int?
    var cutoff: Int?
    var hiddenCount: Int?
    var hasCloud: Bool?
}

struct CCSendResult: Codable {
    var message: CCMessage
    var reads: [String: Int]?
}

struct CCUploadResult: Codable {
    var url: String
    var kind: String?
}

struct CCSyncResult: Codable {
    var now: Int?
    var conversations: [CCConversation]
    var msgs: [CCMessage]?
    var reads: [String: Int]?
    var giftCount: Int?
    var requestCount: Int?
}

struct CCSearchUsers: Codable {
    var users: [CCSearchUser]
}

struct CCSearchUser: Codable, Identifiable {
    var id: String
    var account: String?
    var nickname: String?
    var avatar: Int?
    var avatarImage: String?
    var official: Bool?
    var isFriend: Bool?
    var pending: Bool?
    var incoming: Bool?
}

struct CCMomentsPage: Codable {
    var moments: [CCMoment]
    var hasMore: Bool?
    var total: Int?
    var me: String?
}

struct CCSquarePage: Codable {
    var messages: [CCSquareMessage]
    var hasMore: Bool?
    var online: Int?
    var total: Int?
    var today: Int?
    var me: String?
}

struct CCLoginResult: Codable {
    var token: String
    var user: CCUser
    var account: String?
    var lucky: Bool?
}

struct CCOKResult: Codable {
    var ok: Bool
}


/// 通话时长（网页版 fmtCallDur）
func fmtCallDur(_ sec: Int) -> String {
    if sec < 60 { return "\(sec) 秒" }
    let m = sec / 60, s = sec % 60
    return s == 0 ? "\(m) 分" : "\(m) 分 \(s) 秒"
}
