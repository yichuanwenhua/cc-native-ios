import SwiftUI

/// 消息列表（对齐网页版 #listContainer 的会话流）
@MainActor
struct SessionListView: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    @State private var keyword = ""
    @State private var searching = false
    @State private var searchHits: [CCSearchUser] = []
    @State private var msgHits: [CCSearchMsgHit] = []
    @State private var msgBusy = false
    @State private var searchTask: Task<Void, Never>? = nil
    @State private var showNewGroup = false
    @State private var remarkRow: ConvRow? = nil
    @State private var remarkText = ""
    @State private var deleteRow: ConvRow? = nil

    private var rows: [ConvRow] {
        // 与网页版 renderChatList 一致：按最后一条消息时间倒序，时间相同让官方号靠前
        let list = engine.conversations.sorted {
            if $0.updatedAt != $1.updatedAt { return $0.updatedAt > $1.updatedAt }
            return ($0.official ? 1 : 0) > ($1.official ? 1 : 0)
        }
        guard !keyword.isEmpty else { return list }
        return list.filter { $0.title.localizedCaseInsensitiveContains(keyword) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if searching && !keyword.isEmpty {
                searchResults
            } else {
                listBody
            }
        }
        .background(CC.bg)
        .onAppear {
            #if targetEnvironment(simulator)
            if keyword.isEmpty, !CCSimSeed.listSearchQuery.isEmpty {
                keyword = CCSimSeed.listSearchQuery
                searching = true
                debounceSearch()
            }
            #endif
        }
        .sheet(isPresented: $showNewGroup) {
            NewGroupSheet(friends: engine.friends) { convId in
                showNewGroup = false
                nav.select(convId)
            }
        }
        .alert("改备注", isPresented: Binding(get: { remarkRow != nil }, set: { if !$0 { remarkRow = nil } })) {
            TextField("备注名", text: $remarkText)
            Button("取消", role: .cancel) { remarkRow = nil }
            Button("保存") {
                guard let r = remarkRow else { return }
                let name = remarkText.trimmingCharacters(in: .whitespacesAndNewlines)
                remarkRow = nil
                Task {
                    do {
                        _ = try await CCAPI.shared.setRemark(friendId: r.peerId, remark: name)
                        engine.reloadLocal()
                        engine.toast = "已更新备注"
                    } catch { engine.toast = error.localizedDescription }
                }
            }
        }
        .confirmationDialog("删除会话", isPresented: Binding(get: { deleteRow != nil }, set: { if !$0 { deleteRow = nil } }), titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                guard let r = deleteRow else { return }
                deleteRow = nil
                Task {
                    do {
                        try await CCAPI.shared.deleteConversation(r.convId)
                        engine.reloadLocal()
                        engine.toast = "已删除"
                    } catch { engine.toast = error.localizedDescription }
                }
            }
            Button("取消", role: .cancel) { deleteRow = nil }
        } message: {
            Text(deleteRow?.title ?? "")
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    CCIconView("i-search", size: 16, color: CC.text3)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(CC.text3)
                    TextField("搜索", text: $keyword, onEditingChanged: { editing in
                        searching = editing
                        if !editing { searchHits = [] }
                    })
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                    .onSubmit { runSearch() }
                    .onChange(of: keyword) { v in
                        if v.isEmpty {
                            searchHits = []
                            msgHits = []
                            msgBusy = false
                            searchTask?.cancel()
                        } else {
                            debounceSearch()
                        }
                    }
                    if !keyword.isEmpty {
                        Button { keyword = ""; searchHits = []; msgHits = [] } label: {
                            CCIconView("i-x", size: 15, color: CC.text3)
                                .font(.system(size: 13))
                                .foregroundColor(CC.text3)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(CC.hover)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                Menu {
                    Button { nav.push(.scan) } label: { Text("扫一扫") }
                    Button { showNewGroup = true } label: { Text("发起群聊") }
                    Button { nav.push(.addFriend) } label: { Text("添加好友") }
                    Button { nav.push(.msgSearch) } label: { Text("搜索聊天记录") }
                } label: {
                    CCIconView("i-circle-plus", size: 19, color: CC.text2)
                        .font(.system(size: 19, weight: .regular))
                        .foregroundColor(CC.text)
                        .frame(width: 32, height: 32)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 4)
        }
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)
    }

    private var listBody: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(rows) { row in
                    CCSwipeRow(actions: [
                        CCSwipeAction(title: "标为已读", color: Color(hexInt: 0x2F7CF6)) {
                            Task { await engine.markRead(row.convId) }
                        },
                        CCSwipeAction(title: "改备注", color: Color(hexInt: 0xEF9C1E)) {
                            remarkText = ""
                            remarkRow = row
                        },
                        CCSwipeAction(title: "删除", color: Color(hexInt: 0xF0564A)) {
                            deleteRow = row
                        }
                    ]) {
                        Button {
                            engine.openConvId = row.convId
                            engine.ensureConversation(convId: row.convId)
                            nav.select(row.convId)
                            Task {
                                await engine.markRead(row.convId)
                                if row.type == "direct" { await engine.ensureMessages(row.convId) }
                            }
                        } label: {
                            SessionRow(row: row)
                        }
                        .buttonStyle(CCRowButtonStyle())
                    }
                }
                if rows.isEmpty {
                    VStack(spacing: 8) {
                        CCIconView("i-messages-square", size: 34, color: CC.text3.opacity(0.5))
                            .font(.system(size: 30, weight: .light)).foregroundColor(CC.text3)
                        Text(keyword.isEmpty ? "还没有聊天" : "没找到相关会话")
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(CC.text2)
                        if keyword.isEmpty {
                            Text("点击右上角，添加好友或发起群聊")
                                .font(.system(size: 12.5)).foregroundColor(CC.text3)
                        }
                    }
                    .padding(.top, 80)
                }
            }
            .padding(.bottom, 8)
        }
        .background(CC.card)
        .refreshable { engine.refreshIfNeeded() }
    }

    private var kw: String { keyword.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 网页版 renderSearchResults：先「好友」，再「聊天记录（N）」
    private var searchResults: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if !searchHits.isEmpty {
                    sectionHeader("好友")
                    ForEach(searchHits) { u in friendHitRow(u) }
                }
                sectionHeader(msgHits.isEmpty ? "聊天记录" : "聊天记录（\(msgHits.count)）")
                if msgBusy {
                    Text("正在搜索聊天记录…")
                        .font(.system(size: 13)).foregroundColor(CC.text3)
                        .frame(maxWidth: .infinity).padding(.vertical, 24)
                } else {
                    ForEach(msgHits) { h in msgHitRow(h) }
                    if msgHits.isEmpty {
                        Text(searchHits.isEmpty ? "没有找到「\(kw)」相关的好友或聊天记录" : "聊天记录里没有匹配内容")
                            .font(.system(size: 13)).foregroundColor(CC.text3)
                            .frame(maxWidth: .infinity).padding(.vertical, 24)
                    }
                }
            }
        }
        .background(CC.card)
    }

    private func sectionHeader(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 12, weight: .medium)).foregroundColor(CC.text3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 6)
            .background(CC.bg)
    }

    private func friendHitRow(_ u: CCSearchUser) -> some View {
        VStack(spacing: 0) {
        Button { nav.push(.profile(u.id)) } label: {
            HStack(spacing: 12) {
                CCAvatar(url: u.avatarImage, name: u.nickname ?? u.account ?? "用户", size: 44, tint: u.avatar)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        highlight(u.nickname ?? u.account ?? "用户")
                            .font(.system(size: 16))
                        if u.official == true { CCOfficialTag() }
                    }
                    Text("CC号 \(u.account ?? "")")
                        .font(.system(size: 12)).foregroundColor(CC.text3)
                }
                Spacer()
            }
            .padding(.horizontal, 14).frame(height: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(CCRowButtonStyle())
        CCDivider(inset: 70)
        }
    }

    private func msgHitRow(_ h: CCSearchMsgHit) -> some View {
        VStack(spacing: 0) {
        Button {
            if let c = h.convId { nav.select(c) }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                CCAvatar(url: nil, name: h.title ?? h.fromName ?? "会话", size: 40)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(h.title ?? h.fromName ?? "会话")
                            .font(.system(size: 14.5, weight: .medium)).foregroundColor(CC.text)
                        Spacer()
                        if let at = h.createdAt {
                            Text(CCTime.short(at)).font(.system(size: 11)).foregroundColor(CC.text3)
                        }
                    }
                    highlight(h.text ?? "[非文本消息]")
                        .font(.system(size: 13)).foregroundColor(CC.text2)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CCRowButtonStyle())
        CCDivider(inset: 66)
        }
    }

    /// 关键词绿色标亮（对应网页版 hlText）
    private func highlight(_ text: String) -> Text {
        let q = kw
        guard !q.isEmpty else { return Text(text) }
        var parts: [Text] = []
        var rest = text[...]
        while let r = rest.range(of: q, options: .caseInsensitive) {
            parts.append(Text(String(rest[rest.startIndex..<r.lowerBound])))
            parts.append(Text(String(rest[r])).foregroundColor(CC.green))
            rest = rest[r.upperBound...]
        }
        parts.append(Text(String(rest)))
        return parts.reduce(Text(""), +)
    }

    private func debounceSearch() {
        searchTask?.cancel()
        let q = kw
        guard !q.isEmpty else { return }
        msgBusy = true
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 240_000_000)
            if Task.isCancelled { return }
            // 好友：本地按昵称 / CC 号筛（网页版 searchFriendList 同样是本地过滤）
            let k = q.lowercased()
            let local = engine.friends.filter {
                $0.displayName.lowercased().contains(k) || ($0.account ?? "").lowercased().contains(k)
            }
            #if targetEnvironment(simulator)
            if CCSimSeed.enabled {
                searchHits = local.map {
                    CCSearchUser(id: $0.id, account: $0.account, nickname: $0.nickname,
                                 avatar: $0.avatar, avatarImage: $0.avatarImage, official: $0.official,
                                 isFriend: true, pending: false, incoming: false)
                }
                msgHits = CCSimDemo.searchHits(q)
                msgBusy = false
                return
            }
            #endif
            do {
                let users = try await CCAPI.shared.searchUsers(account: q)
                if !Task.isCancelled { searchHits = users }
            } catch { if !Task.isCancelled { searchHits = [] } }
            do {
                let hits = try await CCAPI.shared.searchMessages(q: q)
                if !Task.isCancelled { msgHits = hits }
            } catch { if !Task.isCancelled { msgHits = [] } }
            msgBusy = false
        }
    }

    private func runSearch() {
        let q = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        Task {
            do { searchHits = try await CCAPI.shared.searchUsers(account: q) }
            catch { engine.toast = error.localizedDescription }
        }
    }
}

