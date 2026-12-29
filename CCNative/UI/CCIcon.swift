import SwiftUI

/// 网页版图标集（icons-merged.svg，65+ 个 lucide 风格线性图标）已转成矢量 PDF 资源，
/// 这里做「SF Symbol 名 → web 图标名」的映射，保证界面按钮图标与网页版是同一套图形。
enum CCIconMap {
    static func asset(_ name: String) -> String {
        let raw = name.trimmingCharacters(in: .whitespaces)
        if raw.hasPrefix("i-") { return raw }
        if let hit = table[raw] { return hit }
        let base = raw.replacingOccurrences(of: ".fill", with: "")
        if let hit = table[base] { return hit }
        let noCircle = base.replacingOccurrences(of: ".circle", with: "")
        if let hit = table[noCircle] { return hit }
        if let hit = table[String(base.split(separator: ".").first ?? "")] { return hit }
        return "i-circle"
    }

    static let table: [String: String] = [
        // 导航 / 通用
        "chevron.left": "i-chevron-left",
        "chevron.right": "i-chevron-right",
        "chevron.down": "i-chevron-down",
        "chevron.up": "i-chevron-down",
        "xmark": "i-x",
        "xmark.circle": "i-x",
        "plus": "i-plus",
        "plus.circle": "i-circle-plus",
        "minus": "i-minus",
        "minus.circle": "i-minus",
        "ellipsis": "i-more-horizontal",
        "ellipsis.circle": "i-more-horizontal",
        "line.3.horizontal": "i-more-horizontal",
        "magnifyingglass": "i-search",
        "magnifyingglass.circle": "i-search",
        "checkmark": "i-check",
        "checkmark.circle": "i-check",
        "checkmark.seal": "i-check-check",
        "arrow.clockwise": "i-refresh-cw",
        "arrow.triangle.2.circlepath": "i-refresh-cw",
        "arrow.down": "i-download",
        "arrow.down.circle": "i-download",
        "arrow.up.circle": "i-send-horizontal",
        "arrow.left.arrow.right": "i-transfer",
        "arrow.left.arrow.right.circle": "i-transfer",
        "arrow.uturn.backward": "i-undo",
        "undo": "i-undo",
        "rectangle.portrait.and.arrow.right": "i-log-out",
        "rectangle.portrait.and.arrow.left": "i-log-in",
        "square.and.arrow.up": "i-download",
        "trash": "i-trash-2",
        "pencil": "i-pencil",
        "square.and.pencil": "i-pencil",
        "doc.on.doc": "i-copy",
        "doc.text": "i-message-square",
        "list.bullet": "i-layout-grid",
        "list.bullet.rectangle": "i-layout-grid",
        "info.circle": "i-info",
        "exclamationmark.triangle": "i-alert-triangle",
        "exclamationmark.circle": "i-alert-triangle",
        "flag": "i-flag",
        "ban": "i-ban",
        "clock": "i-clock",
        "eye": "i-eye",
        "eye.slash": "i-eye-off",
        "key.horizontal": "i-key-round",
        "keyboard": "i-keyboard",
        "wifi": "i-wifi",
        "iphone": "i-smartphone",
        "desktopcomputer": "i-monitor",
        "internaldrive": "i-download",
        "building.2": "i-info",
        "envelope": "i-at-sign",
        "number": "i-hash",
        "circle": "i-circle",
        // 聊天 / 消息
        "bubble.left.and.bubble.right": "i-messages-square",
        "bubble.left": "i-message-circle",
        "bubble.right": "i-message-square",
        "text.bubble": "i-message-square",
        "message": "i-message-circle",
        "paperplane": "i-send-horizontal",
        "play.circle": "i-mic",
        "message.circle": "i-circle-plus",
        "send": "i-send-horizontal",
        "paperclip": "i-paperclip",
        "face.smiling": "i-smile",
        "smiley": "i-smile",
        "laugh": "i-laugh",
        "waveform": "i-mic",
        "waveform.circle": "i-mic",
        "mic": "i-mic",
        "video": "i-video",
        "phone": "i-phone",
        "phone.fill": "i-phone",
        "at": "i-at-sign",
        "at.sign": "i-at-sign",
        // 联系人
        "person": "i-user-round",
        "person.crop.circle": "i-user-round",
        "person.fill": "i-user-round",
        "person.3": "i-users",
        "person.2": "i-users",
        "person.badge.plus": "i-user-round-plus",
        "person.text.rectangle": "i-user-round",
        "person.crop.rectangle": "i-user-round",
        "square.and.pencil.person": "i-user-edit",
        "person.crop.circle.badge.plus": "i-user-plus",
        // 发现 / 功能
        "safari": "i-compass",
        "compass": "i-compass",
        "location": "i-map-pin",
        "location.circle": "i-map-pin",
        "location.slash": "i-map-pin",
        "mappin": "i-map-pin",
        "mappin.circle": "i-map-pin",
        "gamecontroller": "i-gamepad",
        "gift": "i-gift",
        "sparkles": "i-sparkles",
        "qrcode": "i-qr-code",
        "qrcode.viewfinder": "i-qr-code",
        "viewfinder": "i-qr-code",
        "photo": "i-image",
        "photo.on.rectangle": "i-image",
        "photo.on.rectangle.angled": "i-moments",
        "photo.badge.plus": "i-image-plus",
        "camera": "i-camera",
        "heart": "i-heart",
        "dot.radiowaves.left.and.right": "i-message-circle",
        "bell.and.waves.left.and.right": "i-bell",
        "bell": "i-bell",
        "megaphone": "i-bell",
        "trophy": "i-crown",
        // 钱 / 会员
        "yensign.circle": "i-hongbao",
        "yensign": "i-hongbao",
        "creditcard": "i-wallet",
        "wallet.pass": "i-wallet",
        "crown": "i-crown",
        "rectangle.stack": "i-ticket",
        "ticket": "i-ticket",
        // 设置 / 安全
        "gearshape": "i-settings",
        "gear": "i-settings",
        "lock": "i-shield-check",
        "lock.shield": "i-shield-check",
        "hand.raised": "i-shield-check",
        "shield": "i-shield-check",
        "circle.lefthalf.filled": "i-moon",
        "moon": "i-moon",
        "sun.max": "i-sun",
        "sun": "i-sun",
    ]
}

/// 与网页版一致的线性图标（矢量 PDF，按 size 缩放，描边随尺寸等比变化，和 web 的 24×24 viewBox 行为相同）
struct CCIconView: View {
    var sf: String
    var size: CGFloat = 20
    var color: Color? = nil
    var opacity: Double = 1

    init(_ sf: String, size: CGFloat = 20, color: Color? = nil, opacity: Double = 1) {
        self.sf = sf
        self.size = size
        self.color = color
        self.opacity = opacity
    }

    var body: some View {
        Image(CCIconMap.asset(sf))
            .renderingMode(.template)
            .resizable()
            .interpolation(.high)
            .antialiased(true)
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color ?? CC.text2)
            .opacity(opacity)
    }
}

/// 图标 + 文案并排（发现页/我的页那种行内图标）
struct CCIconLabel: View {
    var sf: String
    var text: String
    var size: CGFloat = 20
    var color: Color = CC.text
    var iconColor: Color? = nil

    var body: some View {
        HStack(spacing: 10) {
            CCIconView(sf, size: size, color: iconColor ?? color)
            Text(text).font(.system(size: 15)).foregroundColor(color)
        }
    }
}
