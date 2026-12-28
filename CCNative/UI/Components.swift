import SwiftUI

/// 旧版组件里仍被登录页/权限页引用的部分，保留同名兼容实现
enum CCTheme {
    static let brand = CC.green
    static let brandDeep = CC.greenDark
    static let gold = Color(red: 0.83, green: 0.69, blue: 0.38)
    static let emerald = CC.green
    static let bubbleMine = CC.bubbleMe
    static let bubbleOther = CC.bubbleOther
}

/// 官方认证小标：平台官号金色，运营者祖母绿（与网页版语义一致）
struct CCOfficialTag: View {
    var type: String = "platform"
    private var isStaff: Bool { type == "staff" || type == "operator" }
    private var color: Color { isStaff ? CC.green : CC.gold2 }

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 9, weight: .bold))
            Text(isStaff ? "运营" : "官方").font(.system(size: 9, weight: .semibold))
        }
        .foregroundColor(color)
        .padding(.horizontal, 5).padding(.vertical, 2)
        .background(color.opacity(0.14))
        .clipShape(Capsule())
    }
}

/// 会员小标
struct CCVIPTag: View {
    var label: String = "VIP"
    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "crown.fill").font(.system(size: 8, weight: .bold))
            Text(label).font(.system(size: 9, weight: .heavy))
        }
        .foregroundColor(CC.gold2)
        .padding(.horizontal, 5).padding(.vertical, 2)
        .background(CC.gold2.opacity(0.16))
        .clipShape(Capsule())
    }
}

/// 轻提示
struct CCToast: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundColor(.white)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Color.black.opacity(0.78))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .padding(.top, 60)
    }
}

struct AnyShape: Shape {
    private let pathBuilder: (CGRect) -> Path
    init(_ path: @escaping (CGRect) -> Path) { self.pathBuilder = path }
    func path(in rect: CGRect) -> Path { pathBuilder(rect) }
}

extension CCAvatar {
    /// 兼容旧调用：CCAvatar(name:imageURL:index:size:)
    init(name: String, imageURL: String = "", index: Int = 0, size: CGFloat = 44) {
        self.init(url: imageURL, name: name, size: size)
    }
}
