import SwiftUI
import PhotosUI
import AVFoundation
import UIKit

/// 聊天页：头部/气泡/输入栏与网页版一致（表情·图片·@·转账·红包·小游戏·语音）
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
    @State private var showChatInfo = false
    @State private var showGroupSettings = false
    @State private var groupInfo: CCGroupInfo? = nil
    @State private var lastTypingAt: Date? = nil
    @State private var showPacket = false
    @State private var showTransfer = false
    @State private var showAtPicker = false
    @State private var showGamePicker = false
    @State private var openGameId: String? = nil
    @State private var openGame: IdentifiedGame? = nil
    @State private var forwardRow: MsgRow? = nil
    @State private var openPacketId: String? = nil
    @State private var openTransferId: String? = nil
    @State private var viewerImage: UIImage? = nil
    @State private var mentions: [String] = []
    @State private var hasEarlier = false
    @StateObject private var recorder = CCVoiceRecorder()
    @State private var playingId: String? = nil
    @State private var player: AVAudioPlayer? = nil

    private var isGroup: Bool { convId.hasPrefix("g:") }
    private var groupId: String? { isGroup ? String(convId.dropFirst(2)) : nil }

    private var title: String {
        if let t = LocalDB.shared.convTitle(convId), !t.isEmpty { return t }
        if !isGroup {
            let parts = convId.dropFirst(2).split(separator: ":").map(String.init)
            if let p = parts.first(where: { $0 != engine.myId }),
               let f = engine.friends.first(where: { $0.id == p }) { return f.displayName }
        }
        return isGroup ? "群聊" : "聊天"
    }

    /// 有人正在输入时优先显示「xxx 正在输入…」（网页版 renderChatSub(true)）
    private var typingText: String? {
        guard let t = engine.typing[convId], t.until > Date() else { return nil }
        return isGroup ? "\(t.name) 正在输入…" : "正在输入…"
    }

    /// 与网页版 renderChatSub 一致：群显示「N 位成员 · M 人在线」，单聊显示「● 在线」或「CC号：xxx」
    private var subtitle: String {
        if isGroup {
            let members: [CCGroupMember] = groupInfo?.members ?? []
            let onlineCount = members.filter { $0.online == true }.count
            let head = members.isEmpty ? "群聊" : "\(members.count) 位成员"
            return onlineCount > 0 ? "\(head) · \(onlineCount) 人在线" : head
        }
        if let p = peer { return p.onlineNow ? "在线" : "CC号：" + (p.account ?? "—") }
        return engine.connected ? "在线" : "连接中…"
    }

    /// 群公告条（网页版 #chatNotice）
    private var groupNoticeBar: some View {
        Button { showGroupSettings = true } label: {
            HStack(spacing: 7) {
                CCIconView("i-megaphone", size: 14, color: CC.gold2)
                Text(groupNoticeText)
                    .font(.system(size: 12)).foregroundColor(CC.text2)
                    .lineLimit(1)
                Spacer(minLength: 4)
                CCIconView("i-chevron-right", size: 11, color: CC.text3)
            }
            .padding(.horizontal, 12).frame(height: 34)
            .background(ZStack { CC.card; CC.gold1.opacity(0.18) })
            .overlay(CCDivider(inset: 0), alignment: .bottom)
        }
        .buttonStyle(.plain)
    }

    /// 头像色号：群里取成员色号，直聊取会话里对方色号（对齐网页版 avatar avN）
    private var headerTint: Int? {
        if isGroup { return groupInfo?.avatar }
        return avatarTint(directPeerId ?? "")
    }

    private func avatarTint(_ uid: String) -> Int? {
        if uid.isEmpty { return nil }
        if uid == engine.myId { return engine.me?.avatar }
        if isGroup {
            if let m = groupInfo?.members?.first(where: { $0.id == uid }) { return m.avatar }
            return nil
        }
        if let c = engine.conversations.first(where: { $0.convId == convId }) { return c.peerAvatar }
        return nil
    }

    private var groupNoticeText: String {
        let n = (groupInfo?.announce ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "" : n
    }

    #if targetEnvironment(simulator)
    private func autoOpenSimSheet() {
        let sh = CCSimSeed.sheet
        if sh.isEmpty { return }
        Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            if sh == "packet" { showPacket = true }
            if sh == "transfer" { showTransfer = true }
            if sh == "packetdetail" { openPacketId = "p1" }
            if sh == "transferdetail" { openTransferId = "t1" }
            if sh == "grouppanel" { showGroupSettings = true }
            if sh == "chatinfo" { showChatInfo = true }
            if sh == "game" { openGame = IdentifiedGame(game: CCSimDemo.gameState()) }
        }
    }
    #endif

    private var packetSheet: some View {
        PacketSendSheet(convId: convId, isGroup: isGroup, members: groupMemberCount) {
            showPacket = false
            reload()
        }
        .presentationDetents([.large])
    }

    private var transferSheet: some View {
        TransferSendSheet(convId: convId) {
            showTransfer = false
            reload()
        }
        .presentationDetents([.large])
    }

    private var groupMemberCount: Int {
        guard let g = groupInfo, let ms = g.members else { return 1 }
        return max(1, ms.count)
    }

    /// 红包/转账详情按网页版做成页面内浮层（暗底 + 卡片居中），不用 sheet 以避开顶部偏移
    @ViewBuilder
    private var detailOverlays: some View {
        ZStack {
            if let pid = openPacketId {
                PacketDetailOverlay(packetId: pid,
                                    onClose: { closeDetail() },
                                    onChanged: { reload() })
            } else if let tid = openTransferId {
                TransferDetailOverlay(transferId: tid,
                                      onClose: { closeDetail() },
                                      onChanged: { reload() })
            }
        }
    }

    private func closeDetail() {
        openPacketId = nil
        openTransferId = nil
    }

    /// 网页版 openSendTransferModal：群聊不支持转账，直接提示
    private func openTransferSheet() {
        if isGroup {
            engine.toast = "转账只能在单聊里进行，群聊请用红包"
        } else {
            showTransfer = true
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            // 群公告条浮在消息区顶部（与网页版 #chatNotice 一样常驻不滚），
            // 消息列表留出等高的上内边距，避免第一条被公告压住
            ZStack(alignment: .top) {
                CC.chatBg.ignoresSafeArea()
                messagesList
                if isGroup && !groupNoticeText.isEmpty { groupNoticeBar }
            }
            if recorder.recording {
                recordingBar
            } else {
                composer
            }
        }
        .task { await loadAll() }
        .onReceive(NotificationCenter.default.publisher(for: .ccMessagesChanged)) { note in
            if let c = note.object as? String, c == convId { reload() }
        }
        .sheet(isPresented: $showPacket) { packetSheet }
        .sheet(isPresented: $showTransfer) { transferSheet }

        .sheet(isPresented: $showGroupSettings) {
            GroupPanelView(convId: convId, groupId: groupId ?? "",
                           onBack: { showGroupSettings = false },
                           onChanged: { reload() })
        }
        .sheet(item: $forwardRow) { r in
            ForwardSheet(row: r) { convId in
                if convId == self.convId { reload() }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showGamePicker) {
            GamePickerSheet(convId: convId) { g in
                openGame = IdentifiedGame(game: g)
                reload()
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showChatInfo) {
            if let p = directPeerId {
                ChatInfoSheet(peerId: p, convId: convId,
                              onOpenProfile: { nav.push(.profile(p)) },
                              onChanged: { reload() })
                    .presentationDetents([.large])
            }
        }
        .sheet(item: $openGame) { box in
            ServerGameSheet(convId: convId, initial: box.game)
                .presentationDragIndicator(.hidden)
        }
        .onChange(of: openGameId) { id in
            guard let id, !id.isEmpty else { return }
            Task {
                if let r = try? await CCAPI.shared.gameState(id) {
                    var g = r.game
                    if g.isWaiting, g.guest == engine.myId {
                        if let j = try? await CCAPI.shared.gameJoin(id) { g = j.game }
                    }
                    openGame = IdentifiedGame(game: g)
                } else {
                    engine.toast = "对局不存在或已过期"
                }
                openGameId = nil
            }
        }
        .sheet(isPresented: $showAtPicker) {
            AtPicker(members: engine.friends.map { ($0.id, $0.displayName) }) { id, name in
                draft += "@\(name) "
                mentions.append(id)
            }
        }
        .fullScreenCover(item: Binding(get: { viewerImage.map { ImageBox(image: $0) } },
                                       set: { if $0 == nil { viewerImage = nil } })) { box in
            ImageViewer(image: box.image)
        }
        .onChange(of: draft) { v in
            guard !v.isEmpty else { return }
            let now = Date()
            if lastTypingAt == nil || now.timeIntervalSince(lastTypingAt!) > 2.5 {
                lastTypingAt = now
                Task { try? await CCAPI.shared.sendTyping(convId: convId) }
            }
        }
        .onAppear {
            #if targetEnvironment(simulator)
            // 模拟器截图不要弹麦克风授权框（会把后面几张图全压住）
            if !CCSimSeed.enabled { recorder.requestPermission() }
            #else
            recorder.requestPermission()
            #endif
            if isGroup { loadGroup() }
            #if targetEnvironment(simulator)
            autoOpenSimSheet()
            #endif
        }
        .onChange(of: showGroupSettings) { v in
            if !v && isGroup { loadGroup() }
        }
        .overlay { detailOverlays }
        .animation(.easeOut(duration: 0.18), value: openPacketId)
        .animation(.easeOut(duration: 0.18), value: openTransferId)
    }

    // MARK: 头部

    private var header: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                CCIconView("i-chevron-left", size: 19, color: CC.text)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(CC.text).frame(width: 30, height: 32)
            }
            Button {
                if isGroup { showGroupSettings = true } else if let p = directPeerId { nav.push(.profile(p)) }
            } label: {
                CCAvatar(url: headerAvatar, name: title, size: 30, tint: headerTint)
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                if let typingText {
                    Text(typingText).font(.system(size: 11)).foregroundColor(CC.greenDark)
                } else {
                    Text(subtitle).font(.system(size: 11)).foregroundColor(CC.text3)
                }
            }
            Spacer()
            if canCall {
                Button { startCall() } label: {
                    CCIconView("i-phone", size: 19, color: CC.text2)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            Button { if isGroup { showGroupSettings = true } else { showChatInfo = true } } label: {
                CCIconView("i-more-horizontal", size: 19, color: CC.text2)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(CC.text).frame(width: 32, height: 32)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: CC.headH)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)
    }

    /// 聊天头部头像（网页版 #chatPeer）
    private var headerAvatar: String? {
        guard let c = engine.conversations.first(where: { $0.convId == convId }) else { return nil }
        return c.peerAvatarImage
    }

    /// 网页版 renderChatHeader：单聊且对方不是平台官号才给通话按钮
    private var canCall: Bool {
        guard !isGroup, let p = peer else { return false }
        return p.officialType != "platform" && p.id != engine.myId
    }

    private func startCall() {
        guard let p = peer else {
            engine.toast = "通话对象信息还没加载好，稍后再试"
            return
        }
        CallManager.shared.start(with: p)
    }

    /// 点通话记录回拨：按记录来源确定对方（自己发起的取收件人，收到的取发送人）
    private func callBack(_ m: MsgRow) {
        let otherId = m.fromId == engine.myId ? (peer?.id ?? directPeerId ?? "") : m.fromId
        if let friend = engine.friends.first(where: { $0.id == otherId }) {
            CallManager.shared.start(with: friend)
        } else if let p = peer {
            CallManager.shared.start(with: p)
        } else {
            engine.toast = "找不到这位好友，无法回拨"
        }
    }

    private func loadGroup() {
        guard let gid = groupId else { return }
        #if targetEnvironment(simulator)
        if let g = CCSimDemo.groupInfo(gid) { groupInfo = g; return }
        #endif
        Task { groupInfo = try? await CCAPI.shared.groupInfo(id: gid) }
    }

    private var directPeerId: String? {
        guard !isGroup else { return nil }
        let parts = convId.dropFirst(2).split(separator: ":").map(String.init)
        return parts.first(where: { $0 != engine.myId })
    }

    // MARK: 消息列表

    /// 我发出的最后一条非系统消息（网页版 lastMineMessage）
    /// 会员 10 分钟、普通用户 5 分钟（网页版 recallWindow）
    private var recallWindowMs: Int {
        if let ms = engine.me?.vip?.objectValue?["recallMs"]?.intValue, ms > 0 { return ms }
        return 5 * 60 * 1000
    }

    private func mention(_ name: String) {
        if !draft.isEmpty && !draft.hasSuffix(" ") { draft += " " }
        draft += "@\(name) "
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private var lastMineId: String? {
        rows.last(where: { $0.type != "system" && $0.fromId == engine.myId && !$0.recalled })?.id
    }

    /// 时间分隔线：距上一条超过 5 分钟插一行（网页版 time-div）
    private var dividers: [String: String] {
        var out: [String: String] = [:]
        var last = 0
        for m in rows {
            if last == 0 || m.createdAt - last > 5 * 60 * 1000 { out[m.id] = chatTimeText(m.createdAt) }
            last = m.createdAt
        }
        return out
    }

    private func chatTimeText(_ ts: Int) -> String {
        let d = Date(timeIntervalSince1970: Double(ts) / 1000)
        let cal = Calendar.current
        let hm = String(format: "%02d:%02d", cal.component(.hour, from: d), cal.component(.minute, from: d))
        if cal.isDateInToday(d) { return hm }
        if cal.isDateInYesterday(d) { return "昨天 " + hm }
        let f = DateFormatter()
        if cal.component(.year, from: d) == cal.component(.year, from: Date()) {
            f.dateFormat = "M月d日"
        } else {
            f.dateFormat = "yyyy年M月d日"
        }
        return f.string(from: d) + " " + hm
    }

    /// 已读回执：单聊「已读 / 未读」，群聊「已读 n/m」（网页版 readReceipt）
    private func receiptText(for m: MsgRow) -> String? {
        let reads = engine.readsMap[convId] ?? [:]
        if isGroup {
            let others = (groupInfo?.members ?? []).filter { $0.id != engine.myId }
            guard !others.isEmpty else { return nil }
            let n = others.filter { (reads[$0.id] ?? 0) >= m.createdAt }.count
            return n == 0 ? "未读" : "已读 \(n)/\(others.count)"
        }
        guard let peerId = directPeerId else { return nil }
        return (reads[peerId] ?? 0) >= m.createdAt ? "已读" : "未读"
    }

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    if rows.isEmpty {
                        Text("打个招呼吧").font(.system(size: 13)).foregroundColor(CC.text3).padding(.top, 40)
                    }
                    // 网页版 .load-earlier：顶部「查看更早的消息」，点了才往云端/本地取更早一页
                    if hasEarlier {
                        Button {
                            Task {
                                let more = await engine.loadOlder(convId)
                                hasEarlier = more
                                if !more { engine.toast = "没有更早的消息了" }
                            }
                        } label: {
                            Text("查看更早的消息")
                                .font(.system(size: 12)).foregroundColor(CC.text2)
                                .padding(.horizontal, 14).padding(.vertical, 5)
                                .background(CC.card)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(CC.line, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(rows) { m in
                        MessageBubble(row: m,
                                      mine: m.fromId == engine.myId,
                                      showName: isGroup,
                                      playing: playingId == m.id,
                                      onTapVoice: { play(m) },
                                      onTapImage: { url in openImage(url, localPath: m.localPath) },
                                      onOpenPacket: { openPacketId = m.ref },
                                      onOpenTransfer: { openTransferId = m.ref },
                                      onOpenGame: { openGameId = m.ref },
                                      onForward: { forwardRow = m },
                                      onCallBack: { callBack(m) },
                                      onRecall: { Task { await engine.recall(messageId: m.id, convId: convId); reload() } },
                                      onDelete: { LocalDB.shared.deleteMessage(id: m.id); reload() },
                                      recallLimitMs: recallWindowMs,
                                      timeDivider: dividers[m.id],
                                      onMention: isGroup ? { mention(m.fromName) } : nil,
                                      receipt: (m.id == lastMineId) ? receiptText(for: m) : nil,
                                      avatarTint: avatarTint(m.fromId))
                            .id(m.id)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, (isGroup && !groupNoticeText.isEmpty) ? 46 : 12)
                .padding(.bottom, 12)
            }
            .onChange(of: rows.count) { _ in
                if let last = rows.last {
                    withAnimation(.easeOut(duration: 0.18)) { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            .onAppear {
                if let last = rows.last { proxy.scrollTo(last.id, anchor: .bottom) }
            }
        }
    }

    // MARK: 输入栏

    private var composer: some View {
        VStack(spacing: 6) {
            HStack(spacing: 5) {
                toolBtn("i-smile") { showEmoji.toggle() }
                toolBtn("i-image") { showAttach = true }
                if isGroup { toolBtn("i-at-sign") { showAtPicker = true } }
                // 网页版 .tool-sep：表情/图片/@ 与 转账/红包/游戏 之间一条 1×12 细线
                Rectangle().fill(CC.line).frame(width: 1, height: 12)
                    .opacity(0.8).padding(.horizontal, 1)
                toolBtn("i-transfer", tint: Color(hex: 0xF0922B)) { openTransferSheet() }
                toolBtn("i-hongbao", tint: Color(hex: 0xE35A45)) { showPacket = true }
                toolBtn("i-gamepad", tint: Color(hex: 0x10A860)) { showGamePicker = true }
                Spacer()
            }

            HStack(alignment: .center, spacing: 8) {
                Button { toggleRecord() } label: {
                    CCIconView("i-mic", size: 19, color: recorder.recording ? CC.greenDark : CC.text2)
                        .frame(width: 34, height: 34)
                        .background(CC.inputBg)
                        .overlay(Circle().stroke(recorder.recording ? CC.green : CC.line, lineWidth: 1))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)

                TextField("发消息…", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .font(.system(size: 15))
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(CC.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(CC.line, lineWidth: 1))

                Button { send() } label: {
                    Text("发送")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(draft.trimmingCharacters(in: .whitespaces).isEmpty ? CC.text3 : .white)
                        .padding(.horizontal, 15).frame(height: 34)
                        .background(draft.trimmingCharacters(in: .whitespaces).isEmpty ? CC.hover : CC.green)
                        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || sending)
            }

            if showEmoji { emojiPanel }
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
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

    private func toolBtn(_ name: String, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            CCIconView(name, size: 22, color: tint ?? CC.text2)
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.plain)
    }

    private var recordingBar: some View {
        HStack(spacing: 12) {
            CCIconView("waveform.circle.fill", size: 20)
                .font(.system(size: 22)).foregroundColor(CC.green)
            Text("正在录音 \(recorder.seconds)\"，再次点麦克风结束")
                .font(.system(size: 13)).foregroundColor(CC.text)
            Spacer()
            Button("取消") {
                recorder.cancel()
            }
            .font(.system(size: 13)).foregroundColor(CC.text3)
            Button("发送") {
                finishRecord()
            }
            .font(.system(size: 13, weight: .medium)).foregroundColor(CC.green)
        }
        .padding(.horizontal, 14).frame(height: 52)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .top)
    }

    private var emojiPanel: some View {
        let list = ["😀","😁","😂","🤣","😊","😍","😘","😎","🤔","😅","😭","😡","🥳","😴","🤗","😇","🙃","😉","🤩","😋","😏","🙄","😬","🤯","🥰","😳","😱","🤫","🤢","🤠","👻","💩","🤖","🎉","🎊","❤️","💔","💯","👍","👎","👏","🙏","💪","🤝","👌","✌️","🌹","🎁","🧧","🍺","☕","🍜","⚡","🔥","✨","🌟","☀️","🌙","🌈","💤","✅","❌","❓","❗"]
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
        if let p = directPeerId {
            engine.ensureConversation(convId: "d:" + [engine.myId, p].sorted().joined(separator: ":"))
        }
        await engine.ensureMessages(convId)
        reload()
        // 本地已有历史就假定还能往上翻；真翻到底时按钮自己消失
        hasEarlier = rows.count >= 12
    }

    private func reload() {
        rows = LocalDB.shared.messages(convId: convId, limit: 200)
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        let ms = mentions
        mentions = []
        sending = true
        Task {
            do { try await engine.send(text: text, mentions: ms, to: convId) }
            catch { engine.toast = error.localizedDescription }
            sending = false
            reload()
        }
    }

    private func upload(_ img: UIImage) async {
        do { try await engine.send(image: img, to: convId); reload() }
        catch { engine.toast = error.localizedDescription }
    }

    private func toggleRecord() {
        if recorder.recording {
            finishRecord()
        } else {
            if recorder.denied {
                engine.toast = "没有麦克风权限，请在系统设置里打开"
                return
            }
            recorder.start()
        }
    }

    private func finishRecord() {
        guard let (url, dur) = recorder.stop() else { return }
        Task {
            do { try await engine.sendVoice(fileURL: url, dur: dur, to: convId); reload() }
            catch { engine.toast = error.localizedDescription }
        }
    }

    private func openImage(_ url: String, localPath: String) {
        if !localPath.isEmpty, let img = UIImage(contentsOfFile: localPath) {
            viewerImage = img; return
        }
        Task {
            if let img = await CCImageStore.shared.download(url) { viewerImage = img }
        }
    }

    private func play(_ row: MsgRow) {
        guard !row.url.isEmpty else { return }
        if playingId == row.id {
            player?.stop(); player = nil; playingId = nil; return
        }
        let abs = CCImageStore.absolute(row.url)
        guard let u = URL(string: abs) else { return }
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: u)
                let p = try AVAudioPlayer(data: data)
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
                try? AVAudioSession.sharedInstance().setActive(true)
                p.play()
                player = p
                playingId = row.id
            } catch { engine.toast = "语音播放失败" }
        }
    }
}

private struct SheetId: Identifiable {
    var id: String
}

private struct ImageBox: Identifiable {
    var image: UIImage
    var id: String { "\(image.hashValue)" }
}

// MARK: - 气泡

private struct MessageBubble: View {
    var row: MsgRow
    var mine: Bool
    var showName: Bool
    var playing: Bool
    var onTapVoice: () -> Void
    var onTapImage: (String) -> Void
    var onOpenPacket: () -> Void
    var onOpenTransfer: () -> Void
    var onOpenGame: () -> Void
    var onForward: () -> Void
    var onCallBack: () -> Void
    var onRecall: () -> Void
    var onDelete: () -> Void
    /// 网页版 recallWindow()：会员按 recallMs（默认 10 分钟），普通用户 5 分钟
    var recallLimitMs: Int = 5 * 60 * 1000
    /// 网页版 .time-div：距上一条超过 5 分钟才插一行时间
    var timeDivider: String? = nil
    /// 群里长按别人头像 = 快速 @ 他（网页版一致）
    var onMention: (() -> Void)? = nil
    /// 网页版 .read-tip：挂在我发出的最后一条消息下方
    var receipt: String? = nil
    /// 头像色号（网页版 avatar avN）
    var avatarTint: Int? = nil

    @State private var image: UIImage? = nil

    var body: some View {
        VStack(spacing: 6) {
            if let d = timeDivider {
                Text(d)
                    .font(.system(size: 11)).foregroundColor(CC.text3)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
            bubbleRow
        }
    }

    private var bubbleRow: some View {
        HStack(alignment: .top, spacing: 8) {
            if mine { Spacer(minLength: 40) }
            if !mine {
                CCAvatar(url: nil, name: row.fromName, size: 34, tint: avatarTint)
                    .onLongPressGesture(minimumDuration: 0.35) { onMention?() }
            }
            VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                if showName && !mine {
                    Text(row.fromName).font(.system(size: 11)).foregroundColor(CC.text3)
                }
                content
                if let r = receipt {
                    Text(r)
                        .font(.system(size: 11))
                        .foregroundColor(r.hasPrefix("已读") ? CC.green : CC.text3)
                        .padding(.trailing, 2)
                }
            }
            .contextMenu {
                if row.type == "call" {
                    Button("语音通话记录") {}.disabled(true)
                }
                if row.type == "text" && !row.text.isEmpty {
                    Button("复制") { UIPasteboard.general.string = row.text }
                }
                if row.type == "image", image != nil {
                    Button("保存到相册") { saveImage() }
                }
                if ["text", "image", "video"].contains(row.type) && !row.recalled {
                    Button("转发") { onForward() }
                } else if !row.recalled {
                    Button("语音不能转发") {}.disabled(true)
                }
                if mine && !row.recalled {
                    if canRecall {
                        Button("撤回", role: .destructive) { onRecall() }
                    } else {
                        Button(recallBlockedLabel) {}.disabled(true)
                    }
                }
            }
            if mine { CCAvatar(url: nil, name: row.fromName, size: 34, tint: avatarTint) }
            if !mine { Spacer(minLength: 40) }
        }
    }

    private func saveImage() {
        guard let img = image else { return }
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private var canRecall: Bool {
        guard mine, !row.recalled, !row.pending else { return false }
        guard ["text", "image", "voice", "video"].contains(row.type) else { return false }
        return (Int(Date().timeIntervalSince1970 * 1000) - row.createdAt) <= recallLimitMs
    }

    private var recallBlockedLabel: String {
        let age = Int(Date().timeIntervalSince1970 * 1000) - row.createdAt
        if age > recallLimitMs { return "超过 \(recallLimitMs / 60000) 分钟" }
        return "不能撤回"
    }

    /// 语音通话记录卡（网页版 callRecordNode）：未接听/已取消/通话时长，点一下回拨
    private var callRecordCard: some View {
        let answered = row.callStatus == "answered"
        let warn = row.callStatus == "missed" || row.callStatus == "busy"
        let tint: Color = answered ? CC.green : (warn ? CC.danger : CC.text3)
        return HStack(spacing: 9) {
            CCIconView("i-phone", size: 18, color: tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("语音通话")
                    .font(.system(size: 14, weight: .semibold)).foregroundColor(CC.text)
                Text(callRecordText)
                    .font(.system(size: 11.5)).foregroundColor(CC.text3).lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(answered ? "再拨" : "回拨")
                .font(.system(size: 11.5, weight: .medium)).foregroundColor(tint)
                .padding(.horizontal, 10).frame(height: 26)
                .background(tint.opacity(0.1))
                .clipShape(Capsule())
        }
        .padding(.horizontal, 10).frame(width: 250, height: 62)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
            .stroke(CC.line, lineWidth: 0.6))
    }

    /// 网页版 callStatusText：按「我打的 / 我收到的」区分措辞
    private var callRecordText: String {
        switch row.callStatus {
        case "answered": return "通话时长 " + fmtCallDur(row.callDur)
        case "canceled": return mine ? "已取消" : "对方已取消"
        case "rejected": return mine ? "对方已拒绝" : "已拒绝"
        case "busy": return "对方忙线未接听"
        case "hangup": return mine ? "对方已挂断" : "已挂断"
        default: return mine ? "对方未接听" : "未接听，点击回拨"
        }
    }

    @ViewBuilder private var content: some View {
        if row.recalled {
            Text((mine ? "你" : row.fromName) + " 撤回了一条消息")
                .font(.system(size: 11)).foregroundColor(CC.text3)
        } else {
            switch row.type {
            case "image":
                imageBubble
            case "voice":
                Button(action: onTapVoice) {
                    HStack(spacing: 6) {
                        CCIconView("i-mic", size: 15, color: mine ? CC.bubbleMeText : CC.text)
                            .font(.system(size: 14))
                        Text("\(row.dur > 0 ? row.dur : 1)\"")
                            .font(.system(size: 13))
                    }
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .frame(width: min(210, 78 + CGFloat(max(1, min(60, row.dur))) * 2.8), alignment: .leading)
                    .background(mine ? CC.bubbleMe : CC.bubbleOther)
                    .foregroundColor(mine ? CC.bubbleMeText : CC.text)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            case "redpacket", "packet":
                Button(action: onOpenPacket) {
                    card("红包", icon: "i-hongbao",
                         color: CC.danger, note: row.text.isEmpty ? "恭喜发财，大吉大利" : row.text)
                }
            case "transfer":
                Button(action: onOpenTransfer) {
                    card("转账", icon: "i-transfer",
                         color: CC.green, note: row.text)
                }
            case "game":
                Button(action: onOpenGame) {
                    card("小游戏", icon: "i-gamepad", color: Color(hex: 0x10A860), note: row.text)
                }
                .buttonStyle(.plain)
            case "call":
                Button { onCallBack() } label: { callRecordCard }
                    .buttonStyle(.plain)
            case "system":
                Text(row.text).font(.system(size: 11)).foregroundColor(CC.text3)
                    .frame(maxWidth: 260)
            default:
                Text(row.text)
                    .font(.system(size: 15))
                    .foregroundColor(mine ? CC.bubbleMeText : CC.text)
                    .padding(.horizontal, 11).padding(.vertical, 8)
                    .background(mine ? CC.bubbleMe : CC.bubbleOther)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    // 网页版 .msg.at-me .bubble：淡琥珀底 + 金色描边，一眼找到被 @ 的那条
                    .overlay {
                        if row.mentionsMe {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(hex: 0xF6D38A).opacity(0.22))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color(hex: 0xE09E38).opacity(0.46), lineWidth: 1)
                                )
                        }
                    }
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
                    .onTapGesture { onTapImage(row.url) }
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
            CCIconView(icon, size: 22, color: .white)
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
