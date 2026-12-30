import SwiftUI

// MARK: - 我的会员卡（卡包，对应网页版 renderCards）

@MainActor
struct CardsPage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void

    @State private var list: [CCVipCard] = []
    @State private var history: [CCVipCard] = []
    @State private var loading = true
    @State private var busy = false
    @State private var giftCard: CCVipCard?
    @State private var error: String?

    private let srcMap: [String: (String, [Color])] = [
        "update": ("平台优化附赠", [Color(hex: 0x7C8CFF), Color(hex: 0x4A5BE0)]),
        "welcome": ("新人礼包", [Color(hex: 0x34D399), Color(hex: 0x07C160)]),
        "admin": ("官方赠送", [Color(hex: 0xF6D38A), Color(hex: 0xE6A33C)]),
        "friend": ("好友赠送", [Color(hex: 0xFF9C8A), Color(hex: 0xE35A45)]),
    ]

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "我的会员卡", onBack: onBack) {
                Button { Task { await load() } } label: {
                    CCIconView("i-refresh-cw", size: 19, color: CC.text2)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
            }
            ScrollView {
                VStack(spacing: 12) {
                    hero
                    if loading {
                        ProgressView().padding(.top, 40)
                    } else if list.isEmpty {
                        VStack(spacing: 6) {
                            Text("卡包里还没有会员卡")
                                .font(.system(size: 14, weight: .semibold)).foregroundColor(CC.text)
                            Text("平台每次更新都会送出 1-3 天会员卡，记得回来领取")
                                .font(.system(size: 12)).foregroundColor(CC.text3)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 40)
                    } else {
                        ForEach(list) { c in tile(c, used: false) }
                    }
                    if !history.isEmpty {
                        Text("已用记录")
                            .font(.system(size: 12.5, weight: .medium)).foregroundColor(CC.text3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 6)
                        ForEach(history) { c in tile(c, used: true) }
                    }
                    Text("会员卡可自己激活（天数累加到到期时间），也可送给通讯录里的好友；激活后才能计入会员时长。")
                        .font(.system(size: 11.5)).foregroundColor(CC.text3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                    if let error {
                        Text(error).font(.system(size: 12)).foregroundColor(CC.danger)
                    }
                }
                .padding(12)
            }
        }
        .background(CC.bg)
        .task { await load() }
        .sheet(item: $giftCard) { c in
            CardGiftSheet(card: c) {
                giftCard = nil
                Task { await load() }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var hero: some View {
        HStack(spacing: 10) {
            CCIconView("i-gift", size: 20, color: CC.gold2)
                .frame(width: 38, height: 38)
                .background(CC.gold1.opacity(0.18))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("待用 \(list.count) 张")
                    .font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
                Text("累计可用 \(list.reduce(0) { $0 + ($1.days ?? 0) }) 天会员")
                    .font(.system(size: 11.5)).foregroundColor(CC.text3)
            }
            Spacer()
            Text("会员中心")
                .font(.system(size: 12.5, weight: .medium)).foregroundColor(CC.greenDark)
        }
        .padding(10)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func tile(_ c: CCVipCard, used: Bool) -> some View {
        let info = srcMap[c.source ?? ""] ?? srcMap["admin"]!
        let sub: String = {
            if used { return "已计入会员时长" }
            if c.source == "friend" { return "来自 \(c.fromName ?? "好友") 的赠送" }
            if let n = c.note, !n.isEmpty { return n }
            return "激活后累加到会员到期时间"
        }()
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 5) {
                    CCIconView("i-gift", size: 13, color: .white)
                    Text(info.0).font(.system(size: 12, weight: .medium)).foregroundColor(.white.opacity(0.95))
                }
                Spacer()
                HStack(spacing: 1) {
                    Text("\(c.days ?? 0)").font(.system(size: 17, weight: .bold)).foregroundColor(.white)
                    Text("天").font(.system(size: 11)).foregroundColor(.white.opacity(0.85))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("会员体验卡").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                Text(sub).font(.system(size: 11.5)).foregroundColor(.white.opacity(0.82)).lineLimit(1)
            }
            HStack(spacing: 8) {
                if used {
                    Text("已激活" + ((c.usedAt ?? 0) > 0 ? " · \(CCTime.short(c.usedAt ?? 0))" : ""))
                        .font(.system(size: 11.5)).foregroundColor(.white.opacity(0.8))
                } else {
                    Button { activate(c) } label: {
                        Text("立即激活")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(info.1[1])
                            .padding(.horizontal, 12).frame(height: 28)
                            .background(Color.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)

                    Button { giftCard = c } label: {
                        Text("赠送好友")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12).frame(height: 28)
                            .overlay(Capsule().stroke(Color.white.opacity(0.5), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)
                }
                Spacer()
            }
        }
        .padding(12)
        .background(LinearGradient(colors: info.1, startPoint: .topLeading, endPoint: .bottomTrailing))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.25), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .opacity(used ? 0.62 : 1)
    }

    private func load() async {
        loading = list.isEmpty
        error = nil
        #if targetEnvironment(simulator)
        if CCSimSeed.enabled {
            let d = CCSimDemo.cards()
            list = d.cards ?? []
            history = d.history ?? []
            loading = false
            return
        }
        #endif
        do {
            let d = try await CCAPI.shared.vipCards()
            list = d.cards ?? []
            history = d.history ?? []
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    private func activate(_ c: CCVipCard) {
        guard !busy else { return }
        busy = true
        Task {
            do {
                _ = try await CCAPI.shared.activateVipCard(c.id)
                engine.toast = "激活成功，会员时长已累加"
                await load()
                engine.refreshIfNeeded()
            } catch {
                self.error = error.localizedDescription
            }
            busy = false
        }
    }
}

// MARK: - 赠送会员卡给好友

@MainActor
private struct CardGiftSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var engine: SyncEngine
    let card: CCVipCard
    var onDone: () -> Void

    @State private var busy = false
    @State private var error: String?
    @State private var confirmTarget: CCUser?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("把 \(card.days ?? 0) 天会员卡送给好友")
                        .font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                    Text("送出后无法退回，对方在卡包里激活即可").font(.system(size: 11.5)).foregroundColor(CC.text3)
                }
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(Array(engine.friends.prefix(40))) { f in
                        Button { confirmTarget = f } label: {
                            HStack(spacing: 10) {
                                CCAvatar(url: f.avatarImage, name: f.displayName, size: 36)
                                Text(f.remark?.isEmpty == false ? (f.remark ?? "") : f.displayName)
                                    .font(.system(size: 14.5)).foregroundColor(CC.text)
                                Spacer()
                                Text("赠送").font(.system(size: 12, weight: .semibold)).foregroundColor(CC.greenDark)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let error { Text(error).font(.system(size: 12)).foregroundColor(CC.danger).padding(.top, 8) }
            }
        }
        .background(CC.panel)
        .alert("确认赠送", isPresented: Binding(get: { confirmTarget != nil },
                                              set: { if !$0 { confirmTarget = nil } })) {
            Button("取消", role: .cancel) { confirmTarget = nil }
            Button("赠送") {
                if let f = confirmTarget { gift(f) }
            }
        } message: {
            Text("把这张 \(card.days ?? 0) 天会员卡送给「\(confirmTarget?.displayName ?? "")」，送出后无法退回。")
        }
    }

    private func gift(_ f: CCUser) {
        guard !busy else { return }
        busy = true
        error = nil
        Task {
            do {
                let r = try await CCAPI.shared.giftVipCard(card.id, toUserId: f.id)
                engine.toast = "已送给 \(r.toName ?? f.displayName)，对方在卡包里激活即可"
                confirmTarget = nil
                busy = false
                dismiss()
                onDone()
            } catch {
                busy = false
                confirmTarget = nil
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - 举报（对应网页版 openReportModal）

@MainActor
struct ReportSheet: View {
    @Environment(\.dismiss) private var dismiss
    let user: CCUser

    private let cats = ["诈骗骗取钱财", "骚扰辱骂", "广告刷屏", "色情低俗", "违法违规", "其他"]
    @State private var category = ""
    @State private var reason = ""
    @State private var busy = false
    @State private var done = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("举报 \(user.displayName)")
                        .font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                    Text("平台收到后会人工审核").font(.system(size: 11.5)).foregroundColor(CC.text3)
                }
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("举报原因").font(.system(size: 12.5)).foregroundColor(CC.text3)
                    FlowChips(items: cats, selection: $category)
                    VStack(alignment: .trailing, spacing: 4) {
                        TextEditor(text: $reason)
                            .frame(height: 110)
                            .font(.system(size: 14))
                            .padding(8)
                            .background(CC.inputBg)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(CC.line, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .scrollContentBackground(.hidden)
                        Text("\(reason.count)/300").font(.system(size: 11)).foregroundColor(CC.text3)
                    }
                    Text("请补充举报说明（至少 5 个字）").font(.system(size: 11)).foregroundColor(CC.text3)
                    if let error { Text(error).font(.system(size: 12)).foregroundColor(CC.danger) }
                }
                .padding(.horizontal, 16)
            }

            Button { submit() } label: {
                Text(busy ? "提交中…" : "提交举报")
                    .font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 46)
                    .background(CC.danger)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(busy)
            .padding(16)
        }
        .background(CC.panel)
        .alert("举报已提交", isPresented: $done) {
            Button("完成") { dismiss() }
        } message: {
            Text("平台已收到你对「\(user.displayName)」的举报（\(category)）。处理结果会通过「CC 官方团队」会话通知你。")
        }
    }

    private func submit() {
        if category.isEmpty { error = "请先选择举报原因"; return }
        if reason.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 {
            error = "请补充举报说明（至少 5 个字）"
            return
        }
        busy = true
        error = nil
        Task {
            do {
                try await CCAPI.shared.report(targetId: user.id, category: category,
                                              reason: reason, evidence: [])
                busy = false
                done = true
            } catch {
                busy = false
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - 设置备注

@MainActor
struct RemarkSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var engine: SyncEngine
    let user: CCUser
    var onSaved: () -> Void

    @State private var text = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("设置备注").font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 12)

            HStack(spacing: 8) {
                TextField("给 \(user.displayName) 加个备注", text: $text)
                    .font(.system(size: 15))
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(CC.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(CC.line, lineWidth: 1))
                if !text.isEmpty {
                    Button { text = "" } label: {
                        CCIconView("i-x", size: 14, color: CC.text3)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)

            if let error { Text(error).font(.system(size: 12)).foregroundColor(CC.danger).padding(.top, 8) }

            Text("清空后保存即删除备注")
                .font(.system(size: 11)).foregroundColor(CC.text3).padding(.top, 8)

            Spacer()

            Button { save() } label: {
                Text(busy ? "保存中…" : "保存")
                    .font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 46)
                    .background(CC.green)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(busy)
            .padding(16)
        }
        .background(CC.panel)
        .onAppear { text = user.remark ?? "" }
    }

    private func save() {
        guard !busy else { return }
        busy = true
        error = nil
        Task {
            do {
                let r = try await CCAPI.shared.setRemark(friendId: user.id, remark: text)
                engine.toast = (r.remark?.isEmpty == false) ? "备注已保存" : "备注已删除"
                busy = false
                onSaved()
                dismiss()
            } catch {
                busy = false
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - 小标签流式布局

struct FlowChips: View {
    var items: [String]
    @Binding var selection: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<((items.count + 2) / 3), id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { col in
                        let i = row * 3 + col
                        if i < items.count {
                            let c = items[i]
                            Button { selection = c } label: {
                                Text(c)
                                    .font(.system(size: 12.5))
                                    .foregroundColor(selection == c ? CC.greenDark : CC.text2)
                                    .padding(.horizontal, 12).frame(height: 30)
                                    .background(selection == c ? CC.green.opacity(0.1) : CC.card)
                                    .overlay(Capsule().stroke(selection == c ? CC.green.opacity(0.5) : CC.line, lineWidth: 1))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}
