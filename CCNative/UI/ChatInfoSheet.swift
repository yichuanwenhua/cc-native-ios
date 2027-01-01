import SwiftUI

// MARK: - 聊天信息（单聊「⋯」，1:1 对齐网页版 chatMore → openModal + .ci-* 样式）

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
    @State private var confirmClear = false

    private var isPlatformOfficial: Bool { user?.officialType == "platform" }
    private var displayName: String {
        guard let u = user else { return "好友" }
        return (u.remark?.isEmpty == false) ? (u.remark ?? "") : u.displayName
    }

    var body: some View {
        VStack(spacing: 0) {
            // .modal-head（网页版标题条）
            HStack {
                Text("聊天信息").font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    rows
                    linkButton("i-user-round", "查看个人主页") { dismiss(); onOpenProfile() }
                    linkButton("i-x", "删除聊天记录") { confirmClear = true }

                    if isPlatformOfficial {
                        Text("平台官号由平台运营，用来发布公告与活动，不能删除。")
                            .font(.system(size: 12))
                            .lineSpacing(4)
                            .foregroundColor(Color(hexInt: 0xA8402F))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            .background(Color(hexInt: 0xC8342B).opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .padding(.top, 14)
                    } else {
                        dangerBlock
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
        .background(CC.card)
        .task { await load() }
        .confirmationDialog("删除聊天记录", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("删除", role: .destructive) { clearHistory() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("只清空你这边的记录，对方自己的记录不受影响。")
        }
        .confirmationDialog("删除好友", isPresented: $confirmDeleteFriend, titleVisibility: .visible) {
            Button("删除好友", role: .destructive) { deleteFriend() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后双方的会话都会从聊天列表消失、不能再互发消息；重新加回还能看到这台设备上存过的记录（云端只保留最近几天）。")
        }
    }

    // MARK: .ci-hero：头像 + 名字/官方标 + CC号 · 在线（不带卡片底）

    private var hero: some View {
        HStack(alignment: .center, spacing: 14) {
            Button { dismiss(); onOpenProfile() } label: {
                CCAvatar(url: user?.avatarImage, name: displayName, size: 56, radius: 16, tint: user?.avatar)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(displayName)
                        .font(.system(size: 16.5, weight: .semibold))
                        .foregroundColor(CC.text)
                        .lineLimit(1)
                    if let u = user {
                        if u.officialType == "platform" {
                            CCOfficialTag(type: "platform")
                        } else if u.officialType == "ops" || u.officialType == "staff" {
                            CCOfficialTag(type: "staff")
                        }
                    }
                }
                HStack(spacing: 0) {
                    Text("CC号").font(.system(size: 11.5)).foregroundColor(CC.text3)
                        .padding(.trailing, 5)
                    Text(user?.account ?? "—")
                        .font(.system(size: 14, weight: .semibold))
                        .tracking(0.6)
                        .foregroundColor(CC.text)
                    Text("·").font(.system(size: 12)).foregroundColor(CC.text3).opacity(0.6)
                        .padding(.horizontal, 5)
                    Text((user?.onlineNow ?? false) ? "在线" : "离线")
                        .font(.system(size: 12.5))
                        .foregroundColor((user?.onlineNow ?? false) ? CC.green : CC.text3)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
        .padding(.bottom, 14)
    }

    // MARK: .ci-rows：上边框 + 每行底分隔线，值右对齐

    private var rows: some View {
        VStack(spacing: 0) {
            infoRow("i-map-pin", "地区", (user?.region?.isEmpty == false) ? (user?.region ?? "") : "未设置", last: false)
            infoRow("i-info", "签名",
                    (user?.signature?.isEmpty == false) ? (user?.signature ?? "") : "这个人很懒，什么都没留下",
                    last: false)
            infoRow("i-clock", "云端漫游", "最近 3 天（会员 7 天）", last: true)
        }
        .overlay(alignment: .top) { Rectangle().fill(CC.line).frame(height: 0.5) }
    }

    private func infoRow(_ icon: String, _ label: String, _ value: String, last: Bool) -> some View {
        HStack(spacing: 8) {
            CCIconView(icon, size: 15, color: CC.text3)
            Text(label).font(.system(size: 13.5)).foregroundColor(CC.text2)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 13.5))
                .foregroundColor(CC.text)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 214, alignment: .trailing)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(CC.line).frame(height: 0.5) }
        }
    }

    // MARK: .ci-link：白底细边按钮，图标 + 文案居中，无 chevron

    private func linkButton(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                CCIconView(icon, size: 15, color: CC.text2)
                Text(title).font(.system(size: 13.5)).foregroundColor(CC.text)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(CC.inputBg)
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(CC.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.top, 12)
    }

    // MARK: .ci-danger：虚线上边框 + 危险按钮 + 居中提示

    private var dangerBlock: some View {
        VStack(spacing: 0) {
            Button { confirmDeleteFriend = true } label: {
                HStack(spacing: 7) {
                    CCIconView("i-user-minus", size: 16, color: Color(hexInt: 0xC8342B))
                    Text("删除好友").font(.system(size: 14.5)).foregroundColor(Color(hexInt: 0xC8342B))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Color(hexInt: 0xC8342B).opacity(0.045))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color(hexInt: 0xC8342B).opacity(0.26), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(busy)

            Text("删除后双方的会话都会从聊天列表消失、不能再互发消息；重新加回还能看到这台设备上存过的记录（云端只保留最近几天）。")
                .font(.system(size: 11.5))
                .lineSpacing(4)
                .foregroundColor(CC.text3)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, 9)
        }
        .padding(.top, 14)
        .overlay(alignment: .top) { DashedLine() }
        .padding(.top, 16)
    }

    // MARK: 数据

    private func load() async {
        let cached = engine.friends.first { $0.id == peerId }
        #if targetEnvironment(simulator)
        // 演示数据里好友行不带地区/签名，名片表更全，优先用名片
        if let card = CCSimDemo.user(peerId) {
            var merged = card
            merged.remark = cached?.remark ?? card.remark
            if merged.avatar == nil { merged.avatar = cached?.avatar }
            user = merged
        } else {
            user = cached
        }
        #else
        user = cached
        if let p = try? await CCAPI.shared.profile(userId: peerId) {
            var merged = p.user ?? CCUser(id: peerId)
            // 名片优先，好友列表里的备注 / 头像色号兜底
            if merged.region?.isEmpty != false { merged.region = cached?.region }
            if merged.signature?.isEmpty != false { merged.signature = cached?.signature }
            merged.remark = cached?.remark ?? merged.remark
            if merged.avatar == nil { merged.avatar = cached?.avatar }
            if merged.avatarImage == nil { merged.avatarImage = cached?.avatarImage }
            user = merged
        }
        #endif
    }

    private func clearHistory() {
        guard !busy else { return }
        busy = true
        Task {
            #if !targetEnvironment(simulator)
            try? await CCAPI.shared.clearConversation(convId)
            #endif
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
                #if !targetEnvironment(simulator)
                try await CCAPI.shared.deleteFriend(peerId)
                #endif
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

/// 虚线分隔线（网页版 `border-top: 1px dashed var(--line)`）
struct DashedLine: View {
    var color: Color = CC.text3
    var body: some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0.5))
                path.addLine(to: CGPoint(x: geo.size.width, y: 0.5))
            }
            .stroke(color.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .frame(height: 1)
    }
}

extension CCAPI {
    func deleteFriend(_ id: String) async throws {
        let _: CCEmpty = try await call("/friends/\(id)", method: "DELETE", as: CCEmpty.self)
    }
}
