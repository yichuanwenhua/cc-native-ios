import SwiftUI

private func money(_ cents: Double?) -> String {
    String(format: "%.2f", (cents ?? 0) / 100)
}

private func ccTime(_ ms: Int) -> String {
    guard ms > 0 else { return "" }
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.string(from: Date(timeIntervalSince1970: TimeInterval(ms) / 1000))
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}


// MARK: - 赠送好友会员（网页版 openVipGiftModal）

struct VipGiftSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var engine: SyncEngine
    var presetUserId: String? = nil

    @State private var friends: [CCUser] = []
    @State private var plans: [CCVipPlan] = []
    @State private var picked = ""
    @State private var months = 1
    @State private var note = ""
    @State private var balance: Double = 0
    @State private var busy = false
    @State private var openedAt = Date()

    private var currentPlan: CCVipPlan? { plans.first(where: { ($0.months ?? 1) == months }) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("赠送好友会员").font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    secTitle("送给谁", "只能赠送给通讯录好友")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(friends) { f in
                                Button { picked = f.id } label: {
                                    VStack(spacing: 5) {
                                        CCAvatar(url: f.avatarImage, name: f.displayName, size: 46)
                                        Text(f.remark?.isEmpty == false ? (f.remark ?? "") : f.displayName)
                                            .font(.system(size: 11)).lineLimit(1)
                                            .foregroundColor(picked == f.id ? CC.greenDark : CC.text2)
                                            .frame(width: 62)
                                    }
                                    .padding(6)
                                    .background(picked == f.id ? CC.green.opacity(0.12) : CC.card)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(picked == f.id ? CC.green : Color.clear, lineWidth: 1.2))
                                }.buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 2)
                    }

                    secTitle("赠送时长", "到期时间自动累加")
                    HStack(spacing: 8) {
                        ForEach(plans) { p in
                            Button { months = p.months ?? 1 } label: {
                                VStack(spacing: 3) {
                                    Text("\(p.months ?? 1) 个月")
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundColor(months == (p.months ?? 1) ? CC.greenDark : CC.text)
                                    Text("¥" + money(p.price))
                                        .font(.system(size: 11.5))
                                        .foregroundColor(months == (p.months ?? 1) ? CC.greenDark : CC.text3)
                                }
                                .frame(maxWidth: .infinity).frame(height: 54)
                                .background(months == (p.months ?? 1) ? CC.green.opacity(0.12) : CC.card)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(months == (p.months ?? 1) ? CC.green : Color.clear, lineWidth: 1.2))
                            }.buttonStyle(.plain)
                        }
                    }

                    HStack {
                        Text("钱包余额 ¥" + money(balance))
                            .font(.system(size: 12)).foregroundColor(CC.text3)
                        Spacer()
                        Text("应付 ¥" + money(currentPlan?.price))
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(CC.text)
                    }
                    .padding(.horizontal, 12).frame(height: 44)
                    .background(CC.card)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                    VStack(alignment: .leading, spacing: 5) {
                        Text("随礼附言（可选）").font(.system(size: 11.5)).foregroundColor(CC.text3)
                        TextField("写一句祝福，会显示在对方的礼物弹窗里", text: $note)
                            .font(.system(size: 13.5))
                            .textInputAutocapitalization(.never)
                            .padding(.horizontal, 10).frame(height: 40)
                            .background(CC.card)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .onChange(of: note) { v in if v.count > 24 { note = String(v.prefix(24)) } }
                    }

                    Text("用你的钱包余额为好友开通会员，对方会立即收到提示和专属铭牌。")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
            }

            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Text("取消").font(.system(size: 14.5, weight: .medium)).foregroundColor(CC.text2)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(CC.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }.buttonStyle(.plain)
                Button { submit() } label: {
                    Text(busy ? "赠送中…" : "确认赠送")
                        .font(.system(size: 14.5, weight: .semibold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(picked.isEmpty || currentPlan == nil ? CC.green.opacity(0.4) : CC.green)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }.buttonStyle(.plain).disabled(busy || picked.isEmpty)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(CC.card)
        }
        .background(CC.panel)
        .task { await load() }
    }

    private func secTitle(_ title: String, _ hint: String) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 13.5, weight: .semibold)).foregroundColor(CC.text)
            Text(hint).font(.system(size: 11)).foregroundColor(CC.text3)
            Spacer()
        }
    }

    private func load() async {
        friends = engine.friends.filter { $0.id != engine.myId }
        if let preset = presetUserId, friends.contains(where: { $0.id == preset }) { picked = preset }
        else if picked.isEmpty { picked = friends.first?.id ?? "" }
        if let r = try? await CCAPI.shared.vip() {
            plans = r.plans ?? []
            balance = r.balance ?? (engine.me?.balance ?? 0) / 100
        }
        if plans.isEmpty {
            plans = [CCVipPlan(id: "1", name: "1 个月", months: 1, price: 12, note: nil)]
        }
        months = plans.first?.months ?? 1
    }

    private func submit() {
        guard !busy, !picked.isEmpty, Date().timeIntervalSince(openedAt) > 0.35 else { return }
        busy = true
        Task {
            do {
                let r = try await CCAPI.shared.vipGift(userId: picked, months: months, note: note.trimmed)
                balance = r.balance ?? balance
                engine.toast = "已赠送 \(r.target?.displayName ?? "好友") \(r.months ?? months) 个月会员"
                try? await engine.bootstrap()
                busy = false
                dismiss()
            } catch {
                busy = false
                engine.toast = error.localizedDescription
            }
        }
    }
}

// MARK: - 接口

struct CCVipGiftResp: Decodable {
    var ok: Bool?
    var balance: Double?
    var months: Int?
    var target: CCUser?
}

extension CCAPI {
    func vipGift(userId: String, months: Int, note: String) async throws -> CCVipGiftResp {
        try await call("/vip/gift", method: "POST",
                       body: ["userId": userId, "months": months, "note": note],
                       as: CCVipGiftResp.self)
    }

}
