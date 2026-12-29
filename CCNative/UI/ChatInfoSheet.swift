import SwiftUI

// MARK: - 聊天信息（单聊「更多」，对应网页版 openModal 聊天信息）

@MainActor
struct ChatInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav

    let peerId: String
    var convId: String
    var onOpenProfile: () -> Void
    var onChanged: () -> Void

    @State private var user: CCUser?
    @State private var busy = false
    @State private var confirmDeleteFriend = false

    private var isPlatformOfficial: Bool {
        guard let u = user else { return false }
        return u.officialType == "platform"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("聊天信息").font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    hero
                    rows
                    Button { dismiss(); onOpenProfile() } label: {
                        linkRow("i-user-round", "查看个人主页", danger: false)
                    }
                    .buttonStyle(.plain)
                    Button { clearHistory() } label: {
                        linkRow("i-x", "删除聊天记录", danger: false)
                    }
                    .buttonStyle(.plain)

                    if isPlatformOfficial {
                        Text("平台官号由平台运营，用来发布公告与活动，不能删除。")
                            .font(.system(size: 11.5)).foregroundColor(CC.text3)
                            .padding(.horizontal, 4)
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Button { confirmDeleteFriend = true } label: {
                                HStack(spacing: 6) {
                                    CCIconView("i-user-minus", size: 15, color: CC.danger)
                                    Text("删除好友").font(.system(size: 14, weight: .medium)).foregroundColor(CC.danger)
                                }
                                .frame(maxWidth: .infinity).frame(height: 42)
                                .background(CC.danger.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(busy)
                            Text("删除后双方的会话都会从聊天列表消失、不能再互发消息；重新加回还能看到这台设备上存过的记录（云端只保留最近几天）。")
                                .font(.system(size: 11)).foregroundColor(CC.text3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 18)
            }
        }
        .background(CC.panel)
        .task { await load() }
        .alert("删除好友", isPresented: $confirmDeleteFriend) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) { deleteFriend() }
        } message: {
            Text("确认删除「\(user?.displayName ?? "好友")」？双方的会话都会从聊天列表消失。")
        }
    }

    private var hero: some View {
        HStack(spacing: 12) {
            Button { dismiss(); onOpenProfile() } label: {
                CCAvatar(url: user?.avatarImage, name: user?.displayName ?? "好友", size: 56)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(user?.remark?.isEmpty == false ? (user?.remark ?? "") : (user?.displayName ?? "好友"))
                        .font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                    if let u = user, u.officialType == "platform" {
                        CCOfficialTag(type: "platform")
                    } else if let u = user, u.officialType == "ops" || u.officialType == "staff" {
                        CCOfficialTag(type: "staff")
                    }
                }
                HStack(spacing: 5) {
                    Text("CC号").font(.system(size: 11)).foregroundColor(CC.text3)
                    Text(user?.account ?? "—")
                        .font(.system(size: 12.5, weight: .semibold)).foregroundColor(CC.text)
                    Text("·").font(.system(size: 11)).foregroundColor(CC.text3)
                    Text((user?.onlineNow ?? false) ? "在线" : "离线")
                        .font(.system(size: 11.5)).foregroundColor((user?.onlineNow ?? false) ? CC.greenDark : CC.text3)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var rows: some View {
        VStack(spacing: 0) {
            infoRow("i-map-pin", "地区", user?.region?.isEmpty == false ? (user?.region ?? "") : "未设置")
            CCDivider()
            infoRow("i-info", "签名", user?.signature?.isEmpty == false ? (user?.signature ?? "") : "这个人很懒，什么都没留下")
            CCDivider()
            infoRow("i-clock", "云端漫游", "最近 3 天（会员 7 天）")
        }
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func infoRow(_ icon: String, _ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            CCIconView(icon, size: 16, color: CC.text3)
            Text(label).font(.system(size: 13)).foregroundColor(CC.text3)
            Spacer(minLength: 8)
            Text(value).font(.system(size: 13)).foregroundColor(CC.text).lineLimit(2)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 12).frame(minHeight: 42)
    }

    private func linkRow(_ icon: String, _ title: String, danger: Bool) -> some View {
        HStack(spacing: 6) {
            CCIconView(icon, size: 15, color: danger ? CC.danger : CC.text2)
            Text(title).font(.system(size: 14, weight: .medium))
                .foregroundColor(danger ? CC.danger : CC.text2)
            Spacer()
            CCIconView("i-chevron-right", size: 12, color: CC.text3)
        }
        .padding(.horizontal, 12).frame(height: 42)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func load() async {
        if let cached = engine.friends.first(where: { $0.id == peerId }) { user = cached }
        if let p = try? await CCAPI.shared.profile(userId: peerId) { user = p.user ?? user }
    }

    private func clearHistory() {
        guard !busy else { return }
        busy = true
        Task {
            try? await CCAPI.shared.clearConversation(convId)
            LocalDB.shared.clearMessages(convId: convId)
            busy = false
            engine.toast = "聊天记录已删除"
            onChanged()
            dismiss()
        }
    }

    private func deleteFriend() {
        guard !busy else { return }
        busy = true
        Task {
            do {
                try await CCAPI.shared.deleteFriend(peerId)
                engine.toast = "已删除好友"
                try? await engine.bootstrap()
                busy = false
                onChanged()
                dismiss()
            } catch {
                busy = false
                engine.toast = error.localizedDescription
            }
        }
    }
}

extension CCAPI {
    func deleteFriend(_ id: String) async throws {
        let _: CCEmpty = try await call("/friends/\(id)", method: "DELETE", as: CCEmpty.self)
    }
}