private struct SessionRow: View {
    var row: ConvRow
    @EnvironmentObject private var engine: SyncEngine

    /// 网页版列表昵称后的会员标：好友资料里带 vip 才显示
    private var peerVip: Bool {
        guard !row.isGroup, !row.peerId.isEmpty else { return false }
        return engine.friends.first(where: { $0.id == row.peerId })?.vip != nil
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                ZStack(alignment: .bottomTrailing) {
                    CCAvatar(url: row.peerAvatarImage, name: row.title, size: 46, tint: row.peerAvatar)
                    // 网页版 avatarHtml 的在线小圆点
                    if row.online && !row.isGroup {
                        Circle()
                            .fill(Color(hexInt: 0x07c160))
                            .frame(width: 11, height: 11)
                            .overlay(Circle().stroke(CC.bg, lineWidth: 2))
                            .offset(x: 1, y: 1)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(row.title)
                        .font(.system(size: 16)).foregroundColor(CC.text)
                        .lineLimit(1)
                    if row.official { CCOfficialTag() }
                    if peerVip { CCVIPTag() }
                    Spacer(minLength: 4)
                    Text(CCTime.short(row.lastAt))
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                }
                // 网页版 .conv-preview.has-at：「谁 在群内 @ 了你」
                if !row.atMeBy.isEmpty {
                    (Text(row.atMeBy + " ").foregroundColor(CC.text)
                     + Text("在群内").foregroundColor(CC.text2)
                     + Text("@").foregroundColor(CC.danger).bold()
                     + Text("了你").foregroundColor(CC.text2))
                        .font(.system(size: 13)).lineLimit(1)
                } else {
                    Text(preview)
                        .font(.system(size: 13)).foregroundColor(CC.text3).lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 68)
        .contentShape(Rectangle())
        // 网页版未读角标在行的右下角（.conv .badge right:12px bottom:10px），不压头像
        .overlay(alignment: .bottomTrailing) {
            if row.unread > 0 {
                CCBadge(count: row.unread).offset(x: -14, y: -12)
            }
        }
        .overlay(CCDivider(inset: 72), alignment: .bottom)
    }

    private var preview: String {
        switch row.lastType {
        case "image": return "[图片]"
        case "voice": return "[语音]"
        case "packet", "redpacket": return "[红包]"
        case "transfer": return "[转账]"
        case "game": return "[小游戏]"
        case "call": return row.lastText.isEmpty ? "[语音通话]" : row.lastText
        default: return row.lastText
        }
    }
}


// MARK: - 会话行左右滑动操作（对齐网页版 .conv-wrap / .conv-actions）

struct CCSwipeAction {
    var title: String
    var color: Color
    var handler: () -> Void
}

struct CCSwipeRow<Content: View>: View {
    var actions: [CCSwipeAction]
    @ViewBuilder var content: () -> Content

    @State private var offset: CGFloat = 0
    @State private var opened = false

    private var total: CGFloat { CGFloat(actions.count) * 72 }

    var body: some View {
        ZStack(alignment: .trailing) {
            HStack(spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.offset) { i, a in
                    Button {
                        a.handler()
                        withAnimation(.easeOut(duration: 0.18)) { offset = 0; opened = false }
                    } label: {
                        Text(a.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 72)
                            .frame(maxHeight: .infinity)
                            .background(a.color)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .padding(.vertical, 0)

            content()
                .frame(maxWidth: .infinity)
                .background(CC.card)
                .offset(x: offset)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 14)
                        .onChanged { v in
                            let base: CGFloat = opened ? -total : 0
                            var next = base + v.translation.width
                            if next > 0 { next *= 0.22 }
                            if next < -total { next = -total + (next + total) * 0.30 }
                            offset = next
                        }
                        .onEnded { v in
                            let shouldOpen = offset < -total * 0.45 || v.translation.width < -50
                            withAnimation(.interpolatingSpring(stiffness: 300, damping: 28)) {
                                offset = shouldOpen ? -total : 0
                                opened = shouldOpen
                            }
                        }
                )
        }
        .clipped()
        .background(CC.card)
    }
}
