import SwiftUI

// MARK: - 群聊信息面板（1:1 对齐网页版 renderGroupPanel / .gp-* 与 .gm-*）

@MainActor
struct GroupPanelView: View {
    @EnvironmentObject private var engine: SyncEngine

    var convId: String
    var groupId: String
    var onBack: () -> Void
    var onChanged: (() -> Void)? = nil

    @State private var info: CCGroupInfo? = nil
    @State private var loading = true
    @State private var openMenuFor: String? = nil
    @State private var editor: EditorKind? = nil
    @State private var editorText = ""
    @State private var confirmKick: CCGroupMember? = nil
    @State private var confirmAdmin: CCGroupMember? = nil
    @State private var confirmClear = false
    @State private var confirmLeave = false

    private enum EditorKind: Identifiable {
        case name, announce, aliasSelf, aliasOf(CCGroupMember)
        var id: String {
            switch self {
            case .name: return "name"
            case .announce: return "announce"
            case .aliasSelf: return "aliasSelf"
            case .aliasOf(let m): return "alias:" + m.id
            }
        }
        var title: String {
            switch self {
            case .name: return "修改群名称"
            case .announce: return "编辑群公告"
            case .aliasSelf: return "我在这群里的昵称"
            case .aliasOf(let m): return "修改群昵称 · " + (m.nickname ?? "成员")
            }
        }
        var hint: String {
            switch self {
            case .name: return "群名称最多 20 个字"
            case .announce: return "群公告最多 300 个字，所有成员都能在聊天页顶部看到"
            case .aliasSelf, .aliasOf: return "留空则恢复显示账号昵称，最多 16 个字"
            }
        }
        var multiline: Bool {
            if case .announce = self { return true }
            return false
        }
    }

    private var myId: String { engine.myId }
    private var members: [CCGroupMember] { info?.members ?? [] }
    private var myRole: String { info?.myRole ?? "member" }
    private var iAmOwner: Bool { myRole == "owner" }
    private var iAmAdmin: Bool { myRole == "admin" }
    private var canManage: Bool { info?.canManage ?? (iAmOwner || iAmAdmin) }
    private var ownerMember: CCGroupMember? {
        guard let oid = info?.ownerId else { return nil }
        return members.first { $0.id == oid }
    }

