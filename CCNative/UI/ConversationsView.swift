import SwiftUI

/// 消息列表（对齐网页版 #listContainer 的会话流）
@MainActor
struct SessionListView: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    @State private var keyword = ""
    @State private var searching = false
    @State private var searchHits: [CCSearchUser] = []
    @State private var showNewGroup = false

    private var rows: [ConvRow] {
        let list = engine.conversations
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
        .sheet(isPresented: $showNewGroup) {
            NewGroupSheet(friends: engine.friends) { convId in
                showNewGroup = false
                nav.select(convId)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(CC.text3)
                    TextField("搜索", text: $keyword, onEditingChanged: { editing in
                        searching = editing
                        if !editing { searchHits = [] }
                    })
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .onSubmit { runSearch() }
                    .onChange(of: keyword) { v in
                        if v.isEmpty { searchHits = [] }
                    }
                    if !keyword.isEmpty {
                        Button { keyword = ""; searchHits = [] } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundColor(CC.text3)
                        }
                    }
                }
                .padding(.horizontal, 9)
                .frame(height: 32)
                .background(CC.hover)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Menu {
                    Button { nav.push(.scan) } label: { Label("扫一扫", systemImage: "qrcode.viewfinder") }
                    Button { showNewGroup = true } label: { Label("发起群聊", systemImage: "message.circle") }
                    Button { nav.push(.addFriend) } label: { Label("添加好友", systemImage: "person.badge.plus") }
                    Button { nav.push(.msgSearch) } label: { Label("搜索聊天记录", systemImage: "magnifyingglass.circle") }
                } label: {
                    Image(systemName: "plus.circle")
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
                    .contextMenu {
                        Button {
                            Task { try? await CCAPI.shared.deleteConversation(row.convId) }
                        } label: { Label("删除会话", systemImage: "trash") }
                    }
                }
                if rows.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 30, weight: .light)).foregroundColor(CC.text3)
                        Text(keyword.isEmpty ? "还没有会话" : "没找到相关会话")
                            .font(.system(size: 14)).foregroundColor(CC.text3)
                    }
                    .padding(.top, 80)
                }
            }
            .padding(.bottom, 8)
        }
        .background(CC.card)
        .refreshable { engine.refreshIfNeeded() }
    }

    private var searchResults: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(searchHits) { u in
                    Button {
                        nav.push(.profile(u.id))
                    } label: {
                        HStack(spacing: 12) {
                            CCAvatar(url: u.avatarImage, name: u.nickname ?? u.account ?? "用户", size: 44)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 5) {
                                    Text(u.nickname ?? u.account ?? "用户")
                                        .font(.system(size: 16)).foregroundColor(CC.text)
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
                if searchHits.isEmpty {
                    Text("输入 CC 号精确搜索")
                        .font(.system(size: 14)).foregroundColor(CC.text3).padding(.top, 60)
                }
            }
        }
        .background(CC.card)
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

    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .topTrailing) {
                CCAvatar(url: row.peerAvatarImage, name: row.title, size: 46)
                if row.unread > 0 {
                    CCBadge(count: row.unread).offset(x: 8, y: -6)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(row.title)
                        .font(.system(size: 16)).foregroundColor(CC.text)
                        .lineLimit(1)
                    if row.official { CCOfficialTag() }
                    Spacer(minLength: 4)
                    Text(CCTime.short(row.lastAt))
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                }
                Text(preview)
                    .font(.system(size: 13)).foregroundColor(CC.text3).lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 68)
        .contentShape(Rectangle())
        .overlay(CCDivider(inset: 72), alignment: .bottom)
    }

    private var preview: String {
        switch row.lastType {
        case "image": return "[图片]"
        case "voice": return "[语音]"
        case "packet", "redpacket": return "[红包]"
        case "transfer": return "[转账]"
        case "game": return "[小游戏]"
        default: return row.lastText
        }
    }
}
