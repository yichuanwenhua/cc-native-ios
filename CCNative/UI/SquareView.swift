import SwiftUI

/// 同频聊天（全平台公共交流入口，不是群）
@MainActor
struct SquarePage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void

    @State private var messages: [CCSquareMessage] = []
    @State private var draft = ""
    @State private var online = 0
    @State private var loading = true

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "同频聊天", subtitle: online > 0 ? "\(online) 人在线" : nil, onBack: onBack) {
                Button { Task { await load() } } label: {
                    CCIconView("arrow.clockwise", size: 16, color: CC.text)
                }
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(messages) { m in
                            SquareRow(msg: m, mine: m.from == engine.myId).id(m.id)
                        }
                        if messages.isEmpty && !loading {
                            Text("还没有人说话，来开个头").font(.system(size: 13))
                                .foregroundColor(CC.text3).padding(.top, 60)
                        }
                    }
                    .padding(12)
                }
                .onChange(of: messages.count) { _ in
                    if let last = messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            .background(CC.chatBg)

            HStack(spacing: 8) {
                TextField("说点什么…", text: $draft, axis: .vertical)
                    .lineLimit(1...3)
                    .font(.system(size: 15))
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(CC.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CC.line, lineWidth: 0.6))
                Button("发送") { send() }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(draft.isEmpty ? CC.text3 : .white)
                    .padding(.horizontal, 12).frame(height: 32)
                    .background(draft.isEmpty ? CC.hover : CC.green)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .padding(10)
            .background(.ultraThinMaterial)
        }
        .background(CC.bg)
        .task { await load() }
        .onReceive(NotificationCenter.default.publisher(for: .ccSquareChanged)) { _ in
            Task { await load() }
        }
    }

    private func load() async {
        #if targetEnvironment(simulator)
        if CCSimDemo.on {
            let demo = CCSimDemo.square()
            messages = demo.msgs
            online = demo.online
            loading = false
            return
        }
        #endif
        do {
            let page = try await CCAPI.shared.square(before: nil, limit: 60)
            messages = page.messages
            online = page.online ?? 0
        } catch { engine.toast = error.localizedDescription }
        loading = false
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        Task {
            do {
                try await CCAPI.shared.squareSend(text: text)
                await load()
            } catch { engine.toast = error.localizedDescription }
        }
    }
}

private struct SquareRow: View {
    var msg: CCSquareMessage
    var mine: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if mine { Spacer(minLength: 40) }
            if !mine {
                CCAvatar(url: msg.fromAvatarImage, name: msg.fromName ?? "用户", size: 34)
            }
            VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                if !mine {
                    HStack(spacing: 4) {
                        Text(msg.fromName ?? "用户").font(.system(size: 11)).foregroundColor(CC.text3)
                        if msg.vip == true { CCVIPTag() }
                        if msg.official == true { CCOfficialTag() }
                    }
                }
                Text(msg.recalled == true ? "消息已撤回" : (msg.text ?? ""))
                    .font(.system(size: 15))
                    .foregroundColor(mine ? CC.bubbleMeText : CC.text)
                    .padding(.horizontal, 11).padding(.vertical, 8)
                    .background(mine ? CC.bubbleMe : CC.bubbleOther)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            if mine { Spacer(minLength: 40) }
        }
    }
}