    var body: some View {
        VStack(spacing: 0) {
            head
            ScrollView {
                VStack(spacing: 0) {
                    announceSection
                    aliasSection
                    membersSection
                    clearSection
                    leaveSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 22)
            }
        }
        .background(CC.card)
        .task {
            await load()
            #if targetEnvironment(simulator)
            if CCSimSeed.route == "groupmenu" {
                try? await Task.sleep(nanoseconds: 600_000_000)
                withAnimation(.easeOut(duration: 0.16)) { openMenuFor = "u103" }
            }
            #endif
        }
        .overlay(alignment: .center) {
            if loading && info == nil {
                ProgressView().controlSize(.large).tint(CC.green)
            }
        }
        .sheet(isPresented: $showInvite) {
            GroupInvitePicker(friends: engine.friends) { ids in
                Task {
                    do {
                        try await CCAPI.shared.groupInvite(id: groupId, userIds: ids)
                        await load()
                        onChanged?()
                        engine.toast = "邀请已发送"
                    } catch { engine.toast = error.localizedDescription }
                }
            }
        }
        .sheet(item: $editor) { kind in
            EditorSheet(title: kind.title, hint: kind.hint, initial: editorText, multiline: kind.multiline) { text in
                apply(kind, text)
            }
        }
        .alert("移出群聊", isPresented: Binding(get: { confirmKick != nil }, set: { if !$0 { confirmKick = nil } })) {
            Button("移出", role: .destructive) { if let m = confirmKick { kick(m.id) }; confirmKick = nil }
            Button("取消", role: .cancel) { confirmKick = nil }
        } message: {
            Text("确定把「\(confirmKick?.nickname ?? "该成员")」移出群聊？对方会收到一条系统提示，之后不再接收该群消息。")
        }
        .confirmationDialog(adminConfirmText, isPresented: Binding(get: { confirmAdmin != nil },
                                                                set: { if !$0 { confirmAdmin = nil } }),
                            titleVisibility: .visible) {
            Button(confirmAdminActionLabel) {
                if let m = confirmAdmin { admin(m.id, add: m.role != "admin") }
                confirmAdmin = nil
            }
            Button("取消", role: .cancel) { confirmAdmin = nil }
        }
        .confirmationDialog("删除聊天记录", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("删除", role: .destructive) { clearHistory() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("只清空你这边的记录，群成员各自的记录不受影响。")
        }
        .confirmationDialog("退出群聊", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("退出群聊", role: .destructive) { leave() }
            Button("取消", role: .cancel) {}
        } message: {
            Text(leaveTip)
        }
    }

    // MARK: 头部（.gp-head：绿色渐变 → 透明，底部分隔线）

    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("群聊信息").font(.system(size: 12)).foregroundColor(CC.text3)
                Spacer()
                Button { onBack() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 14)

            HStack(spacing: 13) {
                CCAvatar(url: nil, name: info?.name ?? "群", size: 54, radius: 14, tint: info?.avatar)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(info?.name ?? "群聊")
                            .font(.system(size: 16.5, weight: .semibold))
                            .foregroundColor(CC.text)
                            .lineLimit(1)
                        if canManage {
                            Button {
                                editorText = info?.name ?? ""
                                editor = .name
                            } label: {
                                CCIconView("i-pencil", size: 13, color: CC.text3)
                                    .frame(width: 24, height: 24)
                                    .background(CC.hover)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("\(info?.memberCount ?? members.count) 位成员 · \(info?.onlineCount ?? members.filter { $0.online == true }.count) 人在线")
                        .font(.system(size: 11.5)).foregroundColor(CC.text3)
                    Text(ownerLine).font(.system(size: 11.5)).foregroundColor(CC.text2)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .background(
            LinearGradient(colors: [CC.green.opacity(0.09), .clear],
                           startPoint: .top, endPoint: .bottom)
        )
        .overlay(alignment: .bottom) { Rectangle().fill(CC.line).frame(height: 0.5) }
    }

    private var ownerLine: String {
        let name = ownerMember?.nickname ?? "—"
        let ac = info?.adminCount ?? members.filter { $0.role == "admin" }.count
        return "群主：\(name)" + (ac > 0 ? " · 管理员 \(ac) 位" : "")
    }

    // MARK: 群公告

    private var announceSection: some View {
        let text = (info?.announce ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return section {
            VStack(alignment: .leading, spacing: 0) {
                sectionHead(icon: "i-bell", title: "群公告") {
                    if canManage {
                        linkButton(text.isEmpty ? "发布" : "编辑") {
                            editorText = info?.announce ?? ""
                            editor = .announce
                        }
                    }
                }
                Text(text.isEmpty ? "还没有群公告" : text)
                    .font(.system(size: 13))
                    .lineSpacing(4)
                    .foregroundColor(text.isEmpty ? CC.text3 : CC.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(CC.panel)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(text.isEmpty ? CC.line : CC.green).frame(width: 2.5)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                Text(announceNote)
                    .font(.system(size: 11)).foregroundColor(CC.text3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
        }
    }

    private var announceNote: String {
        let a = info?.announce ?? ""
        if !a.isEmpty {
            let by = (info?.announceBy?.isEmpty == false) ? info!.announceBy! : "群主"
            let at = info?.announceAt ?? 0
            return at > 0 ? "\(by) 发布 · \(CCTime.chat(at))" : "\(by) 发布"
        }
        return "群公告由群主或管理员发布，所有成员都能在聊天页顶部看到。"
    }

    // MARK: 我的群昵称

    private var aliasSection: some View {
        let mine = info?.me(myId)
        let alias = mine?.alias ?? ""
        return section {
            VStack(alignment: .leading, spacing: 0) {
                sectionHead(icon: "i-at-sign", title: "我在这群里的昵称") {
                    linkButton("修改") {
                        editorText = alias
                        editor = .aliasSelf
                    }
                }
                if alias.isEmpty {
                    (Text("未设置，当前显示「").foregroundColor(CC.text3)
                     + Text(mine?.realNickname ?? mine?.nickname ?? "我").foregroundColor(CC.text3)
                     + Text("」").foregroundColor(CC.text3))
                        .font(.system(size: 13))
                } else {
                    Text(alias).font(.system(size: 13)).foregroundColor(CC.text)
                }
            }
        }
    }

    // MARK: 群成员

    private var membersSection: some View {
        section {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    CCIconView("i-users", size: 14, color: CC.text3)
                    Text("群成员").font(.system(size: 12.5, weight: .semibold)).foregroundColor(CC.text2)
                    Spacer(minLength: 6)
                    Text("\(info?.memberCount ?? members.count) 人 · \(info?.onlineCount ?? 0) 在线")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                    linkButton("邀请", icon: "i-user-plus") { invite() }
                }
                .padding(.bottom, 9)

                VStack(spacing: 2) {
                    ForEach(members) { m in
                        memberRow(m)
                    }
                }

                Text(membersTip)
                    .font(.system(size: 11)).foregroundColor(CC.text3)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)
                    .padding(.top, 12)
            }
        }
    }

    private var membersTip: String {
        if iAmOwner { return "你是群主：可以邀请好友进群、踢人、设置管理员、修改群名称与群公告。" }
        if iAmAdmin { return "你是管理员：可以邀请好友进群、踢出普通成员、修改群名称与群公告。" }
        return "群内任何成员都可以邀请好友进群；群主与管理员可以发布公告、设置群昵称、移出成员。"
    }

    @ViewBuilder
    private func memberRow(_ m: CCGroupMember) -> some View {
        let me = m.id == myId
        let actions = memberActions(m)
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                CCAvatar(url: m.avatarImage, name: m.nickname ?? "成员", size: 34, radius: 9, tint: m.avatar)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(m.nickname ?? "成员")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(CC.text)
                            .lineLimit(1)
                        if me {
                            Text("我").font(.system(size: 10)).foregroundColor(CC.text3)
                        }
                        if let r = m.roleLabel {
                            RoleTag(text: r, owner: m.isOwnerRole)
                        }
                        if m.kickAt != nil, (m.kickAt ?? 0) > 0 {
                            Text("5 分钟后移出")
                                .font(.system(size: 10)).foregroundColor(CC.danger)
                        }
                    }
                    HStack(spacing: 0) {
                        Text(m.online == true ? "在线" : "离线")
                            .foregroundColor(m.online == true ? CC.green : CC.text3)
                        Text(" · ").foregroundColor(CC.text3).opacity(0.5)
                        Text("CC号 \(m.account ?? "—")").foregroundColor(CC.text3)
                        if let al = m.alias, !al.isEmpty, let real = m.realNickname, !real.isEmpty {
                            Text(" · ").foregroundColor(CC.text3).opacity(0.5)
                            Text("昵称 \(real)").foregroundColor(CC.text3)
                        }
                    }
                    .font(.system(size: 11))
                    .lineLimit(1)
                }
                Spacer(minLength: 0)
                if !actions.isEmpty {
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            openMenuFor = (openMenuFor == m.id) ? nil : m.id
                        }
                    } label: {
                        CCIconView("i-ellipsis-vertical", size: 15, color: CC.text3)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 7)

            if openMenuFor == m.id && !actions.isEmpty {
                HStack(spacing: 6) {
                    ForEach(actions) { a in
                        Button { openMenuFor = nil; a.run() } label: {
                            HStack(spacing: 5) {
                                CCIconView(a.icon, size: 13, color: a.danger ? Color(hexInt: 0xC8342B) : CC.text2)
                                Text(a.title)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(a.danger ? Color(hexInt: 0xC8342B) : CC.text2)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 27)
                            .background(CC.card)
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(CC.line, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 50)
                .padding(.trailing, 6)
                .padding(.bottom, 9)
                .transition(.opacity)
            }
        }
    }

    private struct MemberAction: Identifiable {
        var id: String
        var icon: String
        var title: String
        var danger: Bool = false
        var run: () -> Void
    }

    private func memberActions(_ m: CCGroupMember) -> [MemberAction] {
        let me = m.id == myId
        let official = m.official == true || m.officialType == "platform" || m.officialType == "group"
        var out: [MemberAction] = []
        let canAlias = canManage || me
        if canAlias {
            out.append(MemberAction(id: "alias", icon: "i-pencil", title: "修改群昵称") { [self] in
                editorText = m.alias ?? ""
                editor = .aliasOf(m)
            })
        }
        if iAmOwner && !me && !m.isOwnerRole {
            let isAdmin = m.role == "admin"
            out.append(MemberAction(id: "admin",
                                    icon: isAdmin ? "i-user-minus" : "i-user-check",
                                    title: isAdmin ? "取消管理员" : "设为管理员") { [self] in
                confirmAdmin = m
            })
        }
        let canKick = !me && !official && !m.isOwnerRole && (iAmOwner || (iAmAdmin && m.role == "member"))
        if canKick {
            out.append(MemberAction(id: "kick", icon: "i-user-minus", title: "移出群聊", danger: true) { [self] in
                confirmKick = m
            })
        }
        return out
    }

    // MARK: 删除记录 / 退群

    private var clearSection: some View {
        section {
            VStack(alignment: .leading, spacing: 0) {
                Button { confirmClear = true } label: {
                    HStack(spacing: 6) {
                        CCIconView("i-x", size: 14, color: CC.text2)
                        Text("删除聊天记录").font(.system(size: 13.5, weight: .medium)).foregroundColor(CC.text2)
                        Spacer(minLength: 0)
                    }
                    .frame(height: 38)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .background(CC.panel)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Text("只清空你这边的记录，群成员各自的记录不受影响；云端数据保留 30 天用于合规与客服核查，之后自动归档清理。")
                    .font(.system(size: 11)).foregroundColor(CC.text3)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
        }
    }

    private var leaveTip: String {
        if iAmOwner { return "你是群主，退出后群主会自动转让给最早加入的成员，群里会留一条系统提示。" }
        return "退出后就不再接收这个群的消息，会话会从聊天列表里移除；群里的聊天记录对其他人仍然保留。"
    }

    private var leaveSection: some View {
        section(last: true) {
            VStack(alignment: .leading, spacing: 0) {
                Button { confirmLeave = true } label: {
                    HStack(spacing: 6) {
                        CCIconView("i-log-out", size: 14, color: Color(hexInt: 0xC8342B))
                        Text("退出群聊").font(.system(size: 13.5, weight: .medium)).foregroundColor(Color(hexInt: 0xC8342B))
                        Spacer(minLength: 0)
                    }
                    .frame(height: 38)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .background(Color(hexInt: 0xC8342B).opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Text(leaveTip)
                    .font(.system(size: 11)).foregroundColor(CC.text3)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
        }
    }

    // MARK: 小件

    @ViewBuilder
    private func section<C: View>(last: Bool = false, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) {
                if !last { Rectangle().fill(CC.line).frame(height: 0.5) }
            }
    }

    private func sectionHead<A: View>(icon: String, title: String,
                                     @ViewBuilder accessory: () -> A) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 5) {
                CCIconView(icon, size: 14, color: CC.text3)
                Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundColor(CC.text2)
            }
            Spacer(minLength: 6)
            accessory()
        }
        .padding(.bottom, 9)
    }

    private func linkButton(_ title: String, icon: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                if let icon { CCIconView(icon, size: 13, color: CC.greenDark) }
                Text(title).font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(CC.greenDark)
            }
            .padding(.horizontal, 6)
            .frame(height: 22)
            .background(CC.greenSoft)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var adminConfirmText: String {
        guard let m = confirmAdmin else { return "" }
        return m.role == "admin" ? "确定取消「\(m.nickname ?? "该成员")」的管理员身份？"
                                : "确定把「\(m.nickname ?? "该成员")」设为群管理员？管理员可以踢人、改群名称与群公告。"
    }
    private var confirmAdminActionLabel: String {
        guard let m = confirmAdmin else { return "确定" }
        return m.role == "admin" ? "取消管理员" : "设为管理员"
    }

    // MARK: 数据

    private func load() async {
        do {
            let g = try await Self.fetchInfo(groupId: groupId)
            withAnimation(.easeOut(duration: 0.18)) {
                info = g
                loading = false
            }
        } catch {
            loading = false
            engine.toast = error.localizedDescription
        }
    }

    private static func fetchInfo(groupId: String) async throws -> CCGroupInfo? {
        #if targetEnvironment(simulator)
        if let g = CCSimDemo.groupInfo(groupId) { return g }
        #endif
        return try await CCAPI.shared.groupInfo(id: groupId)
    }

    private func apply(_ kind: EditorKind, _ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            do {
                switch kind {
                case .name:
                    try await CCAPI.shared.groupPatch(id: groupId, fields: ["name": t])
                case .announce:
                    try await CCAPI.shared.groupPatch(id: groupId, fields: ["announce": t])
                case .aliasSelf:
                    try await CCAPI.shared.groupNickname(id: groupId, nickname: t, userId: nil)
                case .aliasOf(let m):
                    try await CCAPI.shared.groupNickname(id: groupId, nickname: t, userId: m.id)
                }
                await load()
                onChanged?()
                engine.toast = kind.id == "name" ? "群名称已修改"
                    : (kind.id == "announce" ? "群公告已更新" : "群昵称已更新")
            } catch { engine.toast = error.localizedDescription }
        }
    }

    @State private var showInvite = false

    private func invite() {
        showInvite = true
    }

    private func admin(_ userId: String, add: Bool) {
        Task {
            do {
                try await CCAPI.shared.groupAdmin(id: groupId, userId: userId, add: add)
                await load()
                onChanged?()
                engine.toast = add ? "已设为管理员" : "已取消管理员"
            } catch { engine.toast = error.localizedDescription }
        }
    }

    private func kick(_ userId: String) {
        Task {
            do {
                try await CCAPI.shared.groupKick(id: groupId, userId: userId)
                await load()
                onChanged?()
                engine.toast = "已移出群聊"
            } catch { engine.toast = error.localizedDescription }
        }
    }

    private func clearHistory() {
        engine.toast = "已删除本地聊天记录"
        onChanged?()
    }

    private func leave() {
        Task {
            do {
                try await CCAPI.shared.groupLeave(id: groupId)
                engine.toast = "已退出群聊"
                onBack()
            } catch { engine.toast = error.localizedDescription }
        }
    }
}

// MARK: - 群主 / 管理员小标签（.gm-role）

struct RoleTag: View {
    var text: String
    var owner: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundColor(owner ? Color(hexInt: 0x8A5A00) : Color(hexInt: 0x0A6D47))
            .padding(.horizontal, 5)
            .frame(height: 15)
            .background(
                Group {
                    if owner {
                        LinearGradient(colors: [Color(hexInt: 0xFFF1CC), Color(hexInt: 0xFFE2A6)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    } else {
                        CC.greenSoft
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(owner ? Color(hexInt: 0xBE8200).opacity(0.22) : CC.green.opacity(0.18), lineWidth: 1))
    }
}

// MARK: - 文本编辑弹层（对齐网页版 editGroupField 的 modal）

struct EditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var hint: String
    var initial: String
    var multiline: Bool
    var onSave: (String) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                if multiline {
                    TextEditor(text: $text)
                        .font(.system(size: 14))
                        .lineSpacing(5)
                        .padding(8)
                        .frame(minHeight: 110)
                        .background(CC.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(CC.line, lineWidth: 1))
                        .focused($focused)
                } else {
                    TextField("请输入", text: $text)
                        .font(.system(size: 14))
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(CC.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .focused($focused)
                }
                Text(hint).font(.system(size: 11.5)).foregroundColor(CC.text3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(CC.card)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { onSave(text); dismiss() }
                        .font(.system(size: 15, weight: .semibold))
                }
            }
        }
        .presentationDetents([multiline ? .medium : .height(240)])
        .onAppear { text = initial; focused = true }
    }
}

// MARK: - 邀请好友进群（网页版 gp-invite → 群邀请弹层）

struct GroupInvitePicker: View {
    var friends: [CCUser]
    var onDone: ([String]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Set<String> = []
    @State private var query = ""

    private var list: [CCUser] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return friends }
        return friends.filter { ($0.displayName).localizedCaseInsensitiveContains(q) || ($0.account ?? "").contains(q) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    CCIconView("i-search", size: 16, color: CC.text3)
                    TextField("搜索好友", text: $query)
                        .font(.system(size: 14))
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            CCIconView("i-x", size: 14, color: CC.text3)
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(CC.panel)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.horizontal, 16).padding(.top, 8)

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(list) { f in
                            Button {
                                if picked.contains(f.id) { picked.remove(f.id) } else { picked.insert(f.id) }
                            } label: {
                                HStack(spacing: 10) {
                                    CCAvatar(url: f.avatarImage, name: f.displayName, size: 36, radius: 9)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(f.displayName).font(.system(size: 15)).foregroundColor(CC.text)
                                        Text("CC号 \(f.account ?? "—")")
                                            .font(.system(size: 11)).foregroundColor(CC.text3)
                                    }
                                    Spacer()
                                    ZStack {
                                        Circle()
                                            .stroke(picked.contains(f.id) ? CC.green : CC.line, lineWidth: 1.5)
                                            .frame(width: 22, height: 22)
                                        if picked.contains(f.id) {
                                            Circle().fill(CC.green).frame(width: 22, height: 22)
                                            CCIconView("i-check", size: 13, color: .white)
                                        }
                                    }
                                }
                                .padding(.horizontal, 16).padding(.vertical, 8)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Divider().background(CC.line).padding(.leading, 62)
                        }
                    }
                    .padding(.top, 6)
                }
            }
            .background(CC.card)
            .navigationTitle("邀请成员")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(picked.isEmpty ? "邀请" : "邀请(\(picked.count))") {
                        onDone(Array(picked)); dismiss()
                    }
                    .disabled(picked.isEmpty)
                }
            }
        }
    }
}
