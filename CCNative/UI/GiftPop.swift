import SwiftUI

// MARK: - 好友送礼弹窗（网页 .gift-pop-layer / .gfp-*）
//
// 网页真源：app.css 4348-4600、app.js openGiftPop(9546) + GIFT_BOX_SVG(9544)
// 深色金礼盒卡片：金色光晕 + 虚线圈 + 飘落金点 + 悬浮礼盒 + 送礼人头像（金环+礼徽章）

struct CCGiftNotice: Equatable {
    var isCard: Bool = true
    var fromName: String = "陈亦然"
    var fromAvatarTint: Int? = 6
    var fromAvatarImage: String? = nil
    var days: Int = 30
    var months: Int = 1
    var level: String? = nil
    var expiresAt: Int? = nil
    var note: String? = "生日快乐！这张卡给你续上"
}

private enum GFP {
    static let gold = Color(hexInt: 0xF6D38A)
    static let goldLight = Color(hexInt: 0xFFE7AD)
    static let cardTop = Color(hexInt: 0x272A35)
    static let cardMid = Color(hexInt: 0x1A1C25)
    static let cardBottom = Color(hexInt: 0x101118)
    static let inkGold = Color(hexInt: 0x34220A)
}

struct GiftPopOverlay: View {
    let notice: CCGiftNotice
    var onClose: () -> Void
    /// 主按钮（去卡包激活 / 开心收下）
    var onMain: () -> Void = {}

    @State private var appeared = false
    @State private var spin = false
    @State private var floatUp = false
    @State private var twinkle = false
    @State private var popped = false
    @State private var cardH: CGFloat = 470

