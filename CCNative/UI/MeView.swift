import SwiftUI
import UIKit

/// 我的：头像卡（CC 号可复制）→ 会员卡 → 钱包/卡包 → 设置
@MainActor
struct MeView: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    @State private var showBalance = true
    @State private var cardCount: Int = 0

    private var me: CCUser? { engine.me }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("我的").font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
                Button { nav.push(.settings) } label: {
                    CCIconView("i-settings", size: 19, color: CC.text)
                        .frame(width: 32, height: 32)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: CC.headH)
            .background(.ultraThinMaterial)
            .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)

            ScrollView {
                VStack(spacing: 14) {
                    profileCard
                    vipCard
                    CCGroup {
                        CCRow(icon: "i-crown", iconColor: CC.gold2, title: "会员服务",
                              subtitle: (me?.isVIP ?? false) ? "已开通" : "未开通",
                              detail: (me?.isVIP ?? false) ? "已开通" : "未开通") {
                            nav.push(.vip)
                        }
                        CCDivider()
                        CCRow(icon: "i-wallet", iconColor: CC.green, title: "钱包",
                              subtitle: "零钱由平台统一充值",
                              detail: showBalance ? money : "****") {
                            nav.push(.wallet)
                        }
                        CCDivider()
                        CCRow(icon: "i-gift", iconColor: CC.gold2, title: "卡包",
                              subtitle: cardCount > 0 ? "激活或送给好友" : "平台更新会赠送",
                              detail: cardCount > 0 ? "\(cardCount) 张" : "暂无") {
                            nav.push(.cards)
                        }
                    }
                    CCGroup {
                        CCRow(icon: "i-settings", iconColor: CC.text2, title: "设置",
                              subtitle: "账号安全 · 隐私") {
                            nav.push(.settings)
                        }
                    }
                    // 网页版 me2-foot：版本 + 云端漫游天数
                    Text("CC v\(CCConfig.appVersion) · 聊天记录云端保存 \((me?.isVIP ?? false) ? "7" : "3") 天")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                        .frame(maxWidth: .infinity).padding(.bottom, 16)
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
        .task { await refresh() }
    }

    private var money: String {
        let b = me?.balance ?? 0
        return String(format: "¥%.2f", b / 100)
    }

    private var profileCard: some View {
        HStack(spacing: 14) {
                CCAvatar(url: me?.avatarImage, name: me?.displayName ?? "我", size: 62, radius: 12, tint: me?.avatar)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(me?.displayName ?? "未登录")
                            .font(.system(size: 19, weight: .semibold)).foregroundColor(CC.text)
                        if me?.isVIP == true { CCVIPTag() }
                        if me?.isOfficialAccount == true { CCOfficialTag(type: me?.officialTypeValue ?? "platform") }
                    }
                    Button {
                        UIPasteboard.general.string = me?.account
                        engine.toast = "CC 号已复制"
                    } label: {
                        HStack(spacing: 4) {
                            Text("CC 号").font(.system(size: 11)).foregroundColor(CC.text3)
                            Text(me?.account ?? "")
                                .font(.system(size: 12.5, weight: .semibold)).foregroundColor(CC.text)
                            if me?.lucky == true {
                                Text("靓号").font(.system(size: 9, weight: .heavy)).foregroundColor(.white)
                                    .padding(.horizontal, 4).frame(height: 14)
                                    .background(CC.gold2).clipShape(Capsule())
                            }
                            CCIconView("i-copy", size: 11, color: CC.text3)
                        }
                    }
                    // 网页版 me2-chip：签名，没签名时提示加状态
                    HStack(spacing: 4) {
                        CCIconView(me?.signature?.isEmpty == false ? "i-smile" : "i-circle-plus",
                                   size: 12, color: CC.text3)
                        Text(me?.signature?.isEmpty == false ? (me?.signature ?? "") : "加个状态")
                            .font(.system(size: 12)).foregroundColor(CC.text3).lineLimit(1)
                    }
                    .padding(.horizontal, 8).frame(height: 22)
                    .background(CC.hover)
                    .clipShape(Capsule())
                }
                Spacer(minLength: 4)
                Button {
                    UIPasteboard.general.string = me?.account
                    engine.toast = "CC 号已复制"
                } label: {
                    CCIconView("i-copy", size: 16, color: CC.text3)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                Button { nav.push(.scan) } label: {
                    CCIconView("i-qr-code", size: 19, color: CC.text2)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
        .padding(14)
        .ccCard()
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
        .onTapGesture { nav.push(.profile(engine.myId)) }
    }

    private var vipCard: some View {
        // 对应网页版 .me-vip：木牌图标 + 等级/到期 + 去开通/查看权益 + 三条权益标签
        Button { nav.push(.vip) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(CC.vipGold).frame(width: 34, height: 34)
                        CCIconView("i-crown", size: 16, color: .white)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(me?.isVIP == true ? (me?.vipLevelName?.isEmpty == false ? (me?.vipLevelName ?? "CC 会员") : "CC 会员") : "未开通会员")
                            .font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
                        Text(me?.isVIP == true ? ((me?.vipExpireText ?? "").isEmpty ? "已开通" : "\(me?.vipExpireText ?? "") 到期") : "开通后解锁专属标识")
                            .font(.system(size: 11.5)).foregroundColor(CC.text3)
                    }
                    Spacer()
                    HStack(spacing: 2) {
                        Text(me?.isVIP == true ? "查看权益" : "去开通")
                            .font(.system(size: 12.5, weight: .medium)).foregroundColor(CC.gold2)
                        CCIconView("i-chevron-right", size: 11, color: CC.gold2)
                    }
                }
                HStack(spacing: 6) {
                    ForEach(["专属会员标", "漫游 7 天", "炫彩昵称"], id: \.self) { t in
                        Text(t).font(.system(size: 10.5, weight: .medium)).foregroundColor(CC.gold2)
                            .padding(.horizontal, 7).frame(height: 20)
                            .background(CC.gold1.opacity(0.20)).clipShape(Capsule())
                    }
                }
            }
            .padding(14)
            .background(
                LinearGradient(colors: [CC.gold1.opacity(0.22), CC.gold2.opacity(0.10)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: CC.rLg, style: .continuous))
            .padding(.horizontal, 12)
        }
        .buttonStyle(CCRowButtonStyle())
    }

    private func refresh() async {
        if let b = try? await CCAPI.shared.bootstrap() {
            engine.reloadLocal()
            if let cards = b.cardCount { cardCount = cards }
        }
        if let v = try? await CCAPI.shared.vip(), let c = v.cardCount { cardCount = c }
    }
}
