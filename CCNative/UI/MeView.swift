import SwiftUI
import UIKit

/// 我的：头像卡（CC 号可复制）→ 会员卡 → 钱包/卡包 → 设置
@MainActor
struct MeView: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    @State private var showBalance = false
    @State private var cardCount: Int = 0

    private var me: CCUser? { engine.me }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("我的").font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
                Button { nav.push(.settings) } label: {
                    Image(systemName: "gearshape").font(.system(size: 18)).foregroundColor(CC.text)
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
                        CCRow(icon: "creditcard.fill", iconColor: CC.green, title: "钱包",
                              subtitle: "零钱由平台统一充值", detail: showBalance ? money : "****") {
                            nav.push(.wallet)
                        }
                        CCDivider()
                        CCRow(icon: "rectangle.stack.fill", iconColor: CC.gold2, title: "卡包",
                              subtitle: cardCount > 0 ? "会员卡 \(cardCount) 张" : "暂无") {
                            nav.push(.vip)
                        }
                    }
                    CCGroup {
                        CCRow(icon: "crown.fill", iconColor: CC.gold2,
                              title: "会员服务",
                              subtitle: (me?.isVIP ?? false) ? "已开通" : "未开通",
                              detail: (me?.isVIP ?? false) ? "查看权益" : "去开通") {
                            nav.push(.vip)
                        }
                        CCDivider()
                        CCRow(icon: "gearshape.fill", iconColor: CC.text2, title: "设置",
                              subtitle: "账号安全 · 隐私") {
                            nav.push(.settings)
                        }
                    }
                    Text("CC \(CCConfig.appVersion)")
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
        Button { nav.push(.profile(engine.myId)) } label: {
            HStack(spacing: 14) {
                CCAvatar(url: me?.avatarImage, name: me?.displayName ?? "我", size: 62, radius: 12)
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
                            Text("CC号 \(me?.account ?? "")")
                                .font(.system(size: 12)).foregroundColor(CC.text3)
                            Image(systemName: "doc.on.doc").font(.system(size: 10)).foregroundColor(CC.text3)
                        }
                    }
                    Text(me?.signature?.isEmpty == false ? (me?.signature ?? "") : "编辑签名")
                        .font(.system(size: 12)).foregroundColor(CC.text3).lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "qrcode")
                    .font(.system(size: 18)).foregroundColor(CC.text3)
                    .padding(6)
            }
            .padding(14)
            .ccCard()
            .padding(.horizontal, 12)
        }
        .buttonStyle(CCRowButtonStyle())
    }

    private var vipCard: some View {
        Button { nav.push(.vip) } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(CC.vipGold).frame(width: 34, height: 34)
                    Image(systemName: "crown.fill").font(.system(size: 15)).foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(me?.isVIP == true ? "CC 会员" : "开通 CC 会员")
                        .font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
                    Text(me?.isVIP == true ? "漫游 7 天 · 炫彩昵称 · 专属会员标" : "开通后解锁专属标识与 7 天漫游")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                }
                Spacer()
                Text(me?.isVIP == true ? "查看权益" : "去开通")
                    .font(.system(size: 13, weight: .medium)).foregroundColor(CC.gold2)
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
