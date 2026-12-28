import SwiftUI
import PhotosUI

/// 聊天页：气泡配色/输入栏按钮与网页版一致
@MainActor
struct ChatView: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var convId: String
    var onBack: () -> Void

    @State private var draft = ""
    @State private var rows: [MsgRow] = []
    @State private var showEmoji = false
    @State private var showAttach = false
    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var sending = false
    @State private var peer: CCUser? = nil
    @State private var showInfo = false

    private var title: String {
        if let t = LocalDB.shared.convTitle(convId), !t.isEmpty { return t }
        if convId.hasPrefix("d:") {
            let parts = convId.dropFirst(2).split(separator: ":").map(String.init)
            if let p = parts.first(where: { $0 != engine.myId }),
               let f = engine.friends.first(where: { $0.id == p }) { return f.displayName }
        }
        return "聊天"
    }

    private var subtitle: String {
        if convId.hasPrefix("g:") { return "群聊" }
        if let p = peer { return p.onlineNow ? "在线" : "离线" }
        return engine.connected ? "在线" : "连接中…"
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                CC.chatBg.ignoresSafeArea()
                messagesList
            }
            composer
        }
        .task {
            await loadAll()
        }
        .onReceive(NotificationCenter.default.publisher(for: .ccMessagesChanged)) { note in
            if let c = note.object as? String, c == convId { reload() }
        }
    }

    // MARK: 头部

    private var header: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(CC.text).frame(width: 30, height: 32)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                Text(subtitle).font(.system(size: 11)).foregroundColor(CC.text3)
            }
            Spacer()
            Button { showInfo = true } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(CC.text).frame(width: 32, height: 32)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: CC.headH)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)
        .confirmationDialog("聊天设置", isPresented: $showInfo, titleVisibility: .visible) {
            Button("清空聊天记录", role: .destructive) {
                Task {
                    try? await CCAPI.shared.clearConversation(convId)
                    reload()
                }
            }
            if let p = directPeerId {
                Button("查看资料") { nav.push(.profile(p)) }
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var directPeerId: String? {
        guard convId.hasPrefix("d:") else { return nil }
        let parts = convId.dropFirst(2).split(separator: ":").map(String.init)
        return parts.first(where: { $0 != engine.myId })
    }

    // MARK: 消息列表

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    if rows.isEmpty {
                        Text("打个招呼吧").font(.system(size: 13)).foregroundColor(CC.text3).padding(.top, 40)
                    }
                    ForEach(rows) { m in
                        MessageBubble(row: m, mine: m.fromId == engine.myId, showName: convId.hasPrefix("g:"))
                            .id(m.id)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
            }
            .onChange(of: rows.count) { _ in
                if let last = rows.last { withAnimation(.easeOut(duration: 0.18)) { proxy.scrollTo(last.id, anchor: .bottom) } }
            }
            .onAppear {
                if let last = rows.last { proxy.scrollTo(last.id, anchor: .bottom) }
            }
        }
    }

    // MARK: 输入栏

    private var composer: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 8) {
                Button { showEmoji.toggle() } label: {
                    Image(systemName: "face.smiling")
                        .font(.system(size: 21)).foregroundColor(CC.text2)
                }
                Button { showAttach = true } label: {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 21)).foregroundColor(CC.text2)
                }
                TextField("发消息…", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .font(.system(size: 15))
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(CC.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(CC.line, lineWidth: 0.6))
                Button {
                    send()
                } label: {
                    Text("发送")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(draft.trimmingCharacters(in: .whitespaces).isEmpty ? CC.text3 : .white)
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(draft.trimmingCharacters(in: .whitespaces).isEmpty ? CC.hover : CC.green)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || sending)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)

            if showEmoji {
                emojiPanel
            }
        }
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .top)
        .photosPicker(isPresented: $showAttach, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await upload(img)
                }
                pickerItem = nil
            }
        }
    }

    private var emojiPanel: some View {
        let list = ["😀","😁","😂","🤣","😊","😍","🤔","😅","😭","😡","👍","👏","🙏","🎉","❤️","🌹","🔥","💯","☕️","🍺","😴","😎","🤝","👌"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 10) {
            ForEach(list, id: \.self) { e in
                Button { draft += e } label: {
                    Text(e).font(.system(size: 24))
                }
            }
        }
        .padding(12)
        .background(CC.panel)
    }

    // MARK: 动作

    private func loadAll() async {
        rows = LocalDB.shared.messages(convId: convId, limit: 200)
        if let p = directPeerId {
            peer = engine.friends.first(where: { $0.id == p })
        }
        engine.openConvId = convId
        await engine.markRead(convId)
        if let p = directPeerId { engine.ensureConversation(convId: "d:" + [engine.myId, p].sorted().joined(separator: ":")) }
        await engine.ensureMessages(convId)
        reload()
    }

    private func reload() {
        rows = LocalDB.shared.messages(convId: convId, limit: 200)
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        sending = true
        Task {
            do { try await engine.send(text: text, to: convId) }
            catch { engine.toast = error.localizedDescription }
            sending = false
            reload()
        }
    }

    private func upload(_ img: UIImage) async {
        do { try await engine.send(image: img, to: convId); reload() }
        catch { engine.toast = error.localizedDescription }
    }
}

