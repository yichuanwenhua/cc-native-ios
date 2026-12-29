import SwiftUI

/// 通讯录：新朋友 / 群聊 / 好友（对齐网页版 #listContainer 的通讯录流）
@MainActor
struct ContactsView: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    @State private var showGroups = false

    private var groups: [ConvRow] { engine.conversations.filter { $0.type == "group" } }
    private var friends: [CCUser] {
        engine.friends.sorted { a, b in
            let ra = a.remark?.isEmpty == false ? (a.remark ?? "") : a.displayName
            let rb = b.remark?.isEmpty == false ? (b.remark ?? "") : b.displayName
            return ra.localizedCompare(rb) == .orderedAscending
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            headerText
            ScrollView {
                VStack(spacing: 12) {
                    CCGroup {
                        row(icon: "person.badge.plus", color: CC.gold2, title: "新的朋友",
                            detail: engine.requestCount > 0 ? "\(engine.requestCount)" : nil) {
                            nav.push(.newFriends)
                        }
                        CCDivider()
                        row(icon: "bubble.left.and.bubble.right.fill", color: CC.green, title: "群聊",
                            detail: groups.isEmpty ? nil : "\(groups.count)") {
                            showGroups = true
                        }
                    }

                    CCGroup(title: "好友 \(friends.count)") {
                        ForEach(Array(friends.enumerated()), id: \.element.id) { idx, f in
                            Button {
                                if let conv = conversationId(for: f) {
                                    nav.select(conv)
                                } else {
                                    nav.push(.profile(f.id))
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack(alignment: .topTrailing) {
                                        CCAvatar(url: f.avatarImage, name: f.displayName, size: 42)
                                        Circle()
                                            .fill(f.onlineNow ? CC.green : Color.clear)
                                            .frame(width: 9, height: 9)
                                            .overlay(Circle().stroke(CC.card, lineWidth: 1.5))
                                            .offset(x: 1, y: 1)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 5) {
                                            Text(f.remark?.isEmpty == false ? (f.remark ?? "") : f.displayName)
                                                .font(.system(size: 16)).foregroundColor(CC.text)
                                            if f.isVIP { CCVIPTag() }
                                            if f.isOfficialAccount { CCOfficialTag(type: f.officialTypeValue) }
                                        }
                                        if let sig = f.signature, !sig.isEmpty {
                                            Text(sig).font(.system(size: 12)).foregroundColor(CC.text3).lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    CCIconView("chevron.right", size: 13, color: CC.text3.opacity(0.8))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(CC.text3.opacity(0.8))
                                }
                                .padding(.horizontal, 14).frame(height: 62)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(CCRowButtonStyle())
                            if idx < friends.count - 1 { CCDivider(inset: 68) }
                        }
                        if friends.isEmpty {
                            Text("还没有好友，点右上角「+」添加")
                                .font(.system(size: 13)).foregroundColor(CC.text3)
                                .frame(maxWidth: .infinity).padding(.vertical, 26)
                        }
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
        .sheet(isPresented: $showGroups) {
            NavigationStack {
                List {
                    ForEach(groups) { g in
                        Button {
                            showGroups = false
                            nav.select(g.convId)
                        } label: {
                            HStack(spacing: 12) {
                                CCAvatar(url: g.peerAvatarImage, name: g.title, size: 38)
                                Text(g.title).font(.system(size: 15)).foregroundColor(CC.text)
                                Spacer()
                            }
                        }
                    }
                    if groups.isEmpty {
                        Text("还没有群聊").font(.system(size: 13)).foregroundColor(CC.text3)
                    }
                }
                .navigationTitle("群聊")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { showGroups = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var headerText: some View {
        HStack {
            Text("通讯录").font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
            Spacer()
            Button { nav.push(.addFriend) } label: {
                CCIconView("i-user-round-plus", size: 19, color: CC.text2)
                    .font(.system(size: 18)).foregroundColor(CC.text)
                    .frame(width: 32, height: 32)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: CC.headH)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)
    }

    private func row(icon: String, color: Color, title: String, detail: String?, action: @escaping () -> Void) -> some View {
        CCRow(icon: icon, iconColor: color, title: title, detail: detail, action: action)
    }

    private func conversationId(for user: CCUser) -> String? {
        let id = "d:" + [engine.myId, user.id].sorted().joined(separator: ":")
        return engine.conversations.contains(where: { $0.convId == id }) ? id : nil
    }
}

// MARK: - 加好友

@MainActor
struct AddFriendPage: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var onBack: () -> Void

    @State private var account = ""
    @State private var found: CCSearchUser? = nil
    @State private var note = ""
    @State private var busy = false

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "添加好友", onBack: onBack)
            ScrollView {
                VStack(spacing: 14) {
                    CCGroup(footer: "需要输入完整 CC 号，不支持模糊搜索") {
                        HStack(spacing: 10) {
                            TextField("输入 CC 号", text: $account)
                                .textFieldStyle(.plain).font(.system(size: 16))
                                .keyboardType(.numberPad)
                            Button("搜索") { search() }
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(CC.green)
                                .disabled(account.isEmpty || busy)
                        }
                        .padding(.horizontal, 14).frame(height: 52)
                    }

                    if let u = found {
                        CCGroup {
                            HStack(spacing: 12) {
                                CCAvatar(url: u.avatarImage, name: u.nickname ?? u.account ?? "用户", size: 48)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(u.nickname ?? u.account ?? "用户")
                                        .font(.system(size: 16)).foregroundColor(CC.text)
                                    Text("CC号 \(u.account ?? "")")
                                        .font(.system(size: 12)).foregroundColor(CC.text3)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 14).frame(height: 70)
                            CCDivider()
                            HStack {
                                TextField("验证消息（可选）", text: $note)
                                    .textFieldStyle(.plain).font(.system(size: 14))
                                Button(u.isFriend == true ? "已是好友" : (u.pending == true ? "已申请" : "加为好友")) {
                                    add(u)
                                }
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12).frame(height: 30)
                                .background(CC.green).clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .disabled(u.isFriend == true || u.pending == true || busy)
                            }
                            .padding(.horizontal, 14).frame(height: 50)
                        }
                    }

                    CCGroup {
                        CCRow(icon: "qrcode", title: "扫一扫", subtitle: "扫二维码加好友") { nav.push(.scan) }
                        CCDivider()
                        CCRow(icon: "qrcode.viewfinder", title: "我的二维码", subtitle: "亮出我的码让对方扫") {
                            nav.push(.profile(engine.myId))
                        }
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
    }

    private func search() {
        let q = account.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        busy = true
        Task {
            do {
                let list = try await CCAPI.shared.searchUsers(account: q)
                found = list.first
                if found == nil { engine.toast = "没有找到这个 CC 号" }
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }

    private func add(_ u: CCSearchUser) {
        busy = true
        Task {
            do {
                try await CCAPI.shared.addFriendRequest(userId: u.id, note: note)
                engine.toast = "好友申请已发送"
                found = CCSearchUser(id: u.id, account: u.account, nickname: u.nickname,
                                     avatar: u.avatar, avatarImage: u.avatarImage, official: u.official,
                                     isFriend: u.isFriend, pending: true, incoming: u.incoming)
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 新的朋友

@MainActor
struct NewFriendsPage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void
    @State private var incoming: [CCFriendRequestRow] = []
    @State private var outgoing: [CCFriendRequestRow] = []
    @State private var loading = true

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "新的朋友", onBack: onBack)
            ScrollView {
                VStack(spacing: 12) {
                    CCGroup(title: "收到的申请") {
                        if incoming.isEmpty && !loading {
                            Text("暂时没有新的申请").font(.system(size: 13)).foregroundColor(CC.text3)
                                .frame(maxWidth: .infinity).padding(.vertical, 24)
                        }
                        ForEach(incoming) { r in
                            HStack(spacing: 12) {
                                CCAvatar(url: r.user?.avatarImage, name: r.user?.displayName ?? "用户", size: 42)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.user?.displayName ?? "用户")
                                        .font(.system(size: 16)).foregroundColor(CC.text)
                                    Text(r.note?.isEmpty == false ? (r.note ?? "") : "请求加你为好友")
                                        .font(.system(size: 12)).foregroundColor(CC.text3).lineLimit(1)
                                }
                                Spacer()
                                if r.status == "pending" {
                                    Button("接受") { handle(r, true) }
                                        .font(.system(size: 13, weight: .medium)).foregroundColor(.white)
                                        .padding(.horizontal, 10).frame(height: 28)
                                        .background(CC.green).clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    Button("拒绝") { handle(r, false) }
                                        .font(.system(size: 13)).foregroundColor(CC.text3)
                                } else {
                                    Text(r.status == "accepted" ? "已通过" : "已拒绝")
                                        .font(.system(size: 12)).foregroundColor(CC.text3)
                                }
                            }
                            .padding(.horizontal, 14).frame(height: 62)
                        }
                    }

                    if !outgoing.isEmpty {
                        CCGroup(title: "我发出的申请") {
                            ForEach(outgoing) { r in
                                HStack(spacing: 12) {
                                    CCAvatar(url: r.user?.avatarImage, name: r.user?.displayName ?? "用户", size: 38)
                                    Text(r.user?.displayName ?? "用户")
                                        .font(.system(size: 15)).foregroundColor(CC.text)
                                    Spacer()
                                    Text(r.status == "accepted" ? "已通过" : (r.status == "rejected" ? "已拒绝" : "等待验证"))
                                        .font(.system(size: 12)).foregroundColor(CC.text3)
                                }
                                .padding(.horizontal, 14).frame(height: 56)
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

    private func load() async {
        do {
            let r = try await CCAPI.shared.friendRequests()
            incoming = r.incoming ?? []
            outgoing = r.outgoing ?? []
        } catch { engine.toast = error.localizedDescription }
        loading = false
    }

    private func handle(_ r: CCFriendRequestRow, _ accept: Bool) {
        Task {
            do {
                try await CCAPI.shared.handleFriendRequest(id: r.id, accept: accept)
                try? await engine.bootstrap()
                await load()
            } catch { engine.toast = error.localizedDescription }
        }
    }
}
