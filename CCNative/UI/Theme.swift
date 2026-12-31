import SwiftUI
import UIKit

// MARK: - 主题变量（对齐网页版 app.css 的 :root / [data-theme=dark]）

enum CCThemeMode: String, CaseIterable {
    case auto, light, dark
    var label: String {
        switch self {
        case .auto: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
}

enum CCThemeStore {
    static let key = "cc.themeMode"
    static var mode: CCThemeMode {
        get { CCThemeMode(rawValue: UserDefaults.standard.string(forKey: key) ?? "auto") ?? .auto }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
    static var colorScheme: ColorScheme? {
        switch mode {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

private func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(UIColor { tc in
        UIColor(hexInt: tc.userInterfaceStyle == .dark ? dark : light)
    })
}

private extension UIColor {
    convenience init(hexInt: UInt32) {
        let r = CGFloat((hexInt >> 16) & 0xFF) / 255
        let g = CGFloat((hexInt >> 8) & 0xFF) / 255
        let b = CGFloat(hexInt & 0xFF) / 255
        self.init(red: r, green: g, blue: b, alpha: 1)
    }
}

enum CC {
    // 品牌
    static let green = Color(red: 7 / 255, green: 193 / 255, blue: 96 / 255)
    static let greenDark = Color(red: 6 / 255, green: 173 / 255, blue: 86 / 255)
    static let greenSoft = dyn(0xE8F8EF, 0x1A3A29)
    // 底色
    static let bg = dyn(0xEDEDED, 0x0F0F0F)
    static let panel = dyn(0xF7F7F7, 0x191919)
    static let card = dyn(0xFFFFFF, 0x232323)
    static let chatBg = dyn(0xF2F3F5, 0x111111)
    static let inputBg = dyn(0xFFFFFF, 0x1E1E1E)
    // 侧边栏（iPad/桌面）
    static let railBg = dyn(0x2B2B2B, 0x141414)
    static let railFg = dyn(0xB8B8B8, 0x8A8A8A)
    // 文字
    static let text = dyn(0x141414, 0xE9E9E9)
    static let text2 = dyn(0x6B6B6B, 0xA0A0A0)
    static let text3 = dyn(0x9B9B9B, 0x767676)
    // 分隔与交互
    static let line = dyn(0xF0F0F0, 0x2A2A2A)
    static let hover = dyn(0xF5F5F5, 0x2A2A2A)
    static let activeBg = dyn(0xE3E3E3, 0x2A2A2A)
    // 气泡
    static let bubbleMe = dyn(0x95EC69, 0x3EB575)
    static let bubbleMeText = dyn(0x10180C, 0x0D1A10)
    static let bubbleOther = dyn(0xFFFFFF, 0x2A2A2A)
    // 语义色
    static let danger = Color(red: 250 / 255, green: 81 / 255, blue: 81 / 255)
    static let gold1 = Color(red: 246 / 255, green: 211 / 255, blue: 138 / 255)
    static let gold2 = Color(red: 230 / 255, green: 163 / 255, blue: 60 / 255)
    static let vipGold = LinearGradient(colors: [gold1, gold2], startPoint: .topLeading, endPoint: .bottomTrailing)
    // 尺寸
    static let railW: CGFloat = 64
    static let sideW: CGFloat = 304
    static let headH: CGFloat = 54
    static let rSm: CGFloat = 6
    static let rMd: CGFloat = 10
    static let rLg: CGFloat = 14
    // 毛玻璃条
    static let barBg = dyn(0xF9F9FA, 0x171718).opacity(0.92)
}

extension View {
    /// 顶栏/底栏统一的毛玻璃表面
    func ccBar() -> some View {
        self.background(.ultraThinMaterial)
    }

    /// 卡片：白底 + 圆角（对应网页 .card）
    func ccCard(radius: CGFloat = CC.rLg) -> some View {
        self.background(CC.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    func ccShadow() -> some View {
        shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
}

// MARK: - 图标（SF Symbols 作线性图标，统一 1.6pt 视觉重量）

enum CCIcon {
    static func tab(_ name: String) -> String {
        switch name {
        case "chat": return "i-message-circle"
        case "contacts": return "i-users"
        case "discover": return "i-compass"
        case "me": return "i-user-round"
        default: return "circle"
        }
    }
    static func tabFilled(_ name: String) -> String {
        switch name {
        case "chat": return "i-message-circle"
        case "contacts": return "i-users"
        case "discover": return "i-compass"
        case "me": return "i-user-round"
        default: return "circle.fill"
        }
    }
}

// MARK: - 头像

struct CCAvatar: View {
    var url: String?
    var name: String
    var size: CGFloat = 44
    var radius: CGFloat? = nil
    /// 网页版头像色号（服务端 avatar 字段 0…7，对齐 .av0 … .av7 的 145° 渐变）
    var tint: Int? = nil

    init(url: String?, name: String, size: CGFloat = 44, radius: CGFloat? = nil, tint: Int? = nil) {
        self.url = url; self.name = name; self.size = size; self.radius = radius; self.tint = tint
    }

    /// 网页版 app.css 的 8 组头像渐变（--a1 / --a2）
    static let palette: [(UInt32, UInt32)] = [
        (0x5B8FF9, 0x3B6FE0), (0xFFB14A, 0xEF7C2A), (0x07C160, 0x04A24E), (0xF76B8A, 0xE24A72),
        (0x9B8CF5, 0x6C5CE7), (0x35CFC9, 0x12A5A5), (0xFF8F6B, 0xEE5A3C), (0x93A3B5, 0x6B7885)
    ]

    /// 名称哈希兜底：同一昵称永远同一个色号
    private var seedIndex: Int {
        if let t = tint { return abs(t) % CCAvatar.palette.count }
        var h: UInt32 = 0
        for u in name.unicodeScalars { h = h &* 31 &+ u.value }
        return Int(h % UInt32(CCAvatar.palette.count))
    }

    private var corner: CGFloat { radius ?? size * 0.22 }

    var body: some View {
        Group {
            if let u = url, !u.isEmpty, let img = CCImageStore.shared.cached(u) {
                Image(uiImage: img).resizable().scaledToFill()
            } else if let u = url, !u.isEmpty, let real = URL(string: CCImageStore.absolute(u)) {
                AsyncImage(url: real) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else { fallback }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }

    private var seedPair: (UInt32, UInt32) { CCAvatar.palette[seedIndex] }

    private var fallback: some View {
        ZStack {
            LinearGradient(colors: [Color(UIColor(hexInt: seedPair.0)), Color(UIColor(hexInt: seedPair.1))],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(String(name.prefix(1)))
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundColor(.white)
        }
    }
}

// MARK: - 小红点 / 未读

struct CCBadge: View {
    var count: Int
    var dot: Bool = false

    var body: some View {
        if count <= 0 && !dot {
            EmptyView()
        } else if dot {
            Circle().fill(CC.danger).frame(width: 9, height: 9)
        } else {
            Text(count > 99 ? "99+" : "\(count)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, count > 9 ? 5 : 0)
                .frame(minWidth: 17, minHeight: 17)
                .background(Capsule().fill(CC.danger))
        }
    }
}

// MARK: - 通用页面骨架

struct CCPageHeader<Trailing: View>: View {
    var title: String
    var subtitle: String? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 8) {
            if let onBack {
                Button(action: onBack) {
                    CCIconView("chevron.left", size: 19, color: CC.text)
                        .frame(width: 34, height: 34)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 16.5, weight: .semibold)).foregroundColor(CC.text)
                if let subtitle {
                    Text(subtitle).font(.system(size: 11)).foregroundColor(CC.text3)
                }
            }
            Spacer(minLength: 6)
            trailing()
        }
        .padding(.horizontal, 12)
        .frame(height: CC.headH)
        .ccBar()
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)
    }
}

extension CCPageHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, onBack: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, onBack: onBack) { EmptyView() }
    }
}

/// 列表分组容器
struct CCGroup<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title).font(.system(size: 13)).foregroundColor(CC.text3).padding(.horizontal, 16)
            }
            VStack(spacing: 0) { content() }
                .ccCard()
                .padding(.horizontal, 12)
            if let footer {
                Text(footer).font(.system(size: 12)).foregroundColor(CC.text3)
                    .padding(.horizontal, 16).padding(.top, 2)
            }
        }
    }
}

