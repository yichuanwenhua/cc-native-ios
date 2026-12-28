import Foundation

/// 服务端有些字段形态会变（会员信息、封面、@ 信息等），用一个「什么都能装」的类型兜住，
/// 避免某天后台加个字段就整条数据解码失败。
enum CCAny: Codable, Hashable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([CCAny])
    case object([String: CCAny])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null; return }
        if let b = try? c.decode(Bool.self) { self = .bool(b); return }
        if let d = try? c.decode(Double.self) { self = .number(d); return }
        if let s = try? c.decode(String.self) { self = .string(s); return }
        if let a = try? c.decode([CCAny].self) { self = .array(a); return }
        if let o = try? c.decode([String: CCAny].self) { self = .object(o); return }
        self = .null
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .number(let d): try c.encode(d)
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }

    var stringValue: String? {
        switch self {
        case .string(let s): return s
        case .number(let d): return String(Int(d))
        case .bool(let b): return b ? "1" : "0"
        default: return nil
        }
    }

    var intValue: Int? {
        switch self {
        case .number(let d): return Int(d)
        case .string(let s): return Int(s)
        case .bool(let b): return b ? 1 : 0
        default: return nil
        }
    }

    var boolValue: Bool? {
        switch self {
        case .bool(let b): return b
        case .number(let d): return d != 0
        case .string(let s): return s == "1" || s.lowercased() == "true"
        default: return nil
        }
    }

    var objectValue: [String: CCAny]? {
        if case .object(let o) = self { return o }
        return nil
    }

    var arrayValue: [CCAny]? {
        if case .array(let a) = self { return a }
        return nil
    }
}
