import Foundation

// MARK: - 聊天增强：语音、红包、转账、群管理、消息搜索/撤回

struct CCPacketClaim: Decodable, Identifiable {
    var userId: String
    var nickname: String?
    var avatar: Int?
    var avatarImage: String?
    var amount: Double?
    var at: Int?
    var id: String { userId }
}

struct CCPacket: Decodable {
    var id: String
    var convId: String?
    var senderId: String?
    var senderName: String?
    var kind: String?
    var total: Double?
    var count: Int?
    var remaining: Double?
    var remainCount: Int?
    var blessing: String?
    var createdAt: Int?
    var expireAt: Int?
    var claims: [CCPacketClaim]?
    var isSender: Bool?
    var finished: Bool?
    var expired: Bool?
    /// 我是否已领过 / 我领到的金额（网页版 p.mine / p.myAmount）
    var mine: Bool?
    var myAmount: Double?
    var senderAvatar: Int?
    var senderAvatarImage: String?
}

struct CCPacketOpenResp: Decodable {
    var packet: CCPacket?
    var amount: Double?
    var balance: Double?
}

struct CCTransferInfo: Decodable {
    var id: String
    var convId: String?
    var from: String?
    var to: String?
    var fromName: String?
    var toName: String?
    var amount: Double?
    var note: String?
    var status: String?
    var createdAt: Int?
    var acceptedAt: Int?
    var isSender: Bool?
    var isReceiver: Bool?
    var fromAvatar: Int?
    var fromAvatarImage: String?
    var toAvatar: Int?
    var toAvatarImage: String?
}

struct CCTransferResp: Decodable {
    var transfer: CCTransferInfo?
    var balance: Double?
    var message: CCMessage?
}

struct CCSendMoneyResp: Decodable {
    var balance: Double?
    var message: CCMessage?
}

struct CCGroupMember: Decodable, Identifiable {
    var id: String
    var nickname: String?
    var account: String?
    var avatar: Int?
    var avatarImage: String?
    var role: String?
    var muted: Bool?
    var online: Bool?
    var alias: String?
    /// 服务端 groupDetail() 里带的真实昵称（设置了群昵称时 nickname 是群内昵称）
    var realNickname: String?
    var official: Bool?
    var officialType: String?
    /// 5 分钟后被移出群聊时的时间戳
    var kickAt: Int?

    var isOwnerRole: Bool { role == "owner" }
    var isAdminRole: Bool { role == "admin" }
    var roleLabel: String? {
        if isOwnerRole { return "群主" }
        if isAdminRole { return "管理员" }
        return nil
    }
}

struct CCGroupInfo: Decodable {
    var id: String
    var name: String?
    /// 群公告（网页版字段名 announce，早期原生误用 notice）
    var announce: String?
    var announceAt: Int?
    var announceBy: String?
    var avatar: Int?
    var ownerId: String?
    var memberCount: Int?
    var adminCount: Int?
    var myRole: String?
    var canManage: Bool?
    var isOwner: Bool?
    var members: [CCGroupMember]?
    var createdAt: Int?
    var inviteMode: String?

    /// 兼容旧字段：群主 id
    var owner: String? { ownerId }
    var notice: String? { announce }
    var onlineCount: Int { (members ?? []).filter { $0.online == true }.count }
    func me(_ myId: String) -> CCGroupMember? { (members ?? []).first { $0.id == myId } }
}

struct CCGroupResp: Decodable {
    var group: CCGroupInfo?
    var message: CCMessage?
    var convId: String?
}

struct CCSearchMsgHit: Decodable, Identifiable {
    var id: String
    var convId: String?
    var from: String?
    var fromName: String?
    var type: String?
    var text: String?
    var createdAt: Int?
    var title: String?
}

struct CCSearchMsgResp: Decodable {
    var messages: [CCSearchMsgHit]?
    var hits: [CCSearchMsgHit]?
    var conversations: [CCConversation]?
}

extension CCAPI {
    // 语音消息
    func sendVoice(convId: String, url: String, dur: Int) async throws -> CCSendResult {
        try await call("/messages", method: "POST",
                       body: ["convId": convId, "type": "voice", "url": url, "dur": dur],
                       as: CCSendResult.self)
    }

