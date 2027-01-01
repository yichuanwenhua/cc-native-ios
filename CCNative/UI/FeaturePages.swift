import SwiftUI
import PhotosUI
import UIKit
import CoreLocation
import CoreImage

// MARK: - 个人主页

@MainActor
struct ProfilePage: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var userId: String
    var onBack: () -> Void

    @State private var user: CCUser? = nil
    @State private var isFriend = false
    @State private var loading = true
    @State private var showRemark = false
    @State private var showReport = false

    private var isMe: Bool { userId == engine.myId }

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "个人主页", onBack: onBack) {
                if !isMe, let u = user {
                    Button { showRemark = true } label: {
                        CCIconView("i-user-edit", size: 19, color: CC.text2)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .id(u.id)
                }
            }
            ScrollView {
                VStack(spacing: 14) {
                    coverCard
                    infoCard
                    if !isMe {
                        actionCard
                    } else {
                        CCGroup {
                            CCRow(icon: "i-pencil", title: "编辑资料") { nav.push(.editProfile) }
                            CCDivider()
                            CCRow(icon: "i-qr-code", title: "我的二维码") { nav.push(.scan) }
                        }
                    }
                }
                .padding(.vertical, 12)
            }
            .sheet(isPresented: $showRemark) {
                if let u = user {
                    RemarkSheet(user: u) { Task { await load() } }
                        .presentationDetents([.height(280)])
                }
            }
            .sheet(isPresented: $showReport) {
                if let u = user {
                    ReportSheet(user: u)
                        .presentationDetents([.large])
                }
            }
        }
        .background(CC.bg)
        .task { await load() }
    }

    private var coverCard: some View {
        VStack(spacing: 0) {
            // 封面只有背景，头像压在封底并探出 1/3（网页版 .pf-cover）
            LinearGradient(colors: [Color(red: 0.03, green: 0.16, blue: 0.15), CC.green.opacity(0.75)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .frame(height: 120)
                .overlay(alignment: .bottomLeading) {
                    CCAvatar(url: user?.avatarImage, name: user?.displayName ?? "用户", size: 66, radius: 12)
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.75), lineWidth: 1.6))
                        .padding(.leading, 16)
                        .offset(y: 33)
                }

            VStack(alignment: .leading, spacing: 6) {
                // 昵称贴着头像右侧，与 CC 号上下两行
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(user?.displayName ?? "用户")
                            .font(.system(size: 18, weight: .semibold)).foregroundColor(CC.text)
                        if user?.isVIP == true { CCVIPTag() }
                        if user?.isOfficialAccount == true { CCOfficialTag(type: user?.officialTypeValue ?? "platform") }
                    }
                    Text("CC号 \(user?.account ?? "")")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                }
                .padding(.leading, 94)

                VStack(alignment: .leading, spacing: 6) {
                    Text(user?.signature?.isEmpty == false ? (user?.signature ?? "") : "这个人很懒，什么都没写")
                        .font(.system(size: 13)).foregroundColor(CC.text2)
                    if let r = user?.region, !r.isEmpty {
                        Text(r).font(.system(size: 11)).foregroundColor(CC.text3)
                    }
                }
                .padding(.leading, 16)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 40).padding(.trailing, 16).padding(.bottom, 14)
        }
        .ccCard()
        .padding(.horizontal, 12)
    }

    private var infoCard: some View {
        CCGroup(title: "资料") {
            CCRow(icon: "number", title: "CC 号", detail: user?.account ?? "", chevron: false)
            CCDivider()
            CCRow(icon: "person.text.rectangle", title: "备注", detail: isFriend ? "已是好友" : "非好友", chevron: false)
            CCDivider()
            CCRow(icon: "clock", title: "注册时间",
                  detail: user?.createdAt.map { CCTime.full($0) } ?? "—", chevron: false)
        }
    }

    private var actionCard: some View {
        VStack(spacing: 10) {
            Button {
                let convId = "d:" + [engine.myId, userId].sorted().joined(separator: ":")
                engine.ensureConversation(convId: convId)
                nav.select(convId)
            } label: {
                Text("发消息")
                    .font(.system(size: 16, weight: .medium)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(CC.green)
                    .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
            }
            // 语音通话：网页版把「送会员」的位置改成了音频通话
            if isFriend, let u = user, u.officialType != "platform" {
                Button { CallManager.shared.start(with: u) } label: {
                    HStack(spacing: 6) {
                        CCIconView("i-phone", size: 16, color: CC.greenDark)
                        Text("语音通话").font(.system(size: 13.5, weight: .medium)).foregroundColor(CC.greenDark)
                    }
                    .frame(maxWidth: .infinity).frame(height: 40)
                    .background(CC.greenSoft)
                    .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                Button { showRemark = true } label: {
                    Text("设置备注")
                        .font(.system(size: 13.5, weight: .medium)).foregroundColor(CC.text2)
                        .frame(maxWidth: .infinity).frame(height: 38)
                        .background(CC.inputBg)
                        .overlay(RoundedRectangle(cornerRadius: CC.rMd).stroke(CC.line, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                }
                .buttonStyle(.plain)
                Button { showReport = true } label: {
                    Text("举报")
                        .font(.system(size: 13.5, weight: .medium)).foregroundColor(CC.danger)
                        .frame(maxWidth: .infinity).frame(height: 38)
                        .background(CC.danger.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            if !isFriend {
                Button {
                    Task {
                        do {
                            try await CCAPI.shared.addFriendRequest(userId: userId)
                            engine.toast = "好友申请已发送"
                        } catch { engine.toast = error.localizedDescription }
                    }
                } label: {
                    Text("加为好友")
                        .font(.system(size: 16, weight: .medium)).foregroundColor(CC.green)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(CC.greenSoft)
                        .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                }
            }
        }
        .padding(.horizontal, 12)
    }

    private func load() async {
        if let f = engine.friends.first(where: { $0.id == userId }) {
            user = f; isFriend = true
        }
        do {
            let r = try await CCAPI.shared.profile(userId: userId)
            if let u = r.user { user = u }
            if let f = r.isFriend { isFriend = f }
        } catch {
            if user == nil { engine.toast = error.localizedDescription }
        }
        loading = false
    }
}

// MARK: - 会员中心

@MainActor
struct VipCenterPage: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var onBack: () -> Void
    @State private var state: CCVipResp? = nil
    @State private var busy = false
    @State private var showGift = false
    @State private var rainbowOn = false

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "会员中心", onBack: onBack)
            ScrollView {
                VStack(spacing: 14) {
                    headerCard
                    balanceBar
                    plansSection
                    minisSection
                    benefitsSection
                    rainbowRow
                    footNote
                    historySection
                }
                .padding(.vertical, 12)
            }
            dock
        }
        .background(CC.bg)
        .sheet(isPresented: $showGift) {
            VipGiftSheet().presentationDetents([.large])
        }
        .task { await load() }
    }

    /// 我的会员卡 / 赠送好友（网页版 .vipx-minis）
    private var minisSection: some View {
        HStack(spacing: 8) {
            Button { nav.push(.cards) } label: { mini(icon: "i-gift", title: "我的会员卡", sub: "激活或送给好友", alt: false) }
                .buttonStyle(.plain)
            Button { showGift = true } label: { mini(icon: "i-send-horizontal", title: "赠送好友", sub: "把时长当作礼物", alt: true) }
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
    }

    private func mini(icon: String, title: String, sub: String, alt: Bool) -> some View {
        HStack(spacing: 9) {
            CCIconView(icon, size: 19, color: alt ? CC.gold2 : CC.green)
                .frame(width: 34, height: 34)
                .background((alt ? CC.gold2 : CC.green).opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(CC.text)
                Text(sub).font(.system(size: 10.5)).foregroundColor(CC.text3).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).frame(maxWidth: .infinity).frame(height: 52)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// 黑金会员卡：与网页版 .vipx-pass 同结构（品牌行 / 状态点 / 等级 / 卡号 / 三列信息 / 进度条 / 提示）
    private var headerCard: some View {
        let active = state?.vip?.active == true
        let exp = state?.vip?.expireAt ?? 0
        let left = active && exp > 0 ? max(0, Int(ceil(Double(exp) / 1000.0 - Date().timeIntervalSince1970) / 86400)) : 0
        let benCount = (state?.benefits?.count ?? 0) > 0 ? (state?.benefits?.count ?? 6) : 6
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                HStack(spacing: 5) {
                    CCIconView("i-crown", size: 15, color: CC.gold1)
                    Text("CC").font(.system(size: 12.5, weight: .heavy)).foregroundColor(CC.gold1).tracking(1)
                    Text("MEMBERSHIP").font(.system(size: 10, weight: .semibold)).foregroundColor(CC.gold1.opacity(0.75)).tracking(1.6)
                }
                Spacer()
                HStack(spacing: 5) {
                    Circle().fill(active ? Color(red: 0.35, green: 0.95, blue: 0.6) : Color.white.opacity(0.35))
                        .frame(width: 6, height: 6)
                    Text(active ? "生效中" : "未开通")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(active ? 0.85 : 0.55))
                }
                .padding(.horizontal, 9).frame(height: 22)
                .background(Color.white.opacity(0.10)).clipShape(Capsule())
            }

            Text(active ? (state?.vip?.label?.isEmpty == false ? (state?.vip?.label ?? "CC 会员") : "CC 会员") : "CC 会员")
                .font(.system(size: 26, weight: .bold)).foregroundColor(.white)
                .padding(.top, 16)

            Text("NO. \(vipCardNo(engine.me?.account))")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundColor(CC.gold1.opacity(0.7)).tracking(1.2)
                .padding(.top, 4)

            HStack(alignment: .top, spacing: 0) {
                vipCell("有效期至", active && exp > 0 ? vipDay(exp) : "—")
                vipCell("剩余", active ? "\(left) 天" : "—")
                vipCell("可享权益", "\(benCount) 项")
            }
            .padding(.top, 16)

            // 进度条：已用天数比例，与网页版 vipProgress 一致（默认满格代表当前周期）
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12))
                    Capsule().fill(LinearGradient(colors: [CC.gold1, CC.gold2], startPoint: .leading, endPoint: .trailing))
                        .frame(width: active ? max(6, g.size.width * 0.62) : 0)
                }
            }
            .frame(height: 4)
            .padding(.top, 16)

            Text(active
                 ? (left <= 7 ? "会员即将到期，续费可继续保留全部权益" : "权益生效中，续费时长会累加到到期时间之后")
                 : "开通后立即生效 · 仅支持钱包余额支付 · 时长自动累加")
                .font(.system(size: 11)).foregroundColor(.white.opacity(0.5))
                .padding(.top, 10)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                LinearGradient(colors: [Color(red: 0.09, green: 0.09, blue: 0.11),
                                        Color(red: 0.16, green: 0.14, blue: 0.11)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [CC.gold2.opacity(0.28), .clear],
                               center: .init(x: 0.15, y: 0.05), startRadius: 2, endRadius: 260)
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: CC.rLg + 4, style: .continuous)
                .stroke(LinearGradient(colors: [CC.gold1.opacity(0.55), CC.gold2.opacity(0.15)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8)
        )
        .clipShape(RoundedRectangle(cornerRadius: CC.rLg + 4, style: .continuous))
        .padding(.horizontal, 12)
    }

    private func vipCardNo(_ acc: String?) -> String {
        let raw = (acc ?? "").trimmingCharacters(in: .whitespaces)
        guard !raw.isEmpty else { return "—" }
        var out = ""; var i = 0
        for ch in raw {
            if i > 0 && i % 4 == 0 { out.append(" ") }
            out.append(ch); i += 1
        }
        return out
    }

    private func vipDay(_ ms: Int) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy/M/d"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(ms) / 1000))
    }

    private func vipCell(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 10)).foregroundColor(.white.opacity(0.42)).tracking(0.6)
            Text(value).font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 钱包余额条（网页版 .vipx-bal）
    private var balanceBar: some View {
        Button { nav.push(.wallet) } label: {
            HStack(spacing: 10) {
                CCIconView("i-wallet", size: 18, color: CC.green)
                    .frame(width: 34, height: 34)
                    .background(CC.green.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("钱包余额").font(.system(size: 11)).foregroundColor(CC.text3)
                    Text(String(format: "¥%.2f", (state?.balance ?? 0) / 100))
                        .font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
                }
                Spacer()
                HStack(spacing: 2) {
                    Text("去钱包").font(.system(size: 12)).foregroundColor(CC.text3)
                    CCIconView("i-chevron-right", size: 11, color: CC.text3)
                }
            }
            .padding(.horizontal, 12).frame(height: 62)
            .background(CC.card)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 12)
        }
        .buttonStyle(CCRowButtonStyle())
    }

    private var subtitle: String {
        if state?.vip?.active == true {
            if let exp = state?.vip?.expireAt { return "有效期至 \(CCTime.full(exp))" }
            return "专属会员标 · 炫彩昵称 · 7 天漫游"
        }
        return "开通后解锁专属标识、7 天漫游与炫彩昵称"
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 10)).foregroundColor(.white.opacity(0.8))
            Text(value).font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
        }
    }

    @State private var pickMonths: Int = 1

    private var plansSection: some View {
        let plans = state?.plans ?? []
        let cur = plans.first(where: { ($0.months ?? 1) == pickMonths }) ?? plans.first
        let active = state?.vip?.active == true
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(active ? "续费会员" : "选择套餐")
                    .font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
                Text(active ? "续费立即延长到期时间" : "随时可用，权益马上生效")
                    .font(.system(size: 11.5)).foregroundColor(CC.text3)
            }
            .padding(.horizontal, 14)

            HStack(spacing: 8) {
                ForEach(plans) { p in
                    planCard(p, selected: (p.months ?? 1) == (cur?.months ?? 1))
                }
            }
            .padding(.horizontal, 12)

            if plans.isEmpty {
                Text("暂无可购买套餐")
                    .font(.system(size: 12.5)).foregroundColor(CC.text3)
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
            }
        }
    }

    private func planCard(_ p: CCVipPlan, selected: Bool) -> some View {
        let months = p.months ?? 1
        let price = (p.price ?? 0) / 100
        let best = months == 12
        let avg = price / Double(max(months, 1))
        return Button {
            pickMonths = months
        } label: {
            VStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(months)").font(.system(size: 21, weight: .bold))
                        .foregroundColor(selected ? CC.gold2 : CC.text)
                    Text("个月").font(.system(size: 10)).foregroundColor(CC.text3)
                }
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("¥").font(.system(size: 10, weight: .medium)).foregroundColor(CC.text3)
                    Text(String(format: "%.0f", price))
                        .font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                }
                Text("月均 ¥\(String(format: "%.1f", avg))")
                    .font(.system(size: 10)).foregroundColor(CC.text3)
            }
            .frame(maxWidth: .infinity).frame(height: 86)
            .background(selected ? CC.gold1.opacity(0.16) : CC.card)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? CC.gold2 : CC.line, lineWidth: selected ? 1.4 : 0.8)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if best {
                    Text("最划算").font(.system(size: 9, weight: .bold)).foregroundColor(.white)
                        .padding(.horizontal, 6).frame(height: 16)
                        .background(CC.gold2)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .offset(x: 3, y: -7)
                }
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    CCIconView("i-check", size: 11, color: .white)
                        .frame(width: 16, height: 16)
                        .background(CC.green).clipShape(Circle())
                        .padding(5)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var currentPlan: CCVipPlan? {
        let plans = state?.plans ?? []
        return plans.first(where: { ($0.months ?? 1) == pickMonths }) ?? plans.first
    }

    private func expiryText(_ months: Int) -> String {
        let active = state?.vip?.active == true
        let exp = state?.vip?.expireAt ?? 0
        let baseMs = (active && exp > 0) ? exp : Int(Date().timeIntervalSince1970 * 1000)
        return vipDay(baseMs + months * 30 * 86400000)
    }

    /// 炫彩昵称（网页版 .vipx-rainbow）
    private var rainbowRow: some View {
        let active = state?.vip?.active == true
        return HStack(spacing: 10) {
            CCIconView("i-sparkles", size: 18, color: active ? CC.gold2 : CC.text3)
                .frame(width: 34, height: 34)
                .background((active ? CC.gold2 : CC.text3).opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("炫彩昵称").font(.system(size: 13.5, weight: .semibold)).foregroundColor(CC.text)
                Text(active ? "昵称显示流动渐变，列表和主页同步生效" : "开通会员后可用")
                    .font(.system(size: 10.5)).foregroundColor(CC.text3)
            }
            Spacer(minLength: 0)
            Toggle("", isOn: Binding(
                get: { rainbowOn },
                set: { v in setRainbow(v) }
            ))
            .labelsHidden()
            .tint(CC.green)
            .disabled(!active)
        }
        .padding(.horizontal, 14).frame(height: 62)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 12)
        .opacity(active ? 1 : 0.7)
    }

    private var footNote: some View {
        Text("会员属于虚拟服务，开通后不支持退款；零钱只能由平台在后台充值，用户端不提供自助充值。")
            .font(.system(size: 11)).foregroundColor(CC.text3)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18).padding(.top, 2)
    }

    /// 底部结算栏（网页版 .vipx-dock）
    private var dock: some View {
        let plan = currentPlan
        let active = state?.vip?.active == true
        let price = (plan?.price ?? 0) / 100
        let short = (state?.balance ?? 0) < (plan?.price ?? 0)
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan == nil ? "—" : String(format: "¥%.0f", price))
                        .font(.system(size: 20, weight: .heavy)).foregroundColor(CC.text)
                    Text((active ? "续费后有效期至 " : "开通后有效期至 ") + expiryText(plan?.months ?? 1))
                        .font(.system(size: 10.5)).foregroundColor(CC.text3)
                    if short {
                        Text("钱包余额 ¥\(String(format: "%.2f", (state?.balance ?? 0) / 100))，不足")
                            .font(.system(size: 10.5)).foregroundColor(CC.danger)
                    }
                }
                Spacer(minLength: 0)
                Button {
                    if let p = plan { purchase(p) }
                } label: {
                    Text(active ? "立即续费" : "立即开通")
                        .font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                        .frame(width: 122, height: 44)
                        .background(LinearGradient(colors: [CC.green, CC.green.opacity(0.84)],
                                                   startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(plan == nil || busy)
                .opacity(plan == nil ? 0.5 : 1)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .top)
    }

    private func setRainbow(_ on: Bool) {
        let prev = rainbowOn
        rainbowOn = on
        Task {
            do {
                let _: CCEmpty = try await CCAPI.shared.call("/vip/rainbow", method: "POST",
                                                             body: ["on": on], as: CCEmpty.self)
            } catch {
                rainbowOn = prev
                engine.toast = error.localizedDescription
            }
        }
    }

    private var benefitsSection: some View {
        CCGroup(title: "会员权益") {
            let items = state?.benefits ?? []
            if items.isEmpty {
                Text("漫游 7 天 · 专属会员标 · 炫彩昵称 · 会员特权")
                    .font(.system(size: 13)).foregroundColor(CC.text3)
                    .frame(maxWidth: .infinity).padding(.vertical, 18)
            }
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 10) {
                    CCIconView("i-check-check", size: 16, color: CC.green)
                        .font(.system(size: 13)).foregroundColor(CC.gold2)
                    Text(LegalPage.flatten(item))
                        .font(.system(size: 13)).foregroundColor(CC.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(.horizontal, 14).padding(.vertical, 9)
            }
        }
    }

    private var historySection: some View {
        Group {
            if let h = state?.history, !h.isEmpty {
                CCGroup(title: "开通记录") {
                    ForEach(Array(h.prefix(20).enumerated()), id: \.offset) { _, item in
                        Text(LegalPage.flatten(item))
                            .font(.system(size: 12)).foregroundColor(CC.text2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                    }
                }
            }
        }
    }

    private func load() async {
        #if targetEnvironment(simulator)
        if CCSimDemo.on {
            state = CCSimDemo.vip()
            rainbowOn = state?.vip?.rainbow ?? false
            return
        }
        #endif
        do {
            state = try await CCAPI.shared.vip()
            rainbowOn = state?.vip?.rainbow ?? false
        }
        catch { engine.toast = error.localizedDescription }
    }

    private func purchase(_ p: CCVipPlan) {
        busy = true
        Task {
            do {
                _ = try await CCAPI.shared.call("/vip/purchase", method: "POST",
                                                body: ["id": p.id, "planId": p.id], as: CCEmpty.self)
                await load()
                engine.toast = "开通成功"
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 钱包（对齐网页版 .w2）

@MainActor
struct WalletPage: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var onBack: () -> Void
    @State private var balance: Double = 0
    @State private var txns: [CCWalletTxn] = []
    @State private var loading = true
    @State private var filter = "all"
    @State private var showHelp = false

    private var income: Double {
        txns.reduce(0) { $0 + ((($1.amount ?? 0) > 0) ? ($1.amount ?? 0) : 0) }
    }
    private var spend: Double {
        txns.reduce(0) { $0 - ((($1.amount ?? 0) < 0) ? ($1.amount ?? 0) : 0) }
    }
    private var shown: [CCWalletTxn] {
        txns.filter {
            let a = $0.amount ?? 0
            return filter == "all" ? true : (filter == "in" ? a > 0 : a < 0)
        }
    }

    private func money(_ cents: Double) -> String { String(format: "%.2f", cents / 100) }

    private func monthKey(_ at: Int?) -> String {
        guard let at, at > 0 else { return "" }
        let d = Date(timeIntervalSince1970: TimeInterval(at) / 1000)
        let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "yyyy-MM"
        return f.string(from: d)
    }
    private func monthLabel(_ at: Int?) -> String {
        guard let at, at > 0 else { return "" }
        let d = Date(timeIntervalSince1970: TimeInterval(at) / 1000)
        let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "yyyy年M月"
        return f.string(from: d)
    }

    private struct WalletMonth: Identifiable {
        var id: String
        var label: String
        var items: [CCWalletTxn] = []
        var income: Double = 0
        var spend: Double = 0
    }

    private var monthGroups: [WalletMonth] {
        var out: [WalletMonth] = []
        for t in shown {
            let k = monthKey(t.at)
            if out.last?.id != k {
                out.append(WalletMonth(id: k, label: monthLabel(t.at)))
            }
            let i = out.count - 1
            out[i].items.append(t)
            let a = t.amount ?? 0
            if a > 0 { out[i].income += a } else { out[i].spend -= a }
        }
        return out
    }

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "钱包", onBack: onBack)
            ScrollView {
                VStack(spacing: 12) {
                    hero
                    acts
                    head
                    if monthGroups.isEmpty {
                        Text(loading ? "加载中…" : (filter == "all" ? "还没有零钱明细，领到体验金或收到红包后会显示在这里" : "这个分类下暂时没有记录"))
                            .font(.system(size: 13)).foregroundColor(CC.text3)
                            .frame(maxWidth: .infinity).padding(.vertical, 30)
                    } else {
                        ForEach(monthGroups) { g in
                            VStack(spacing: 0) {
                                HStack(spacing: 8) {
                                    Text(g.label).font(.system(size: 11.5, weight: .semibold)).foregroundColor(CC.text3)
                                    Rectangle().fill(CC.line).frame(height: 1)
                                    Text([g.income > 0 ? "收 +\(money(g.income))" : "",
                                          g.spend > 0 ? "支 -\(money(g.spend))" : ""]
                                        .filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.system(size: 10.5)).foregroundColor(CC.text3)
                                }
                                .padding(.horizontal, 6).padding(.bottom, 6)
                                ForEach(g.items) { t in row(t) }
                            }
                            .padding(.bottom, 4)
                        }
                    }
                    Text("零钱明细仅保留最近 200 条；如对金额有疑问，可通过官方账号「CC 官方团队」核实。")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18).padding(.bottom, 22)
                }
                .padding(.vertical, 10).padding(.horizontal, 12)
            }
        }
        .background(CC.bg)
        .alert("零钱怎么来", isPresented: $showHelp) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("零钱由平台在后台统一充值，用户端不提供自助充值。可用于发红包、转账与开通会员。")
        }
        .task {
            #if targetEnvironment(simulator)
            if CCSimDemo.on {
                let demo = CCSimDemo.wallet()
                balance = demo.0
                txns = demo.1
                loading = false
                return
            }
            #endif
            do {
                let r = try await CCAPI.shared.wallet()
                balance = r.balance ?? 0
                txns = r.transactions ?? []
            } catch { engine.toast = error.localizedDescription }
            loading = false
        }
    }

    // 黑金零钱卡（网页版 .w2-hero：深色径向渐变 + 金色描边 + 右上光晕）
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                CCIconView("i-wallet", size: 15, color: .white.opacity(0.62))
                Text("零钱余额").font(.system(size: 11.5)).foregroundColor(.white.opacity(0.62))
                Spacer()
                Button { showHelp = true } label: {
                    CCIconView("i-info", size: 15, color: .white.opacity(0.5))
                }
                .buttonStyle(.plain)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("¥").font(.system(size: 17, weight: .semibold)).foregroundColor(.white.opacity(0.72))
                Text(money(balance)).font(.system(size: 33, weight: .bold)).foregroundColor(.white)
            }
            .padding(.top, 9)
            Text("由平台统一充值 · 可用于红包、转账与会员")
                .font(.system(size: 11.5)).foregroundColor(.white.opacity(0.44)).padding(.top, 5)
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("累计收入").font(.system(size: 10.5)).foregroundColor(.white.opacity(0.42))
                    Text("+\(money(income))").font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(Color(hexInt: 0x7EE2A8))
                }
                Rectangle().fill(.white.opacity(0.1)).frame(width: 1, height: 22)
                VStack(alignment: .leading, spacing: 3) {
                    Text("累计支出").font(.system(size: 10.5)).foregroundColor(.white.opacity(0.42))
                    Text("-\(money(spend))").font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.82))
                }
                Spacer()
            }
            .padding(.top, 13)
            .overlay(alignment: .top) {
                Rectangle().fill(.white.opacity(0.09)).frame(height: 1).offset(y: -1)
            }
        }
        .padding(.init(top: 16, leading: 18, bottom: 14, trailing: 18))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                LinearGradient(colors: [Color(hexInt: 0x2D2A24), Color(hexInt: 0x18191A), Color(hexInt: 0x0D0E10)],
                               startPoint: .topLeading, endPoint: .bottom)
                Circle().fill(Color(hexInt: 0xE6A33C).opacity(0.16))
                    .frame(width: 220, height: 220)
                    .blur(radius: 46)
                    .offset(x: 110, y: -90)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(LinearGradient(colors: [Color(hexInt: 0xF6D38A).opacity(0.7),
                                                Color(hexInt: 0xF6D38A).opacity(0.08),
                                                Color(hexInt: 0xE6A33C).opacity(0.45)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 12, y: 8)
    }

    private var acts: some View {
        HStack(spacing: 8) {
            Button {
                engine.toast = "在聊天里选好友就能发红包"
            } label: {
                HStack(spacing: 5) {
                    CCIconView("i-hongbao", size: 16, color: .white)
                    Text("发红包").font(.system(size: 13.5, weight: .medium)).foregroundColor(.white)
                }
                .frame(maxWidth: .infinity).frame(height: 40)
                .background(CC.green)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .buttonStyle(.plain)
            Button { showHelp = true } label: {
                HStack(spacing: 5) {
                    CCIconView("i-plus", size: 16, color: CC.text2)
                    Text("如何充值").font(.system(size: 13.5, weight: .medium)).foregroundColor(CC.text2)
                }
                .frame(maxWidth: .infinity).frame(height: 40)
                .background(CC.card)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private var head: some View {
        HStack {
            Text("零钱明细").font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
            Spacer()
            HStack(spacing: 4) {
                ForEach(["all", "in", "out"], id: \.self) { k in
                    Button { filter = k } label: {
                        Text(k == "all" ? "全部" : (k == "in" ? "收入" : "支出"))
                            .font(.system(size: 12, weight: filter == k ? .semibold : .regular))
                            .foregroundColor(filter == k ? CC.green : CC.text3)
                            .padding(.horizontal, 9).frame(height: 24)
                            .background(filter == k ? CC.green.opacity(0.12) : Color.clear)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 2)
    }

    private func row(_ t: CCWalletTxn) -> some View {
        let out = (t.amount ?? 0) < 0
        let kind = t.kind ?? ""
        let icon = kind == "topup" ? "i-plus"
            : kind == "deduct" ? "i-minus"
            : kind == "send" ? "i-hongbao"
            : kind == "refund" ? "i-refresh-cw" : "i-wallet"
        return HStack(spacing: 11) {
            CCIconView(icon, size: 17, color: out ? CC.text3 : CC.green)
                .frame(width: 32, height: 32)
                .background((out ? CC.text3 : CC.green).opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(t.note ?? "零钱变动").font(.system(size: 14)).foregroundColor(CC.text).lineLimit(1)
                if let at = t.at { Text(CCTime.short(at)).font(.system(size: 11)).foregroundColor(CC.text3) }
            }
            Spacer(minLength: 6)
            Text((out ? "-" : "+") + money(abs(t.amount ?? 0)))
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(out ? CC.text : CC.green)
        }
        .padding(.horizontal, 10).padding(.vertical, 10)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - 附近的人

@MainActor
struct NearbyPage: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var onBack: () -> Void
    @StateObject private var loc = CCLocator()
    @State private var near: [CCNearbyUser] = []
    @State private var cityList: [CCNearbyUser] = []
    @State private var city = ""
    @State private var loading = false

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "附近的人", subtitle: city.isEmpty ? nil : city, onBack: onBack) {
                Button { Task { await load() } } label: {
                    CCIconView("i-map-pin", size: 19, color: CC.text)
                }
            }
            ScrollView {
                VStack(spacing: 14) {
                    if loc.denied {
                        CCGroup(footer: "在系统设置里允许 CC 使用定位后，才能看到附近的人") {
                            CCRow(icon: "location.slash", iconColor: CC.danger, title: "未获得定位权限",
                                  subtitle: "点这里去系统设置", chevron: true) {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                        }
                    }
                    if !near.isEmpty {
                        CCGroup(title: "附近") {
                            ForEach(near) { u in userRow(u) }
                        }
                    }
                    if !cityList.isEmpty {
                        CCGroup(title: "同城") {
                            ForEach(cityList) { u in userRow(u) }
                        }
                    }
                    if near.isEmpty && cityList.isEmpty {
                        Text(loading ? "正在定位…" : "附近暂时没人，或者还没开放定位")
                            .font(.system(size: 13)).foregroundColor(CC.text3).padding(.top, 40)
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
        .task {
            #if targetEnvironment(simulator)
            // 模拟器里定位不会回调，直接用演示数据
            if CCSimDemo.on { await load(); return }
            #endif
            loc.onUpdate = { lat, lon in
                Task {
                    try? await CCAPI.shared.reportGeo(lat: lat, lon: lon, city: nil)
                    await load(lat: lat, lon: lon)
                }
            }
            loc.start()
        }
    }

    private func userRow(_ u: CCNearbyUser) -> some View {
        Button { nav.push(.profile(u.id)) } label: {
            HStack(spacing: 12) {
                CCAvatar(url: u.avatarImage, name: u.name, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(u.name).font(.system(size: 15)).foregroundColor(CC.text)
                        if u.official == true { CCOfficialTag() }
                    }
                    Text(u.signature?.isEmpty == false ? (u.signature ?? "") : "这个人很懒")
                        .font(.system(size: 11)).foregroundColor(CC.text3).lineLimit(1)
                }
                Spacer()
                if let d = u.dist {
                    Text(d < 1000 ? "\(d)m" : String(format: "%.1fkm", Double(d) / 1000))
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                }
            }
            .padding(.horizontal, 14).frame(height: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(CCRowButtonStyle())
    }

    private func load(lat: Double? = nil, lon: Double? = nil) async {
        #if targetEnvironment(simulator)
        if CCSimDemo.on {
            let r = CCSimDemo.nearby()
            near = r.near ?? []
            cityList = r.cityList ?? []
            city = r.city ?? ""
            loading = false
            return
        }
        #endif
        guard let la = lat ?? loc.lastLat, let lo = lon ?? loc.lastLon else { return }
        loading = true
        do {
            let r = try await CCAPI.shared.nearby(lat: la, lon: lo)
            near = r.near ?? []
            cityList = r.cityList ?? []
            city = r.city ?? ""
        } catch { engine.toast = error.localizedDescription }
        loading = false
    }
}

/// 一次性定位（回调统一回主线程）
final class CCLocator: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var denied = false
    @Published var lastLat: Double?
    @Published var lastLon: Double?
    var onUpdate: ((Double, Double) -> Void)?
    private let mgr = CLLocationManager()

    func start() {
        mgr.delegate = self
        mgr.desiredAccuracy = kCLLocationAccuracyHundredMeters
        let st = mgr.authorizationStatus
        DispatchQueue.main.async { self.denied = (st == .denied || st == .restricted) }
        if st == .denied || st == .restricted { return }
        mgr.requestWhenInUseAuthorization()
        mgr.requestLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let st = manager.authorizationStatus
        DispatchQueue.main.async {
            self.denied = (st == .denied || st == .restricted)
        }
        if st == .authorizedWhenInUse || st == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let l = locs.last else { return }
        let la = l.coordinate.latitude
        let lo = l.coordinate.longitude
        DispatchQueue.main.async {
            self.lastLat = la
            self.lastLon = lo
            self.onUpdate?(la, lo)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

// MARK: - 话题广场

@MainActor
struct TopicsPage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void
    @State private var topics: [CCTopic] = []
    @State private var draft = ""
    @State private var loading = true

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "话题广场", subtitle: "一起聊点有意思的", onBack: onBack) {
                Button { Task { await load() } } label: {
                    CCIconView("arrow.clockwise", size: 16, color: CC.text)
                }
            }
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(topics) { t in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                CCAvatar(url: t.avatarImage, name: t.name ?? "用户", size: 32)
                                Text(t.name ?? "用户").font(.system(size: 13)).foregroundColor(CC.text2)
                                Spacer()
                                if let at = t.at { Text(CCTime.short(at)).font(.system(size: 11)).foregroundColor(CC.text3) }
                            }
                            Text(t.text ?? "").font(.system(size: 15)).foregroundColor(CC.text)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 18) {
                                Button { like(t) } label: {
                                    HStack(spacing: 4) {
                                        CCIconView("i-heart", size: 14, color: (t.liked == true) ? CC.danger : CC.text3)
                                            .font(.system(size: 13))
                                            .foregroundColor((t.liked == true) ? CC.danger : CC.text3)
                                        Text("\(t.likes ?? 0)").font(.system(size: 12)).foregroundColor(CC.text3)
                                    }
                                }
                                if let r = t.replies {
                                    HStack(spacing: 4) {
                                        CCIconView("bubble.right", size: 12, color: CC.text3)
                                        Text("\(r)").font(.system(size: 12)).foregroundColor(CC.text3)
                                    }
                                }
                                Spacer()
                            }
                        }
                        .padding(12).ccCard().padding(.horizontal, 12)
                    }
                    if topics.isEmpty && !loading {
                        Text("还没有话题，发一条试试").font(.system(size: 13)).foregroundColor(CC.text3).padding(.top, 40)
                    }
                }
                .padding(.vertical, 12)
            }
            .background(CC.bg)

            HStack(spacing: 8) {
                TextField("发个话题…", text: $draft, axis: .vertical)
                    .lineLimit(1...3).font(.system(size: 15))
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(CC.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                Button("发布") { publish() }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(draft.isEmpty ? CC.text3 : .white)
                    .padding(.horizontal, 12).frame(height: 32)
                    .background(draft.isEmpty ? CC.hover : CC.green)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .padding(10).background(.ultraThinMaterial)
        }
        .task { await load() }
    }

    private func load() async {
        #if targetEnvironment(simulator)
        if CCSimDemo.on { topics = CCSimDemo.topics(); loading = false; return }
        #endif
        do { topics = try await CCAPI.shared.topics() }
        catch { engine.toast = error.localizedDescription }
        loading = false
    }

    private func publish() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        Task {
            do {
                _ = try await CCAPI.shared.postTopic(text)
                await load()
            } catch { engine.toast = error.localizedDescription }
        }
    }

    private func like(_ t: CCTopic) {
        Task {
            do {
                let r = try await CCAPI.shared.likeTopic(id: t.id)
                if let i = topics.firstIndex(where: { $0.id == t.id }) {
                    var copy = topics
                    copy[i] = CCTopic(id: t.id, text: t.text, at: t.at, from: t.from, name: t.name,
                                      avatar: t.avatar, avatarImage: t.avatarImage, vip: t.vip,
                                      official: t.official, likes: r.likes ?? t.likes,
                                      liked: r.liked ?? t.liked, replies: t.replies)
                    topics = copy
                }
            } catch { engine.toast = error.localizedDescription }
        }
    }
}

// MARK: - 福利中心

@MainActor
struct WelfarePage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void
    @State private var w: CCWelfareResp? = nil
    @State private var busy = false

    private var checked: Bool { (w?.checkedToday ?? w?.checked) == true }

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "福利中心", onBack: onBack)
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("每日签到").font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
                        Text("连续签到 \((w?.streak ?? 0)) 天，签到得零钱")
                            .font(.system(size: 12)).foregroundColor(CC.text3)
                        weekStrip
                        Button {
                            checkin()
                        } label: {
                            Text(checked ? "今天已签到" : "立即签到")
                                .font(.system(size: 16, weight: .medium)).foregroundColor(.white)
                                .frame(maxWidth: .infinity).frame(height: 44)
                                .background(checked ? CC.text3 : CC.green)
                                .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                        }
                        .disabled(checked || busy)
                    }
                    .padding(16).ccCard().padding(.horizontal, 12)

                    CCGroup(title: "会员特权") {
                        CCRow(icon: "crown.fill", iconColor: CC.gold2, title: "会员漫游 7 天", subtitle: "普通用户 3 天")
                        CCDivider()
                        CCRow(icon: "sparkles", iconColor: CC.green, title: "专属会员标与炫彩昵称")
                    }

                    if let rules = w?.rules, !rules.isEmpty {
                        CCGroup(title: "活动规则") {
                            ForEach(rules, id: \.self) { r in
                                Text(r).font(.system(size: 12)).foregroundColor(CC.text2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                            }
                        }
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
        .task { await load() }
    }

    private var weekStrip: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let done = (w?.days ?? []).contains(i)
                VStack(spacing: 4) {
                    Text("\(i + 1)").font(.system(size: 12, weight: .semibold))
                        .foregroundColor(done ? .white : CC.text3)
                        .frame(width: 30, height: 30)
                        .background(done ? CC.green : CC.hover)
                        .clipShape(Circle())
                    Text("天").font(.system(size: 9)).foregroundColor(CC.text3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 6)
    }

    private func load() async {
        #if targetEnvironment(simulator)
        if CCSimDemo.on { w = CCSimDemo.welfare(); return }
        #endif
        do { w = try await CCAPI.shared.welfare() }
        catch { engine.toast = error.localizedDescription }
    }

    private func checkin() {
        busy = true
        Task {
            do {
                w = try await CCAPI.shared.welfareCheckin()
                engine.toast = "签到成功"
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 扫一扫 / 我的二维码

@MainActor
struct ScanPage: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var onBack: () -> Void

    @State private var manual = ""
    @State private var pickItem: PhotosPickerItem? = nil
    @State private var result: String? = nil

    private var account: String { engine.me?.account ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "扫一扫", onBack: onBack)
            ScrollView {
                VStack(spacing: 14) {
                    ccCard
                    CCGroup(title: "加好友") {
                        HStack(spacing: 10) {
                            TextField("输入对方 CC 号", text: $manual)
                                .textFieldStyle(.plain).font(.system(size: 16))
                                .keyboardType(.numberPad)
                            Button("查找") { lookup() }
                                .font(.system(size: 14, weight: .medium)).foregroundColor(CC.green)
                                .disabled(manual.isEmpty)
                        }
                        .padding(.horizontal, 14).frame(height: 52)
                        CCDivider()
                        PhotosPicker(selection: $pickItem, matching: .images) {
                            HStack {
                                CCIconView("i-image", size: 18, color: CC.text2).frame(width: 26)
                                Text("从相册选二维码").font(.system(size: 16)).foregroundColor(CC.text)
                                Spacer()
                                CCIconView("chevron.right", size: 13)
                                    .foregroundColor(CC.text3)
                            }
                            .padding(.horizontal, 14).frame(height: 52)
                        }
                    }
                    if let result {
                        Text(result).font(.system(size: 12)).foregroundColor(CC.text3)
                            .multilineTextAlignment(.center).padding(.horizontal, 20)
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
        .onChange(of: pickItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data),
                   let code = ScanPage.decodeQR(img) {
                    result = "识别到：\(code)"
                    if let acc = ScanPage.extractAccount(code) { manual = acc; lookup() }
                } else {
                    result = "这张图里没有识别到二维码"
                }
                pickItem = nil
            }
        }
    }

    private var ccCard: some View {
        VStack(spacing: 10) {
            CCAvatar(url: engine.me?.avatarImage, name: engine.me?.displayName ?? "我", size: 54)
            Text(engine.me?.displayName ?? "我").font(.system(size: 16, weight: .medium)).foregroundColor(CC.text)
            if let img = ScanPage.qrImage(text: "cc://user/\(account)") {
                Image(uiImage: img).interpolation(.none).resizable()
                    .frame(width: 180, height: 180)
            }
            Text("扫二维码，添加我为好友")
                .font(.system(size: 11)).foregroundColor(CC.text3)
        }
        .padding(20).ccCard().padding(.horizontal, 12)
    }

    private func lookup() {
        let q = manual.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        Task {
            do {
                let list = try await CCAPI.shared.searchUsers(account: q)
                if let u = list.first { nav.push(.profile(u.id)) }
                else { engine.toast = "没有找到这个 CC 号" }
            } catch { engine.toast = error.localizedDescription }
        }
    }

    static func qrImage(text: String) -> UIImage? {
        guard let data = text.data(using: .utf8), let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let out = filter.outputImage else { return nil }
        let scaled = out.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let ctx = CIContext()
        guard let cg = ctx.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    static func decodeQR(_ image: UIImage) -> String? {
        guard let cg = image.cgImage else { return nil }
        let det = CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        let features = det?.features(in: CIImage(cgImage: cg)) ?? []
        for f in features {
            if let q = f as? CIQRCodeFeature, let s = q.messageString { return s }
        }
        return nil
    }

    static func extractAccount(_ text: String) -> String? {
        let digits = text.filter { $0.isNumber }
        return digits.count >= 4 ? String(digits) : nil
    }
}

// MARK: - 朋友圈

@MainActor
struct MomentsPage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void
    @State private var moments: [CCMoment] = []
    @State private var draft = ""
    @State private var composing = false
    @State private var picks: [PhotosPickerItem] = []
    @State private var thumbs: [UIImage] = []
    @State private var uploading = false
    @State private var loading = true

    @State private var showCoverEdit = false
    @State private var coverPick: PhotosPickerItem? = nil
    @State private var barSolid = false

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(spacing: 0) {
                    cover
                    LazyVStack(spacing: 0) {
                        ForEach(moments) { m in
                            MomentCard(moment: m, mine: m.from == engine.myId,
                                       onLike: { like(m) },
                                       onComment: { text in comment(m, text) })
                            Rectangle().fill(CC.line).frame(height: 0.5)
                        }
                        if moments.isEmpty && !loading {
                            Text("还没有动态，发一条吧").font(.system(size: 13))
                                .foregroundColor(CC.text3).padding(.top, 60)
                        }
                    }
                    .background(CC.card)
                    .background(
                        GeometryReader { g in
                            Color.clear.preference(key: MoScrollKey.self,
                                                   value: g.frame(in: .named("mo")).minY)
                        }
                    )
                }
            }
            .coordinateSpace(name: "mo")
            .onPreferenceChange(MoScrollKey.self) { y in
                let solid = y < -180
                if solid != barSolid { withAnimation(.easeOut(duration: 0.18)) { barSolid = solid } }
            }
            .background(CC.bg)
            .ignoresSafeArea(edges: .top)

            topBar
        }
        .task { await load() }
        .onAppear {
            #if targetEnvironment(simulator)
            if CCSimSeed.sheet == "compose" { composing = true }
            #endif
        }
        .sheet(isPresented: $composing) { composer }
        .onChange(of: coverPick) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data),
                   let jpg = img.jpegData(compressionQuality: 0.8) {
                    try? await CCAPI.shared.updateCover(jpeg: jpg)
                    engine.reloadLocal()
                    await load()
                }
                coverPick = nil
                showCoverEdit = false
            }
        }
    }

    // MARK: 顶部透明标题栏（下滑吸顶变实）
    private var topBar: some View {
        HStack(spacing: 6) {
            Button { onBack() } label: {
                CCIconView("i-chevron-left", size: 22, color: .white)
                    .frame(width: 40, height: 40)
            }
            Text("朋友圈")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.35), radius: 6, y: 1)
            Spacer()
            Button { composing = true } label: {
                CCIconView("i-camera", size: 21, color: .white)
                    .frame(width: 40, height: 40)
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
        .background(
            Group {
                if barSolid {
                    Rectangle().fill(.ultraThinMaterial)
                        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)
                } else {
                    LinearGradient(colors: [.black.opacity(0.34), .clear],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
            .ignoresSafeArea(edges: .top)
        )
        .overlay(
            Group {
                if barSolid {
                    Text("朋友圈").font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
                } else { EmptyView() }
            }
        )
    }

    // MARK: 封面（微信形态：背景 + 右下昵称/签名/头像）
    private var cover: some View {
        ZStack(alignment: .bottom) {
            coverImage
            LinearGradient(colors: [.black.opacity(0.10), .black.opacity(0.55)],
                           startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(engine.me?.displayName ?? "我")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(.white)
                        Text((engine.me?.signature?.isEmpty == false ? engine.me!.signature! : "还没有签名"))
                            .font(.system(size: 12)).foregroundColor(.white.opacity(0.82))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    CCAvatar(url: engine.me?.avatarImage, name: engine.me?.displayName ?? "我", size: 56)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.85), lineWidth: 1.6))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .frame(height: 260)
        .overlay(alignment: .topTrailing) {
            if showCoverEdit {
                PhotosPicker(selection: $coverPick, matching: .images) {
                    HStack(spacing: 5) {
                        CCIconView("i-image", size: 14, color: .white)
                        Text("更换背景").font(.system(size: 12, weight: .medium)).foregroundColor(.white)
                    }
                    .padding(.horizontal, 10).frame(height: 30)
                    .background(.black.opacity(0.42))
                    .clipShape(Capsule())
                }
                .padding(.top, 58).padding(.trailing, 14)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.easeOut(duration: 0.16)) { showCoverEdit.toggle() } }
        .clipped()
    }

    private var coverImage: some View {
        let cv = engine.me?.cover?.stringValue ?? ""
        return Group {
            if cv.hasPrefix("http") {
                AsyncImage(url: URL(string: cv)) { img in
                    img.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    LinearGradient(colors: [CC.green.opacity(0.85), CC.green.opacity(0.45)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            } else {
                LinearGradient(colors: [Color(hexInt: 0x2B6CB0), Color(hexInt: 0x1C3D5A)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .frame(height: 260)
    }

    // MARK: .mo-sheet 发朋友圈弹层（对齐网页版：取消 / 标题 / 发布 + 文本 + 四列九宫格选图）

    private var composer: some View {
        VStack(spacing: 0) {
            ZStack {
                Text("发朋友圈")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(CC.text)
                HStack {
                    Button { resetCompose() } label: {
                        Text("取消").font(.system(size: 14)).foregroundColor(CC.text2)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button { publish() } label: {
                        Text(uploading ? "发布中…" : "发布")
                            .font(.system(size: 13))
                            .foregroundColor(.white)
                            .frame(height: 30)
                            .padding(.horizontal, 15)
                            .background(CC.green)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              && thumbs.isEmpty || uploading)
                    .opacity((draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              && thumbs.isEmpty) ? 0.42 : 1)
                }
            }
            .frame(height: 54)

            ScrollView {
                TextEditor(text: $draft)
                    .font(.system(size: 15))
                    .foregroundColor(CC.text)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 96, maxHeight: 220)
                    .padding(.horizontal, -4)
                    .overlay(alignment: .topLeading) {
                        if draft.isEmpty {
                            Text("这一刻的想法…")
                                .font(.system(size: 15))
                                .foregroundColor(CC.text3)
                                .padding(.top, 8).padding(.leading, 1)
                                .allowsHitTesting(false)
                        }
                    }

                picksGrid
                    .padding(.top, 10)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .background(CC.card)
        .presentationDetents([.height(384)])
        .presentationDragIndicator(.hidden)
        .onChange(of: picks) { list in
            Task {
                var out: [UIImage] = []
                for item in list {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) { out.append(img) }
                }
                thumbs = out
            }
        }
        .task {
            #if targetEnvironment(simulator)
            if CCSimSeed.sheet == "compose", thumbs.isEmpty {
                draft = "周末在江边走了很久，风很舒服。"
                thumbs = [1, 2].map { i in
                    UIGraphicsImageRenderer(size: CGSize(width: 300, height: 300)).image { ctx in
                        let tint = i == 1
                            ? UIColor(red: 0.17, green: 0.76, blue: 0.44, alpha: 1)
                            : UIColor(red: 0.36, green: 0.55, blue: 0.95, alpha: 1)
                        tint.setFill()
                        ctx.fill(CGRect(x: 0, y: 0, width: 300, height: 300))
                    }
                }
            }
            #endif
        }
    }

    private var picksGrid: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
        return LazyVGrid(columns: cols, spacing: 8) {
            ForEach(Array(thumbs.enumerated()), id: \.offset) { idx, img in
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Button {
                            thumbs.remove(at: idx)
                            if idx < picks.count { picks.remove(at: idx) }
                        } label: {
                            CCIconView("i-x", size: 12, color: .white)
                                .frame(width: 20, height: 20)
                                .background(Color.black.opacity(0.55))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .padding(3)
                    }
            }
            if thumbs.count < 9 {
                PhotosPicker(selection: $picks, maxSelectionCount: 9 - 0, matching: .images) {
                    CCIconView("i-image-plus", size: 20, color: CC.text3)
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                        .background(CC.hover)
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(CC.line, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
        }
    }

    private func resetCompose() {
        composing = false
        draft = ""
        picks = []
        thumbs = []
    }

    private func load() async {
        #if targetEnvironment(simulator)
        if CCSimDemo.on { moments = CCSimDemo.moments(); loading = false; return }
        #endif
        do {
            let page = try await CCAPI.shared.moments(limit: 30)
            moments = page.moments
        } catch { engine.toast = error.localizedDescription }
        loading = false
    }

    private func like(_ m: CCMoment) {
        Task {
            do {
                try await CCAPI.shared.likeMoment(id: m.id)
                await load()
            } catch { engine.toast = error.localizedDescription }
        }
    }

    private func comment(_ m: CCMoment, _ text: String) {
        Task {
            do {
                try await CCAPI.shared.commentMoment(id: m.id, text: text)
                await load()
            } catch { engine.toast = error.localizedDescription }
        }
    }

    private func publish() {
        guard !uploading else { return }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || !thumbs.isEmpty else {
            engine.toast = "写点字或者选张图再发"
            return
        }
        uploading = true
        Task {
            var urls: [String] = []
            #if targetEnvironment(simulator)
            uploading = false
            resetCompose()
            await load()
            return
            #else
            for img in thumbs {
                if let jpeg = img.jpegData(compressionQuality: 0.72),
                   let up = try? await CCAPI.shared.uploadJPEG(jpeg) {
                    urls.append(up.url)
                }
            }
            do {
                _ = try await CCAPI.shared.call("/moments", method: "POST",
                                                body: ["text": text, "images": urls], as: CCEmpty.self)
                uploading = false
                resetCompose()
                await load()
            } catch {
                uploading = false
                engine.toast = error.localizedDescription
            }
            #endif
        }
    }
}

private struct MomentCard: View {
    var moment: CCMoment
    var mine: Bool
    var onLike: () -> Void
    var onComment: (String) -> Void

    @State private var cmtOpen = false
    @State private var cmtDraft = ""

    private var likeNames: String {
        (moment.likes ?? []).compactMap { $0.name }.joined(separator: "、")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            CCAvatar(url: moment.fromAvatarImage, name: moment.fromName ?? "用户", size: 40)
            VStack(alignment: .leading, spacing: 6) {
                // 头像右侧：昵称（+会员标/官方标）在上，时间在下（网页版 .mo-who）
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(moment.fromName ?? "用户")
                            .font(.system(size: 14, weight: .medium)).foregroundColor(CC.text)
                        if moment.vip == true { CCVIPTag(label: moment.vipLabel ?? "VIP") }
                        if moment.official == true { CCOfficialTag(type: moment.officialType ?? "platform") }
                    }
                    Text(CCTime.short(moment.at))
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                }
                if let t = moment.text, !t.isEmpty {
                    Text(t).font(.system(size: 14.5)).foregroundColor(CC.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let imgs = moment.images, !imgs.isEmpty {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: imgs.count == 1 ? 1 : 3),
                              spacing: 4) {
                        ForEach(imgs, id: \.self) { u in
                            AsyncImage(url: URL(string: CCImageStore.absolute(u))) { phase in
                                if let img = phase.image {
                                    img.resizable().scaledToFill()
                                } else { Rectangle().fill(CC.hover) }
                            }
                            .frame(height: imgs.count == 1 ? 170 : 92)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                    }
                }
                // 点赞名单（网页版 .mo-likes：心形 + 名字）
                if !likeNames.isEmpty {
                    HStack(spacing: 4) {
                        CCIconView("i-heart", size: 12, color: CC.green)
                        Text(likeNames).font(.system(size: 12)).foregroundColor(CC.green)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CC.green.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                // 操作行：赞 / 评论（网页版 .mo-acts）
                HStack(spacing: 18) {
                    Spacer(minLength: 0)
                    Button(action: onLike) {
                        HStack(spacing: 4) {
                            CCIconView("i-heart", size: 14, color: CC.text3)
                            Text(moment.likes?.isEmpty == false ? "\(moment.likes?.count ?? 0)" : "赞")
                                .font(.system(size: 11.5)).foregroundColor(CC.text3)
                        }
                    }
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) { cmtOpen.toggle() }
                    } label: {
                        HStack(spacing: 4) {
                            CCIconView("i-message-circle", size: 14, color: CC.text3)
                            Text(moment.comments?.isEmpty == false ? "\(moment.comments?.count ?? 0)" : "评论")
                                .font(.system(size: 11.5)).foregroundColor(CC.text3)
                        }
                    }
                }
                if cmtOpen {
                    HStack(spacing: 8) {
                        TextField("说点什么…", text: $cmtDraft)
                            .font(.system(size: 13))
                            .padding(.horizontal, 10).frame(height: 32)
                            .background(CC.hover)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Button {
                            let t = cmtDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            cmtDraft = ""
                            cmtOpen = false
                            onComment(t)
                        } label: {
                            Text("发送").font(.system(size: 13, weight: .medium)).foregroundColor(.white)
                                .padding(.horizontal, 12).frame(height: 32)
                                .background(CC.green)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
                if let comments = moment.comments, !comments.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(comments, id: \.id) { c in
                            (Text("\(c.name ?? "")：").foregroundColor(CC.text3)
                             + Text(c.text ?? "").foregroundColor(CC.text))
                                .font(.system(size: 12))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CC.hover)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
        }
        .padding(14)
    }
}


// MARK: - 朋友圈滚动位置

struct MoScrollKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
