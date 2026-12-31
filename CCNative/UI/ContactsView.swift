import SwiftUI

/// 通讯录：与网页版 renderContacts 一致
/// 搜索框 + 三条入口（新的朋友 / 添加好友 / 群聊）+ 按拼音首字母分组的好友列表
@MainActor
struct ContactsView: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    @State private var query = ""
    @State private var showGroups = false

    private var groups: [ConvRow] { engine.conversations.filter { $0.type == "group" } }

    private var friends: [CCUser] {
        var list = engine.friends
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty {
            list = list.filter {
                $0.displayName.lowercased().contains(q) || ($0.account ?? "").lowercased().contains(q)
            }
        }
        return list
    }

    private struct LetterSection: Identifiable {
        let letter: String
        let users: [CCUser]
        var id: String { letter }
    }

    /// 分字母段：与网页版 nameInitial 一致（英文取首字母大写，中文按拼音边界，其余归 #）
    private var sections: [LetterSection] {
        var map: [String: [CCUser]] = [:]
        for f in friends { map[CCContactIndex.initial(f.displayName), default: []].append(f) }
        var keys = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".filter { map[String($0)] != nil }.map { String($0) }
        if map["#"] != nil { keys.append("#") }
        return keys.map { k in
            LetterSection(letter: k, users: (map[k] ?? []).sorted { zhCompare($0.displayName, $1.displayName) })
        }
    }

    private func zhCompare(_ a: String, _ b: String) -> Bool {
        a.compare(b, options: [], range: nil, locale: Locale(identifier: "zh_Hans_CN")) == .orderedAscending
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 0) {
                    searchBox.padding(.horizontal, 10).padding(.top, 10)

                    VStack(spacing: 0) {
                        entry(icon: "i-user-round-plus", bg: Color(red: 240 / 255, green: 160 / 255, blue: 32 / 255),
                              title: "新的朋友",
                              sub: engine.requestCount > 0
                                ? "\(engine.requestCount) 条待处理的好友申请" : "查看好友申请与验证消息",
                              badge: engine.requestCount > 0 ? "\(engine.requestCount)" : nil) {
                            nav.push(.newFriends)
                        }
                        entry(icon: "i-search", bg: CC.green,
                              title: "添加好友", sub: "搜索 CC 号或昵称，先看主页再加") {
                            nav.push(.addFriend)
                        }
                        entry(icon: "i-users", bg: Color(red: 76 / 255, green: 139 / 255, blue: 245 / 255),
                              title: "群聊", sub: "\(groups.count) 个群聊 · 发起群聊") {
                            showGroups = true
                        }
                    }
                    .padding(.horizontal, 2)

                    Text("好友（\(engine.friends.count)）")
                        .font(.system(size: 12)).foregroundColor(CC.text3)
                        .tracking(0.4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10).padding(.top, 16).padding(.bottom, 6)

                    if sections.isEmpty {
                        Text(query.isEmpty ? "还没有好友，点右上角添加" : "没有匹配的好友")
                            .font(.system(size: 13)).foregroundColor(CC.text3)
                            .frame(maxWidth: .infinity).padding(.vertical, 26)
                    } else {
                        ForEach(sections) { sec in
                            Text(sec.letter)
                                .font(.system(size: 11.5, weight: .semibold)).foregroundColor(CC.text3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 3)
                            ForEach(sec.users) { f in
                                Button { nav.push(.profile(f.id)) } label: { friendRow(f) }
                                    .buttonStyle(CCRowButtonStyle())
                            }
                        }
                    }
                    Spacer(minLength: 20)
                }
            }
        }
        .background(CC.bg)
        .sheet(isPresented: $showGroups) { groupsSheet }
    }

    private var header: some View {
        HStack {
            Text("通讯录").font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
            Spacer()
            Button { nav.push(.addFriend) } label: {
                CCIconView("i-user-round-plus", size: 19, color: CC.text)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .frame(height: CC.headH)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)
    }

    private var searchBox: some View {
        HStack(spacing: 6) {
            CCIconView("i-search", size: 16, color: CC.text3)
            TextField("搜索好友", text: $query)
                .textFieldStyle(.plain).font(.system(size: 13.5))
            if !query.isEmpty {
                Button { query = "" } label: {
                    CCIconView("i-x", size: 15, color: CC.text3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(CC.hover)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func entry(icon: String, bg: Color, title: String, sub: String, badge: String? = nil,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(bg)
                    CCIconView(icon, size: 22, color: .white)
                }
                .frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(title).font(.system(size: 14.5, weight: .medium)).foregroundColor(CC.text)
                        if let badge {
                            Text(badge)
                                .font(.system(size: 11, weight: .medium)).foregroundColor(.white)
                                .padding(.horizontal, 5).frame(minWidth: 17, minHeight: 17)
                                .background(Color(red: 231 / 255, green: 76 / 255, blue: 76 / 255))
                                .clipShape(Capsule())
                        }
                    }
                    Text(sub).font(.system(size: 12)).foregroundColor(CC.text3).lineLimit(1)
                }
                Spacer(minLength: 0)
                CCIconView("i-chevron-right", size: 17, color: CC.text3)
            }
            .padding(10)
            .contentShape(Rectangle())
        }
        .buttonStyle(CCRowButtonStyle())
    }

    private func friendRow(_ f: CCUser) -> some View {
        HStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                CCAvatar(url: f.avatarImage, name: f.displayName, size: 42, tint: f.avatar)
                if f.onlineNow {
                    Circle().fill(CC.green).frame(width: 9, height: 9)
                        .overlay(Circle().stroke(CC.bg, lineWidth: 1.5))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(f.remark?.isEmpty == false ? (f.remark ?? "") : f.displayName)
                        .font(.system(size: 15.5)).foregroundColor(CC.text).lineLimit(1)
                    if f.isVIP { CCVIPTag() }
                    if f.isOfficialAccount { CCOfficialTag(type: f.officialTypeValue) }
                }
                Text(f.onlineNow ? "在线" : "CC号：\(f.account ?? "")")
                    .font(.system(size: 12))
                    .foregroundColor(f.onlineNow ? CC.green : CC.text3)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    private var groupsSheet: some View {
        NavigationStack {
            List {
                ForEach(groups) { g in
                    Button {
                        showGroups = false
                        nav.select(g.convId)
                    } label: {
                        HStack(spacing: 12) {
                            CCAvatar(url: g.peerAvatarImage, name: g.title, size: 38, tint: g.peerAvatar)
                            Text(g.title).font(.system(size: 15)).foregroundColor(CC.text)
                            Spacer()
                        }
                    }
                }
                if groups.isEmpty {
                    Text("还没有群聊 · 从消息页右上角发起").font(.system(size: 13)).foregroundColor(CC.text3)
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

// MARK: - 拼音首字母（复刻网页版 PY_BOUNDS + Intl.Collator('zh-Hans-CN')）

enum CCContactIndex {
    private static let bounds: [(String, String)] = [
        ("A", "阿"), ("B", "八"), ("C", "嚓"), ("D", "搭"), ("E", "蛾"), ("F", "发"),
        ("G", "噶"), ("H", "哈"), ("J", "讥"), ("K", "喀"), ("L", "垃"), ("M", "妈"),
        ("N", "拿"), ("O", "哦"), ("P", "啪"), ("Q", "期"), ("R", "然"), ("S", "撒"),
        ("T", "塌"), ("W", "挖"), ("X", "昔"), ("Y", "压"), ("Z", "匝"),
    ]

    static func initial(_ name: String) -> String {
        let s = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = s.first else { return "#" }
        if first.isASCII, first.isLetter { return String(first).uppercased() }
        let str = String(first)
        guard str.range(of: "\\p{Han}", options: .regularExpression) != nil else { return "#" }
        var letter = "A"
        for (l, b) in bounds {
            if str.compare(b, options: [], range: nil, locale: Locale(identifier: "zh_Hans_CN")) != .orderedAscending {
                letter = l
            } else {
                break
            }
        }
        return letter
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
                                CCAvatar(url: u.avatarImage, name: u.nickname ?? u.account ?? "用户", size: 48, tint: u.avatar)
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
        .onAppear {
            #if targetEnvironment(simulator)
            if CCSimSeed.enabled, account.isEmpty {
                let u = CCSimDemo.addFriendSearch()
                account = u.account ?? ""
                found = u
            }
            #endif
        }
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
        #if targetEnvironment(simulator)
        if CCSimSeed.enabled {
            let r = CCSimDemo.friendRequests()
            incoming = r.incoming ?? []
            outgoing = r.outgoing ?? []
            loading = false
            return
        }
        #endif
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