// MARK: - 气泡

private struct MessageBubble: View {
    var row: MsgRow
    var mine: Bool
    var showName: Bool
    @State private var image: UIImage? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if mine { Spacer(minLength: 40) }
            if !mine {
                CCAvatar(url: nil, name: row.fromName, size: 34)
            }
            VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                if showName && !mine {
                    Text(row.fromName).font(.system(size: 11)).foregroundColor(CC.text3)
                }
                content
                Text(CCTime.short(row.createdAt))
                    .font(.system(size: 9)).foregroundColor(CC.text3.opacity(0.8))
            }
            if mine { CCAvatar(url: nil, name: row.fromName, size: 34) }
            if !mine { Spacer(minLength: 40) }
        }
    }

    @ViewBuilder private var content: some View {
        if row.recalled {
            Text(row.fromName + " 撤回了一条消息")
                .font(.system(size: 11)).foregroundColor(CC.text3)
        } else {
            switch row.type {
            case "image":
                imageBubble
            case "voice":
                HStack(spacing: 6) {
                    Image(systemName: "waveform").font(.system(size: 13))
                    Text("\(row.dur)\"").font(.system(size: 13))
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(mine ? CC.bubbleMe : CC.bubbleOther)
                .foregroundColor(mine ? CC.bubbleMeText : CC.text)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            case "packet":
                card("红包", icon: "yensign.circle.fill", color: CC.danger, note: row.text)
            case "transfer":
                card("转账", icon: "arrow.left.arrow.right.circle.fill", color: CC.green, note: row.text)
            case "game":
                card("小游戏", icon: "gamecontroller.fill", color: Color.purple, note: row.text)
            case "system":
                Text(row.text).font(.system(size: 11)).foregroundColor(CC.text3)
            default:
                Text(row.text)
                    .font(.system(size: 15))
                    .foregroundColor(mine ? CC.bubbleMeText : CC.text)
                    .padding(.horizontal, 11).padding(.vertical, 8)
                    .background(mine ? CC.bubbleMe : CC.bubbleOther)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .textSelection(.enabled)
            }
        }
    }

    private var imageBubble: some View {
        Group {
            if let img = image {
                Image(uiImage: img).resizable().scaledToFit()
                    .frame(maxWidth: 200, maxHeight: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(CC.hover).frame(width: 150, height: 150)
                    .overlay(ProgressView())
            }
        }
        .task {
            if !row.localPath.isEmpty, let img = UIImage(contentsOfFile: row.localPath) { self.image = img; return }
            if !row.url.isEmpty { self.image = await CCImageStore.shared.download(row.url) }
        }
    }

    private func card(_ label: String, icon: String, color: Color, note: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 22)).foregroundColor(.white)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                if !note.isEmpty {
                    Text(note).font(.system(size: 11)).foregroundColor(.white.opacity(0.85)).lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(minWidth: 160, alignment: .leading)
        .background(color)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
