import SwiftUI

/// 发现页：顶部两张主入口卡（朋友圈 / 同频聊天）+ 入口列表，文案与网页版逐字一致
@MainActor
struct DiscoverView: View {
    @EnvironmentObject private var nav: CCNav
    @EnvironmentObject private var engine: SyncEngine

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("发现").font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: CC.headH)
            .background(.ultraThinMaterial)
            .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)

            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        heroCard(title: "朋友圈", subtitle: "看看好友最近的动态",
                                 icon: "photo.on.rectangle.angled", tint: Color(red: 0.36, green: 0.62, blue: 0.98)) {
                            nav.push(.moments)
                        }
                        heroCard(title: "同频聊天", subtitle: "全平台的人都在这里，随时开聊",
                                 icon: "dot.radiowaves.left.and.right", tint: CC.green) {
                            nav.push(.square)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 12)

                    CCGroup {
                        CCRow(icon: "location.circle.fill", iconColor: Color(red: 0.36, green: 0.62, blue: 0.98),
                              title: "附近的人", subtitle: "看看身边谁也在用 CC") { nav.push(.nearby) }
                        CCDivider()
                        CCRow(icon: "gamecontroller.fill", iconColor: Color(red: 0.62, green: 0.45, blue: 0.9),
                              title: "小游戏", subtitle: "五子棋、四子棋、黑白棋") { nav.push(.games) }
                        CCDivider()
                        CCRow(icon: "gift.fill", iconColor: CC.gold2,
                              title: "福利活动", subtitle: "每日签到、新人礼包、会员特权") { nav.push(.welfare) }
                        CCDivider()
                        CCRow(icon: "qrcode.viewfinder", iconColor: CC.green,
                              title: "扫一扫", subtitle: "扫二维码加好友、亮出我的码") { nav.push(.scan) }
                        CCDivider()
                        CCRow(icon: "text.bubble.fill", iconColor: Color(red: 0.93, green: 0.53, blue: 0.3),
                              title: "话题广场", subtitle: "一起聊点有意思的") { nav.push(.topics) }
                    }

                    Text("更多功能陆续上线")
                        .font(.system(size: 12)).foregroundColor(CC.text3)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
            }
        }
        .background(CC.bg)
    }

    private func heroCard(title: String, subtitle: String, icon: String, tint: Color,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    CCIconView(icon, size: 22)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(tint)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Spacer()
                    CCIconView("chevron.right", size: 13, color: CC.text3.opacity(0.8))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(CC.text3)
                }
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
                Text(subtitle).font(.system(size: 11)).foregroundColor(CC.text3)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            .ccCard(radius: CC.rLg)
        }
        .buttonStyle(CCRowButtonStyle())
    }
}
