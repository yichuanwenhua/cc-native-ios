import Foundation

// MARK: - 网页版同源的扩展接口（字段全部宽松解码，服务端加字段也不会崩）

struct CCNearbyUser: Decodable, Identifiable {
    var id: String
    var account: String?
    var nickname: String?
    var avatar: Int?
    var avatarImage: String?
    var signature: String?
    var vip: CCAny?
    var official: Bool?
    var dist: Int?
    var online: Bool?

    var name: String { nickname ?? account ?? "用户" }
}

struct CCNearbyResp: Decodable {
    var located: Bool?
    var city: String?
    var near: [CCNearbyUser]?
    var cityList: [CCNearbyUser]?
}

struct CCTopic: Decodable, Identifiable {
    var id: String
    var text: String?
    var at: Int?
    var from: String?
    var name: String?
    var avatar: Int?
    var avatarImage: String?
    var vip: Bool?
    var official: Bool?
    var likes: Int?
    var liked: Bool?
    var replies: Int?
}

struct CCTopicsResp: Decodable { var topics: [CCTopic]? }
struct CCTopicResp: Decodable { var topic: CCTopic? }
struct CCTopicLikeResp: Decodable { var likes: Int?; var liked: Bool? }

struct CCWelfareResp: Decodable {
    var days: [Int]?
    var streak: Int?
    var today: Int?
    var checked: Bool?
    var checkedToday: Bool?
    var balance: Double?
    var fen: Int?
    var week: [CCAny]?
    var rules: [String]?
    var cardCount: Int?
}

struct CCVipState: Decodable {
    var active: Bool?
    var months: Int?
    var days: Int?
    var expireAt: Int?
    var label: String?
    var rainbow: Bool?
}

struct CCVipPlan: Decodable, Identifiable {
    var id: String
    var name: String?
    var months: Int?
    var price: Double?
    var note: String?
}

struct CCVipResp: Decodable {
    var vip: CCVipState?
    var plans: [CCVipPlan]?
    var benefits: [CCAny]?
    var balance: Double?
    var history: [CCAny]?
    var cards: [CCAny]?
    var cardCount: Int?
}

struct CCWalletTxn: Decodable, Identifiable {
    var id: String
    var kind: String?
    var amount: Double?
    var balance: Double?
    var note: String?
    var at: Int?

    var isIncome: Bool { (amount ?? 0) >= 0 }
}

struct CCWalletResp: Decodable {
    var balance: Double?
    var transactions: [CCWalletTxn]?
}

struct CCFriendRequestRow: Decodable, Identifiable {
    var id: String
    var from: String?
    var to: String?
    var note: String?
    var at: Int?
    var status: String?
    var user: CCUser?
}

struct CCFriendRequestsResp: Decodable {
    var incoming: [CCFriendRequestRow]?
    var outgoing: [CCFriendRequestRow]?
}

struct CCProfileResp: Decodable {
    var user: CCUser?
    var isFriend: Bool?
    var moments: [CCMoment]?
    var vip: CCAny?
}

struct CCLegalResp: Decodable {
    var doc: CCAny?
    var title: String?
    var updated: String?
    var body: String?
}

extension CCAPI {
    // 附近的人
    func nearby(lat: Double, lon: Double) async throws -> CCNearbyResp {
        try await call("/nearby", query: ["lat": String(lat), "lon": String(lon)], as: CCNearbyResp.self)
    }

    // 上报定位（服务端按 110 米网格模糊化后存储）
    func reportGeo(lat: Double, lon: Double, city: String?) async throws {
        var body: [String: Any] = ["lat": lat, "lon": lon]
        if let city, !city.isEmpty { body["city"] = city }
        _ = try await call("/geo", method: "POST", body: body, as: CCEmpty.self)
    }

    // 话题广场
    func topics(limit: Int = 40) async throws -> [CCTopic] {
        let r = try await call("/topics", query: ["limit": String(limit)], as: CCTopicsResp.self)
        return r.topics ?? []
    }

    func postTopic(_ text: String) async throws -> CCTopic? {
        struct Wrap: Decodable { var topic: CCTopic? }
        let r = try await call("/topics", method: "POST", body: ["text": text], as: Wrap.self)
        return r.topic
    }

    func likeTopic(id: String) async throws -> CCTopicLikeResp {
        try await call("/topics/\(id)/like", method: "POST", as: CCTopicLikeResp.self)
    }

    // 福利中心 / 签到
    func welfare() async throws -> CCWelfareResp {
        try await call("/welfare", as: CCWelfareResp.self)
    }

    func welfareCheckin() async throws -> CCWelfareResp {
        try await call("/welfare/checkin", method: "POST", as: CCWelfareResp.self)
    }

    // 会员中心
    func vip() async throws -> CCVipResp {
        try await call("/vip", as: CCVipResp.self)
    }

    // 钱包
    func wallet() async throws -> CCWalletResp {
        try await call("/wallet", as: CCWalletResp.self)
    }

    // 好友申请
    func friendRequests() async throws -> CCFriendRequestsResp {
        try await call("/friend-requests", as: CCFriendRequestsResp.self)
    }

    func addFriendRequest(userId: String, note: String = "") async throws {
        _ = try await call("/friend-requests", method: "POST",
                           body: ["to": userId, "note": note], as: CCEmpty.self)
    }

    func handleFriendRequest(id: String, accept: Bool) async throws {
        _ = try await call("/friend-requests/\(id)/\(accept ? "accept" : "reject")",
                           method: "POST", as: CCEmpty.self)
    }

    // 个人主页
    func profile(userId: String) async throws -> CCProfileResp {
        try await call("/profile", query: ["id": userId], as: CCProfileResp.self)
    }

    // 资料 / 头像 / 封面
    func updateProfile(_ fields: [String: Any]) async throws {
        _ = try await call("/profile", method: "PATCH", body: fields, as: CCEmpty.self)
    }

    func updateAvatar(jpeg: Data) async throws {
        let b64 = jpeg.base64EncodedString()
        _ = try await call("/me/avatar", method: "POST",
                           body: ["data": "data:image/jpeg;base64,\(b64)"], as: CCEmpty.self)
    }

    func updateCover(jpeg: Data) async throws {
        let b64 = jpeg.base64EncodedString()
        _ = try await call("/me/cover", method: "POST",
                           body: ["data": "data:image/jpeg;base64,\(b64)"], as: CCEmpty.self)
    }

    // 安全 / 密码
    func securityInfo() async throws -> CCAny {
        struct Wrap: Decodable { var security: CCAny? }
        let r = try await call("/me/security", as: Wrap.self)
        return r.security ?? .null
    }

    func changePassword(old: String, new: String) async throws {
        _ = try await call("/me/password", method: "POST",
                           body: ["oldPassword": old, "newPassword": new], as: CCEmpty.self)
    }

    // 合规文本
    func legal(kind: String) async throws -> CCLegalResp {
        try await call("/legal/\(kind)", authorized: false, as: CCLegalResp.self)
    }

    // 会话管理
    func deleteConversation(_ convId: String) async throws {
        _ = try await call("/conversations/delete", method: "POST",
                           body: ["convId": convId], as: CCEmpty.self)
    }

    func clearConversation(_ convId: String) async throws {
        _ = try await call("/conversations/clear", method: "POST",
                           body: ["convId": convId], as: CCEmpty.self)
    }

    // 小游戏
    func games() async throws -> CCAny {
        struct Wrap: Decodable { var games: CCAny?; var types: CCAny? }
        let r = try await call("/games", as: Wrap.self)
        return r.games ?? r.types ?? .null
    }
}
