import Foundation

struct CCAPIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct CCEmpty: Decodable {}

/// 极薄的接口层：统一带 Bearer token、统一拆 {ok:...} 信封、统一把错误文案抛给 UI
final class CCAPI {
    static let shared = CCAPI()

    static var token: String? {
        get { Keychain.string("cc.token") }
        set {
            if let v = newValue, !v.isEmpty { Keychain.set("cc.token", v) }
            else { Keychain.remove("cc.token") }
        }
    }

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.httpMaximumConnectionsPerHost = 6
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.allowsExpensiveNetworkAccess = true
        return URLSession(configuration: cfg)
    }()

    func makeRequest(_ path: String,
                     method: String = "GET",
                     query: [String: String] = [:],
                     body: [String: Any]? = nil,
                     authorized: Bool = true,
                     timeout: TimeInterval = 20) -> URLRequest {
        var comps = URLComponents(string: CCConfig.apiBase + path) ?? URLComponents()
        if !query.isEmpty {
            comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        var req = URLRequest(url: comps.url ?? URL(string: CCConfig.apiBase)!)
        req.httpMethod = method
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("CC-iOS/\(CCConfig.appVersion)", forHTTPHeaderField: "User-Agent")
        if authorized, let t = CCAPI.token {
            req.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization")
            req.setValue(t, forHTTPHeaderField: "X-CC-Token")
        }
        if let body = body {
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
        }
        return req
    }

    func call<T: Decodable>(_ path: String,
                            method: String = "GET",
                            query: [String: String] = [:],
                            body: [String: Any]? = nil,
                            authorized: Bool = true,
                            as type: T.Type) async throws -> T {
        let req = makeRequest(path, method: method, query: query, body: body, authorized: authorized)
        do {
            let (data, resp) = try await session.data(for: req)
            return try Self.decode(data, response: resp, as: T.self)
        } catch let e as CCAPIError {
            throw e
        } catch {
            throw CCAPIError(message: Self.friendly(error))
        }
    }

    static func decode<T: Decodable>(_ data: Data, response: URLResponse?, as type: T.Type) throws -> T {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw CCAPIError(message: status == 0 ? "网络连接失败，请检查网络后重试" : "服务返回异常（HTTP \(status)）")
        }
        if (obj["ok"] as? Bool) != true {
            let msg = (obj["error"] as? String) ?? "请求失败（HTTP \(status)）"
            throw CCAPIError(message: msg)
        }
        let payload = try JSONSerialization.data(withJSONObject: obj, options: [])
        do {
            return try JSONDecoder().decode(T.self, from: payload)
        } catch {
            throw CCAPIError(message: "数据格式不匹配：\(error.localizedDescription)")
        }
    }

    static func friendly(_ error: Error) -> String {
        let ns = error as NSError
        switch ns.code {
        case NSURLErrorNotConnectedToInternet: return "当前没有网络，请连上 Wi-Fi 或蜂窝网再试"
        case NSURLErrorTimedOut: return "请求超时，请稍后重试"
        case NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost: return "连不上服务器，请检查网络或稍后再试"
        default: return ns.localizedDescription
        }
    }

    // MARK: - 具体业务

    func login(account: String, password: String) async throws -> CCLoginResult {
        try await call("/login", method: "POST",
                       body: ["account": account, "password": password],
                       authorized: false, as: CCLoginResult.self)
    }

    func bootstrap() async throws -> CCBootstrap {
        try await call("/bootstrap", as: CCBootstrap.self)
    }

    func sync(since: Int, convId: String?) async throws -> CCSyncResult {
        var q = ["since": String(since)]
        if let c = convId, !c.isEmpty { q["convId"] = c }
        return try await call("/sync", query: q, as: CCSyncResult.self)
    }

    func messages(convId: String, limit: Int = 40, before: Int? = nil) async throws -> CCMsgPage {
        var q = ["convId": convId, "limit": String(limit)]
        if let b = before, b > 0 { q["before"] = String(b) }
        return try await call("/messages", query: q, as: CCMsgPage.self)
    }

    func sendText(convId: String, text: String) async throws -> CCSendResult {
        try await call("/messages", method: "POST",
                       body: ["convId": convId, "type": "text", "text": text],
                       as: CCSendResult.self)
    }

    func sendImage(convId: String, uploadURL: String) async throws -> CCSendResult {
        try await call("/messages", method: "POST",
                       body: ["convId": convId, "type": "image", "url": uploadURL],
                       as: CCSendResult.self)
    }

    func uploadJPEG(_ data: Data) async throws -> CCUploadResult {
        let b64 = data.base64EncodedString()
        return try await call("/upload", method: "POST",
                              body: ["data": "data:image/jpeg;base64,\(b64)"],
                              as: CCUploadResult.self)
    }

    func markRead(convId: String) async throws {
        _ = try await call("/read", method: "POST", body: ["convId": convId], as: CCEmpty.self)
    }

    func searchUsers(account: String) async throws -> [CCSearchUser] {
        let r = try await call("/search", query: ["q": account], as: CCSearchUsers.self)
        return r.users
    }

    func addFriend(userId: String) async throws {
        _ = try await call("/friends", method: "POST", body: ["userId": userId], as: CCEmpty.self)
    }

    func moments(before: Int? = nil, limit: Int = 20) async throws -> CCMomentsPage {
        var q = ["limit": String(limit)]
        if let b = before, b > 0 { q["before"] = String(b) }
        return try await call("/moments", query: q, as: CCMomentsPage.self)
    }

    func likeMoment(id: String) async throws {
        _ = try await call("/moments/like", method: "POST", body: ["id": id], as: CCEmpty.self)
    }

    /// 朋友圈评论（网页版 api('/moments/comment')）
    func commentMoment(id: String, text: String) async throws {
        _ = try await call("/moments/comment", method: "POST",
                           body: ["id": id, "text": text], as: CCEmpty.self)
    }

    func square(before: Int? = nil, limit: Int = 40) async throws -> CCSquarePage {
        var q = ["limit": String(limit)]
        if let b = before, b > 0 { q["before"] = String(b) }
        return try await call("/square", query: q, as: CCSquarePage.self)
    }

    func squareSend(text: String) async throws {
        _ = try await call("/square", method: "POST", body: ["text": text], as: CCEmpty.self)
    }

    func me() async throws -> CCUser {
        struct Wrap: Decodable { var user: CCUser }
        let w = try await call("/me", as: Wrap.self)
        return w.user
    }

    func registerPush(token: String) async throws {
        _ = try await call("/app/push/register", method: "POST",
                           body: [
                            "token": token,
                            "platform": "ios",
                            "bundleId": Bundle.main.bundleIdentifier ?? "cn.yccmhq.cc",
                            "env": CCConfig.pushEnvironment,
                           ],
                           as: CCEmpty.self)
    }

    func unregisterPush(token: String) async throws {
        _ = try await call("/app/push/unregister", method: "POST",
                           body: ["token": token], as: CCEmpty.self)
    }
}
