import SwiftUI

// MARK: - 调色

enum CCTheme {
    static let brand = Color(red: 0.06, green: 0.36, blue: 0.31)
    static let brandDeep = Color(red: 0.03, green: 0.16, blue: 0.15)
    static let gold = Color(red: 0.83, green: 0.69, blue: 0.38)
    static let emerald = Color(red: 0.02, green: 0.58, blue: 0.44)
    static let bubbleMine = Color(red: 0.56, green: 0.93, blue: 0.70)
    static let bubbleOther = Color(uiColor: .secondarySystemBackground)

    static let avatarColors: [Color] = [
        Color(red: 0.20, green: 0.55, blue: 0.52),
        Color(red: 0.36, green: 0.47, blue: 0.72),
        Color(red: 0.66, green: 0.45, blue: 0.55),
        Color(red: 0.45, green: 0.60, blue: 0.36),
        Color(red: 0.72, green: 0.55, blue: 0.33),
        Color(red: 0.42, green: 0.40, blue: 0.66),
        Color(red: 0.30, green: 0.56, blue: 0.68),
        Color(red: 0.60, green: 0.38, blue: 0.40),
    ]
}

// MARK: - 头像

struct CCAvatar: View {
    var name: String
    var imageURL: String = ""
    var index: Int = 0
    var size: CGFloat = 46
    var square: Bool = false

    private var initial: String {
        let t = name.trimmingCharacters(in: .whitespaces)
        if let f = t.first { return String(f).uppercased() }
        return "C"
    }

    private var gradient: LinearGradient {
        let c = CCTheme.avatarColors[abs(index) % CCTheme.avatarColors.count]
        return LinearGradient(colors: [c.opacity(0.95), c.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        Group {
            if imageURL.isEmpty {
                ZStack {
                    gradient
                    Text(initial)
                        .font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                }
            } else {
                CCAsyncImage(urlString: imageURL)
            }
        }
        .frame(width: size, height: size)
        .clipShape(square ? AnyShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)) : AnyShape(Circle()))
        .overlay(
            (square ? AnyShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)) : AnyShape(Circle()))
                .stroke(Color.primary.opacity(0.06), lineWidth: 0.5)
        )
    }
}

// MARK: - 身份小标

struct CCOfficialTag: View {
    var type: String = "platform"

    private var isStaff: Bool { type == "staff" || type == "operator" }
    private var color: Color { isStaff ? CCTheme.emerald : CCTheme.gold }

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 9, weight: .bold))
            Text(isStaff ? "运营" : "官方").font(.system(size: 9, weight: .semibold))
        }
        .foregroundColor(color)
        .padding(.horizontal, 5).padding(.vertical, 2)
        .background(color.opacity(0.12))
        .clipShape(Capsule())
    }
}

struct CCVIPTag: View {
    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "crown.fill").font(.system(size: 8, weight: .bold))
            Text("VIP").font(.system(size: 9, weight: .heavy))
        }
        .foregroundColor(CCTheme.gold)
        .padding(.horizontal, 5).padding(.vertical, 2)
        .background(CCTheme.gold.opacity(0.14))
        .clipShape(Capsule())
    }
}

// MARK: - 未读角标

struct CCBadge: View {
    var count: Int
    var body: some View {
        if count > 0 {
            Text(count > 99 ? "99+" : "\(count)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, count > 9 ? 5 : 0)
                .frame(minWidth: 17, minHeight: 17)
                .background(Color.red)
                .clipShape(Capsule())
        }
    }
}

// MARK: - 时间

enum CCTime {
    static func text(_ ms: Int) -> String {
        guard ms > 0 else { return "" }
        let date = Date(timeIntervalSince1970: Double(ms) / 1000)
        let cal = Calendar.current
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        if cal.isDateInToday(date) {
            fmt.dateFormat = "HH:mm"
            return fmt.string(from: date)
        }
        if cal.isDateInYesterday(date) {
            fmt.dateFormat = "HH:mm"
            return "昨天 " + fmt.string(from: date)
        }
        if cal.isDate(date, equalTo: Date(), toGranularity: .year) {
            fmt.dateFormat = "M月d日 HH:mm"
            return fmt.string(from: date)
        }
        fmt.dateFormat = "yyyy年M月d日"
        return fmt.string(from: date)
    }

    static func convText(_ ms: Int) -> String {
        guard ms > 0 else { return "" }
        let date = Date(timeIntervalSince1970: Double(ms) / 1000)
        let cal = Calendar.current
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        if cal.isDateInToday(date) { fmt.dateFormat = "HH:mm"; return fmt.string(from: date) }
        if cal.isDateInYesterday(date) { return "昨天" }
        fmt.dateFormat = "M/d"
        return fmt.string(from: date)
    }

    static func momentText(_ ms: Int) -> String {
        let diff = Date().timeIntervalSince1970 - Double(ms) / 1000
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(Int(diff / 60))分钟前" }
        if diff < 86400 { return "\(Int(diff / 3600))小时前" }
        if diff < 86400 * 3 { return "\(Int(diff / 86400))天前" }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "M月d日"
        return fmt.string(from: Date(timeIntervalSince1970: Double(ms) / 1000))
    }
}

// MARK: - 通用行

struct CCRow: View {
    var icon: String
    var title: String
    var detail: String? = nil
    var tint: Color = CCTheme.brand
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(tint)
                .frame(width: 26)
            Text(title).font(.system(size: 15))
            Spacer()
            if let d = detail {
                Text(d).font(.system(size: 13)).foregroundColor(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color.secondary.opacity(0.5))
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

// MARK: - 顶部提示

struct CCToast: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundColor(.white)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Color.black.opacity(0.78))
            .clipShape(Capsule())
            .padding(.top, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}

struct AnyShape: Shape {
    private let pathBuilder: (CGRect) -> Path
    init<S: Shape>(_ shape: S) {
        pathBuilder = { rect in shape.path(in: rect) }
    }
    func path(in rect: CGRect) -> Path { pathBuilder(rect) }
}
