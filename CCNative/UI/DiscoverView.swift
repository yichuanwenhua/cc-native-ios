import SwiftUI

/// 发现页：与网页版 renderDiscover 一致
/// 一张卡两行主入口（朋友圈第一、同频聊天第二）+ 一张连续列表（附近的人/小游戏/福利活动/扫一扫/话题广场）
@MainActor
struct DiscoverView: View {
    @EnvironmentObject private var nav: CCNav

    private struct Item: Identifiable {
        let key: String
        let icon: String
        let title: String
        let sub: String
        let tone: Tone
        var act: () -> Void
        var id: String { key }
    }

    enum Tone {
        case soc, fun, tool
        var fg: Color {
            switch self {
            case .soc: return CC.green
            case .fun: return Color(red: 224 / 255, green: 154 / 255, blue: 44 / 255)
            case .tool: return Color(red: 58 / 255, green: 122 / 255, blue: 254 / 255)
            }
        }
        var bg: Color { fg.opacity(0.13) }
    }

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
                    card(heroItems)
                    card(listItems)
                    Text("更多功能陆续上线")
                        .font(.system(size: 11.5)).foregroundColor(CC.text3)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 2).padding(.bottom, 24)
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
            }
        }
        .background(CC.bg)
    }

    private var heroItems: [Item] {
        [
            Item(key: "moments", icon: "i-image", title: "朋友圈", sub: "看看好友最近的动态", tone: .soc) { nav.push(.moments) },
            Item(key: "square", icon: "i-messages-square", title: "同频聊天", sub: "全平台的人都在这里，随时开聊", tone: .soc) { nav.push(.square) },
        ]
    }

    private var listItems: [Item] {
        [
            Item(key: "nearby", icon: "i-map-pin", title: "附近的人", sub: "看看身边谁也在用 CC", tone: .soc) { nav.push(.nearby) },
            Item(key: "games", icon: "i-gamepad", title: "小游戏", sub: "五子棋、四子棋、黑白棋", tone: .fun) { nav.push(.games) },
            Item(key: "welfare", icon: "i-gift", title: "福利活动", sub: "每日签到、新人礼包、会员特权", tone: .fun) { nav.push(.welfare) },
            Item(key: "scan", icon: "i-qr-code", title: "扫一扫", sub: "扫二维码加好友、亮出我的码", tone: .tool) { nav.push(.scan) },
            Item(key: "topics", icon: "i-hash", title: "话题广场", sub: "一起聊点有意思的", tone: .tool) { nav.push(.topics) },
        ]
    }

    private func card(_ items: [Item]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, it in
                if i > 0 {
                    Rectangle().fill(CC.line).frame(height: 1).padding(.leading, 61)
                }
                Button { it.act() } label: { row(it) }.buttonStyle(CCRowButtonStyle())
            }
        }
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 1)
    }

    private func row(_ it: Item) -> some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(it.tone.bg)
                CCIconView(it.icon, size: 21, color: it.tone.fg)
            }
            .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(it.title).font(.system(size: 14.5, weight: .medium)).foregroundColor(CC.text)
                Text(it.sub).font(.system(size: 11.5)).foregroundColor(CC.text3)
                    .lineLimit(1)
            }
            Spacer(minLength: 2)
            CCIconView("i-chevron-right", size: 15, color: CC.text3.opacity(0.7))
        }
        .padding(.horizontal, 12).padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}