/// 通用行
struct CCRow: View {
    var icon: String? = nil
    var iconColor: Color = CC.green
    var title: String
    var subtitle: String? = nil
    var detail: String? = nil
    var chevron: Bool = true
    var danger: Bool = false
    var action: (() -> Void)? = nil

    var body: some View {
        Button {
            action?()
        } label: {
            HStack(spacing: 12) {
                if let icon {
                    CCIconView(icon, size: 20)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(danger ? CC.danger : iconColor)
                        .frame(width: 26)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 16)).foregroundColor(danger ? CC.danger : CC.text)
                    if let subtitle {
                        Text(subtitle).font(.system(size: 12)).foregroundColor(CC.text3)
                    }
                }
                Spacer(minLength: 8)
                if let detail {
                    Text(detail).font(.system(size: 14)).foregroundColor(CC.text3).lineLimit(1)
                }
                if chevron {
                    CCIconView("chevron.right", size: 13, color: CC.text3.opacity(0.8))
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(CCRowButtonStyle())
    }
}

struct CCRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(configuration.isPressed ? CC.hover : Color.clear)
    }
}

/// 分割线
struct CCDivider: View {
    var inset: CGFloat = 14
    var body: some View {
        Rectangle().fill(CC.line).frame(height: 0.5).padding(.leading, inset)
    }
}

