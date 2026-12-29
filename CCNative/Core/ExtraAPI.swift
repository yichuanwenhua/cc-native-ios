import Foundation

// MARK: - 会员卡包 / 举报 / 备注（接口层）

struct CCVipCard: Decodable, Identifiable {
    var id: String
    var days: Int?
    var source: String?
    var status: String?
    var note: String?
    var fromName: String?
    var usedAt: Int?
    var at: Int?
}

struct CCVipCardsResp: Decodable {
    var cards: [CCVipCard]?
    var history: [CCVipCard]?
    var count: Int?
}

struct CCRemarkResp: Decodable {
    var remark: String?
    var user: CCUser?
}

struct CCGiftCardResp: Decodable {
    var toName: String?
}

extension CCAPI {
    func vipCards() async throws -> CCVipCardsResp {
        try await call("/vip-cards", as: CCVipCardsResp.self)
    }

    func activateVipCard(_ id: String) async throws -> CCAny {
        try await call("/vip-cards/\(id)/activate", method: "POST", as: CCAny.self)
    }

    func giftVipCard(_ id: String, toUserId: String) async throws -> CCGiftCardResp {
        try await call("/vip-cards/\(id)/gift", method: "POST",
                       body: ["toUserId": toUserId], as: CCGiftCardResp.self)
    }

    func report(targetId: String, category: String, reason: String, evidence: [String]) async throws {
        let _: CCEmpty = try await call("/reports", method: "POST",
                                       body: ["targetId": targetId,
                                              "category": category,
                                              "reason": reason,
                                              "evidence": evidence],
                                       as: CCEmpty.self)
    }

    func setRemark(friendId: String, remark: String) async throws -> CCRemarkResp {
        try await call("/friends/\(friendId)/remark", method: "POST",
                       body: ["remark": remark], as: CCRemarkResp.self)
    }
}