    func sendText(convId: String, text: String, mentions: [String]) async throws -> CCSendResult {
        var body: [String: Any] = ["convId": convId, "type": "text", "text": text]
        if !mentions.isEmpty { body["mentions"] = mentions }
        return try await call("/messages", method: "POST", body: body, as: CCSendResult.self)
    }

    func recallMessage(id: String, convId: String) async throws {
        _ = try await call("/messages/\(id)/recall", method: "POST",
                           body: ["convId": convId], as: CCEmpty.self)
    }

    func searchMessages(q: String) async throws -> [CCSearchMsgHit] {
        let r = try await call("/search-messages", query: ["q": q], as: CCSearchMsgResp.self)
        return r.messages ?? r.hits ?? []
    }

    // 红包
    func sendPacket(convId: String, totalFen: Int, count: Int, kind: String, blessing: String) async throws -> CCSendMoneyResp {
        try await call("/packets", method: "POST",
                       body: ["convId": convId, "total": totalFen, "count": count,
                              "kind": kind, "blessing": blessing],
                       as: CCSendMoneyResp.self)
    }

    func packet(id: String) async throws -> CCPacket? {
        struct Wrap: Decodable { var packet: CCPacket? }
        let w = try await call("/packets/\(id)", as: Wrap.self)
        return w.packet
    }

    func openPacket(id: String) async throws -> CCPacketOpenResp {
        try await call("/packets/\(id)/open", method: "POST", as: CCPacketOpenResp.self)
    }

    // 转账
    func sendTransfer(convId: String, amountFen: Int, note: String) async throws -> CCSendMoneyResp {
        try await call("/transfers", method: "POST",
                       body: ["convId": convId, "amount": amountFen, "note": note],
                       as: CCSendMoneyResp.self)
    }

    func transfer(id: String) async throws -> CCTransferInfo? {
        let r = try await call("/transfers/\(id)", as: CCTransferResp.self)
        return r.transfer
    }

    func acceptTransfer(id: String) async throws -> CCTransferResp {
        try await call("/transfers/\(id)/accept", method: "POST", as: CCTransferResp.self)
    }

    func returnTransfer(id: String) async throws -> CCTransferResp {
        try await call("/transfers/\(id)/return", method: "POST", as: CCTransferResp.self)
    }

    // 群
    func createGroup(name: String, memberIds: [String]) async throws -> CCGroupResp {
        try await call("/groups", method: "POST",
                       body: ["name": name, "memberIds": memberIds], as: CCGroupResp.self)
    }

    func groupInfo(id: String) async throws -> CCGroupInfo? {
        let r = try await call("/groups/\(id)", as: CCGroupResp.self)
        return r.group
    }

    func groupInvite(id: String, userIds: [String]) async throws {
        _ = try await call("/groups/\(id)/invite", method: "POST",
                           body: ["userIds": userIds], as: CCEmpty.self)
    }

    func groupPatch(id: String, fields: [String: Any]) async throws {
        _ = try await call("/groups/\(id)", method: "PATCH", body: fields, as: CCEmpty.self)
    }

    func groupLeave(id: String) async throws {
        _ = try await call("/groups/\(id)/leave", method: "POST", as: CCEmpty.self)
    }

    func groupKick(id: String, userId: String) async throws {
        _ = try await call("/groups/\(id)/kick", method: "POST",
                           body: ["userId": userId], as: CCEmpty.self)
    }

    func groupAdmin(id: String, userId: String, add: Bool) async throws {
        _ = try await call("/groups/\(id)/admins", method: "POST",
                           body: ["userId": userId, "action": add ? "add" : "remove"], as: CCEmpty.self)
    }

    func groupNickname(id: String, nickname: String, userId: String?) async throws {
        var body: [String: Any] = ["nickname": nickname]
        if let userId { body["userId"] = userId }
        _ = try await call("/groups/\(id)/nickname", method: "POST", body: body, as: CCEmpty.self)
    }
}

extension CCAPI {
    /// 上报「正在输入」（网页版 /typing，2.5 秒节流由调用方控制）
    func sendTyping(convId: String) async throws {
        let _: CCEmpty = try await call("/typing", method: "POST",
                                       body: ["convId": convId], as: CCEmpty.self)
    }
}