/// 空状态
struct CCEmptyView: View {
    var icon: String = "tray"
    var text: String
    var body: some View {
        VStack(spacing: 10) {
            CCIconView(icon, size: 34, color: CC.text3)
            Text(text).font(.system(size: 14)).foregroundColor(CC.text3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 时间格式化（对齐网页：今天 HH:mm / 昨天 / 星期 / 日期）

enum CCTime {
    static func short(_ ms: Int) -> String {
        guard ms > 0 else { return "" }
        let d = Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
        let cal = Calendar.current
        if cal.isDateInToday(d) {
            let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: d)
        }
        if cal.isDateInYesterday(d) { return "昨天" }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: Date())).day ?? 0
        if days < 7 {
            let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "EEEE"
            return f.string(from: d)
        }
        let f = DateFormatter(); f.dateFormat = "yyyy/M/d"; return f.string(from: d)
    }

    /// 对齐网页版 chatTime()：今天 HH:mm / 昨天 HH:mm / 今年 M月D日 HH:mm / 往年 YYYY年M月D日 HH:mm
    static func chat(_ ms: Int) -> String {
        guard ms > 0 else { return "" }
        let d = Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
        let cal = Calendar.current
        let hm = String(format: "%02d:%02d", cal.component(.hour, from: d), cal.component(.minute, from: d))
        if cal.isDateInToday(d) { return hm }
        if cal.isDateInYesterday(d) { return "昨天 " + hm }
        let f = DateFormatter()
        if cal.component(.year, from: d) == cal.component(.year, from: Date()) {
            f.dateFormat = "M月d日"
        } else {
            f.dateFormat = "yyyy年M月d日"
        }
        return f.string(from: d) + " " + hm
    }

    static func full(_ ms: Int) -> String {
        let d = Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
        let f = DateFormatter(); f.dateFormat = "yyyy年M月d日 HH:mm"
        return f.string(from: d)
    }
}

extension Color {
    init(hexInt v: UInt32) {
        self = Color(UIColor(hexInt: v))
    }
}
