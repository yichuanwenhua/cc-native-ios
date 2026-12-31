import Foundation

// MARK: - 对局数据（字段宽松解码，跟服务端 gameView 对齐）

struct CCGameMove: Decodable {
    var x: Int?
    var y: Int?
    var col: Int?
    var row: Int?
    var side: String?
    var mark: Int?
}

struct CCGameState: Decodable {
    var id: String
    var type: String
    var convId: String?
    var host: String?
    var guest: String?
    var status: String?
    var turn: String?
    var board: [Int]?
    var lastMove: CCGameMove?
    var winLine: [Int]?
    var winner: String?
    var resigned: String?
    var passed: String?
    var cols: Int?
    var rows: Int?
    var rematch: Int?
    /// 黑白棋双方子数（服务端只在 reversi 里给）
    var counts: [String: Int]?

    var isWaiting: Bool { (status ?? "") == "waiting" }
    var isOver: Bool { (status ?? "") == "over" }
    var boardSize: (Int, Int) {
        switch type {
        case "connect4": return (cols ?? 7, rows ?? 6)
        case "reversi": return (cols ?? 8, rows ?? 8)
        default: return (cols ?? 15, rows ?? 15)
        }
    }
}

struct CCGameResp: Decodable {
    var game: CCGameState
    var message: CCMessage?
}

extension CCAPI {
    func createGame(convId: String, type: String) async throws -> CCGameResp {
        try await call("/games", method: "POST", body: ["convId": convId, "type": type], as: CCGameResp.self)
    }

    func gameState(_ id: String) async throws -> CCGameResp {
        try await call("/games/\(id)", as: CCGameResp.self)
    }

    func gameJoin(_ id: String) async throws -> CCGameResp {
        try await call("/games/\(id)/join", method: "POST", as: CCGameResp.self)
    }

    func gameMove(_ id: String, body: [String: Any]) async throws -> CCGameResp {
        try await call("/games/\(id)/move", method: "POST", body: body, as: CCGameResp.self)
    }

    func gameAction(_ id: String, _ action: String) async throws -> CCGameResp {
        try await call("/games/\(id)/\(action)", method: "POST", as: CCGameResp.self)
    }
}