    private var isCard: Bool { notice.isCard }
    private var amountText: String {
        isCard ? "\(notice.days) 天会员卡" : "\(notice.months) 个月会员"
    }
    private var subText: String {
        if isCard { return "已放进「我的会员卡」，激活后立刻生效" }
        let parts = [notice.level.map { "当前 \($0)" } ?? "",
                     notice.expiresAt.map { "\(GiftPopOverlay.dayText($0)) 到期" } ?? ""].filter { !$0.isEmpty }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        GeometryReader { geo in
            let narrow = geo.size.width <= 520
            let cardW = min(378, geo.size.width - 40)
            let hpad: CGFloat = narrow ? 18 : 24
            let rad: CGFloat = narrow ? 22 : 24
            let titleSize: CGFloat = narrow ? 18 : 19
            let emSize: CGFloat = narrow ? 21 : 22

            ZStack {
                backdrop
                card(cardW: cardW, hpad: hpad, rad: rad, titleSize: titleSize, emSize: emSize)
                    .opacity(appeared ? 1 : 0)
                    .scaleEffect(appeared ? 1 : 0.93)
                    .offset(y: appeared ? 0 : 20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.timingCurve(0.22, 0.9, 0.28, 1.12, duration: 0.44)) { appeared = true }
            spin = true
            floatUp = true
            twinkle = true
        }
    }

    // MARK: 遮罩：金顶径向光 + 黑 66% + 背景模糊

    private var backdrop: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
            Color(hexInt: 0x07080B).opacity(0.66)
            RadialGradient(colors: [GFP.gold.opacity(0.12), .clear],
                           center: UnitPoint(x: 0.5, y: 0.32),
                           startRadius: 0, endRadius: 280)
        }
        .onTapGesture { onClose() }
    }

    // MARK: 卡片

    private func card(cardW: CGFloat, hpad: CGFloat, rad: CGFloat,
                      titleSize: CGFloat, emSize: CGFloat) -> some View {
        // 内容和装饰分层：装饰走 background，避免 GeometryReader 把卡片撑满整屏
        VStack(spacing: 0) {
            giftWrap
            fromRow.padding(.top, 2).padding(.bottom, 10)
            Text(isCard ? "好友送礼" : "会员礼物")
                .font(.system(size: 10.5, weight: .medium))
                .tracking(3.4)
                .foregroundColor(GFP.gold.opacity(0.85))
                .padding(.bottom, 8)
            titleBlock(titleSize: titleSize, emSize: emSize)
            Text(subText)
                .font(.system(size: 12.5))
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .foregroundColor(.white.opacity(0.52))
                .padding(.bottom, notice.note == nil ? 18 : 0)
            if let note = notice.note, !note.isEmpty {
                Text("「\(note)」")
                    .font(.system(size: 12.5))
                    .lineSpacing(3)
                    .multilineTextAlignment(.center)
                    .foregroundColor(Color(hexInt: 0xFFECC2).opacity(0.92))
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .frame(maxWidth: .infinity)
                    .background(GFP.gold.opacity(0.09))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(GFP.gold.opacity(0.16), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.bottom, 16)
            }
            actions
        }
        .padding(.top, 26)
        .padding(.horizontal, hpad)
        .padding(.bottom, 22)
        .frame(width: cardW)
        .background(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                LinearGradient(stops: [.init(color: GFP.cardTop, location: 0),
                                       .init(color: GFP.cardMid, location: 0.42),
                                       .init(color: GFP.cardBottom, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                decorations(cardW: cardW, cardH: cardH)
            }
            .frame(width: cardW, height: cardH, alignment: .topLeading)
        }
        .background(
            GeometryReader { g in
                Color.clear
                    .onAppear { if g.size.height > 1 { cardH = g.size.height } }
                    .onChange(of: g.size.height) { h in if h > 1 { cardH = h } }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: rad, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: rad, style: .continuous)
            .stroke(GFP.gold.opacity(0.26), lineWidth: 1))
        .overlay(alignment: .topTrailing) { closeButton }
        .shadow(color: .black.opacity(0.58), radius: 37, x: 0, y: 20)
        .shadow(color: GFP.gold.opacity(popped ? 0.35 : 0), radius: popped ? 30 : 0)
    }

    /// 装饰层：光晕 / 虚线环 / 飘落金点
    /// 全部用「相对卡片中心」的偏移定位，避免 GeometryReader / 手动左上角算错位
    private func decorations(cardW: CGFloat, cardH: CGFloat) -> some View {
        ZStack {
            // .gfp-halo：顶部 -70，320×220
            RadialGradient(colors: [GFP.gold.opacity(0.34), GFP.gold.opacity(0.06), .clear],
                           center: .center, startRadius: 0, endRadius: 160)
                .frame(width: 320, height: 220)
                .offset(y: -cardH / 2 + 40)

            // .gfp-ring：top 24，168×168 虚线环
            Circle()
                .strokeBorder(GFP.gold.opacity(0.22),
                              style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .frame(width: 168, height: 168)
                .offset(y: -cardH / 2 + 108)
                .rotationEffect(.degrees(spin ? 360 : 0))
                .animation(.linear(duration: 26).repeatForever(autoreverses: false), value: spin)

            ForEach(Array(GiftPopOverlay.sparkles.enumerated()), id: \.offset) { _, p in
                Circle()
                    .fill(Color(hexInt: 0xFFE7AD))
                    .frame(width: 3, height: 3)
                    .shadow(color: Color(hexInt: 0xFFE2A0).opacity(0.9), radius: 3)
                    .offset(x: cardW * (p.x - 0.5), y: cardH * (p.y - 0.5))
                    .opacity(twinkle ? 0.95 : 0)
                    .scaleEffect(twinkle ? 1 : 0.6)
                    .animation(.easeInOut(duration: 1.7)
                        .repeatForever(autoreverses: true)
                        .delay(p.delay), value: twinkle)
            }
        }
        .frame(width: cardW, height: cardH)
        .allowsHitTesting(false)
    }

    static func dayText(_ ms: Int) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(ms) / 1000))
    }

    static let sparkles: [(x: CGFloat, y: CGFloat, delay: Double)] = [
        (0.12, 0.26, 0.1), (0.22, 0.60, 0.7), (0.31, 0.18, 1.3), (0.45, 0.12, 2.1),
        (0.58, 0.22, 0.4), (0.68, 0.52, 1.8), (0.82, 0.34, 2.6), (0.88, 0.68, 1.1),
        (0.08, 0.44, 2.3), (0.74, 0.12, 0.9)
    ]

    // MARK: 礼盒 122×116（SVG viewBox 120×112）

    private var giftWrap: some View {
        ZStack {
            GiftBoxShape()
                .frame(width: 122, height: 116)
            // .gfp-gift-shine：左上斜向白色高光
            LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
                .frame(width: 26, height: 86)
                .clipShape(Capsule())
                .rotationEffect(.degrees(14))
                .offset(x: -24, y: -4)
                .opacity(0.35)
        }
        .padding(.top, 4).padding(.bottom, 2)
        .offset(y: floatUp ? -7 : 0)
        .animation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true), value: floatUp)
        .offset(y: popped ? -14 : 0)
        .scaleEffect(popped ? 1.08 : 1)
    }

    // MARK: 送礼人头像（金环 + 礼徽章）

    private var fromRow: some View {
        ZStack(alignment: .bottomTrailing) {
            CCAvatar(url: notice.fromAvatarImage,
                     name: notice.fromName,
                     size: 54,
                     radius: 27,
                     tint: notice.fromAvatarTint)
                .overlay(Circle().stroke(Color(hexInt: 0x101118), lineWidth: 2))
                .overlay(Circle().stroke(GFP.gold.opacity(0.75), lineWidth: 1.5).padding(-1))
            Text("礼")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(GFP.inkGold)
                .frame(width: 20, height: 20)
                .background(LinearGradient(colors: [Color(hexInt: 0xFFE8B4), Color(hexInt: 0xE5A63C)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(Circle())
                .overlay(Circle().stroke(Color(hexInt: 0x101118), lineWidth: 1.5))
                .offset(x: 4, y: 3)
        }
        .frame(width: 54, height: 54)
    }

    // MARK: 标题：<b>名字</b> 送了你 / 金色渐变金额

    private func titleBlock(titleSize: CGFloat, emSize: CGFloat) -> some View {
        VStack(spacing: 1) {
            HStack(spacing: 0) {
                Text(notice.fromName).foregroundColor(GFP.goldLight)
                Text(" 送了你")
            }
            .font(.system(size: titleSize, weight: .semibold))
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.8)

            LinearGradient(colors: [Color(hexInt: 0xFFEEC2),
                                    Color(hexInt: 0xF3BF62),
                                    Color(hexInt: 0xE0A13C)],
                           startPoint: .leading, endPoint: .trailing)
                .mask(Text(amountText).font(.system(size: emSize, weight: .bold)))
                .frame(height: emSize * 1.45)
        }
        .padding(.bottom, 8)
    }

    // MARK: 两个胶囊按钮

    private var actions: some View {
        VStack(spacing: 9) {
            Button {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.62)) { popped = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { onMain() }
            } label: {
                Text(isCard ? "去卡包激活" : "开心收下")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(GFP.inkGold)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(LinearGradient(colors: [Color(hexInt: 0xFFE8B4),
                                                       Color(hexInt: 0xF4C46D),
                                                       Color(hexInt: 0xE0A13C)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(Capsule())
                    .shadow(color: Color(hexInt: 0xE2A33C).opacity(0.32), radius: 12, x: 0, y: 10)
            }
            .buttonStyle(.plain)

            Button { onClose() } label: {
                Text(isCard ? "稍后再说" : "查看我的会员")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.74))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Color.white.opacity(0.04))
                    .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var closeButton: some View {
        Button { onClose() } label: {
            CCIconView("i-x", size: 14, color: .white.opacity(0.6))
                .frame(width: 28, height: 28)
                .background(Color.white.opacity(0.07))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(.top, 12)
        .padding(.trailing, 12)
    }
}

// MARK: - 礼盒（按网页 GIFT_BOX_SVG 的 120×112 坐标系逐项还原）

struct GiftBoxShape: View {
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width / 120, g.size.height / 112)
            let ox = (g.size.width - 120 * s) / 2
            let oy = (g.size.height - 112 * s) / 2

            ZStack(alignment: .topLeading) {
                // 落影 ellipse cx60 cy104 rx33 ry5.5
                Ellipse()
                    .fill(GFP.gold.opacity(0.16))
                    .frame(width: 66 * s, height: 11 * s)
                    .offset(x: ox + 27 * s, y: oy + 98.5 * s)

                // 盒身 rect 24/54 72×44 r9，135° 金渐变
                RoundedRectangle(cornerRadius: 9 * s, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hexInt: 0xFFEEC2),
                                                  Color(hexInt: 0xF2C06A),
                                                  Color(hexInt: 0xC07F18)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 72 * s, height: 44 * s)
                    .offset(x: ox + 24 * s, y: oy + 54 * s)

                // 盒盖 rect 20/41 80×18 r8，竖向金渐变
                RoundedRectangle(cornerRadius: 8 * s, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hexInt: 0xFFF3D0), Color(hexInt: 0xDDA23C)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 80 * s, height: 18 * s)
                    .offset(x: ox + 20 * s, y: oy + 41 * s)

                // 竖带 rect 54.5/41 11×57 r3 #B6791A 42%
                RoundedRectangle(cornerRadius: 3 * s, style: .continuous)
                    .fill(Color(hexInt: 0xB6791A).opacity(0.42))
                    .frame(width: 11 * s, height: 57 * s)
                    .offset(x: ox + 54.5 * s, y: oy + 41 * s)

                // 蝴蝶结
                BowShape()
                    .fill(LinearGradient(colors: [Color(hexInt: 0xFFF3D0), Color(hexInt: 0xDDA23C)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 46 * s, height: 30 * s)
                    .offset(x: ox + 37 * s, y: oy + 12 * s)
            }
        }
    }
}

/// SVG: M60 42 c-9-3-23-9-20-18 3-9 16-4 20 7 4-11 17-16 20-7 3 9-11 15-20 18 z
/// 绝对控制点：(60,42) (51,39)(37,33)(40,24) (43,15)(56,20)(60,31) (64,20)(77,15)(80,24) (83,33)(69,39)(60,42)
/// 归一化到 x∈[37,83]、y∈[12,42] 的 46×30 框里
struct BowShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + (x - 37) / 46 * rect.width,
                    y: rect.minY + (y - 12) / 30 * rect.height)
        }
        var path = Path()
        path.move(to: p(60, 42))
        path.addCurve(to: p(40, 24), control1: p(51, 39), control2: p(37, 33))
        path.addCurve(to: p(60, 31), control1: p(43, 15), control2: p(56, 20))
        path.addCurve(to: p(80, 24), control1: p(64, 20), control2: p(77, 15))
        path.addCurve(to: p(60, 42), control1: p(83, 33), control2: p(69, 39))
        path.closeSubpath()
        return path
    }
}
