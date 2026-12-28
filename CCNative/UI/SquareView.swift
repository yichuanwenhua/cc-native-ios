import SwiftUI

/// 同频聊天：全平台注册用户共用的公共交流频道（不是群），
/// 这里用原生列表渲染，进入即读本地缓存，滑动不丢帧。
@MainActor
struct SquareView: View {
    @EnvironmentObject private var engine: SyncEngine
    @State private var msgs: [CCSquareMessage] = []
    @State private var input = ""
    @State private var loading = false
    @State private var online = 0
    @State private var today = 0
    @State private var sending = false

    private let timer = Timer.publish(every: 12, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(msgs) { m in
                            bubble(m).id(m.id)
                        }
                        Color.clear.frame(height: 4).id("sq-bottom")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .onChange(of: msgs.count) { _ in
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("sq-bottom", anchor: .bottom) }
                }
                .onAppear { proxy.scrollTo("sq-bottom", anchor: .bottom) }
            }

            HStack(spacing: 10) {
                TextField("和同频的人说点什么…", text: $input, axis: .vertical)
                    .font(.system(size: 14.5))
                    .lineLimit(1...4)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color(uiColor: .secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                Button {
                    Task { @MainActor in await send() }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 27))
                        .foregroundColor(input.trimmingCharacters(in: .whitespaces).isEmpty ? Color.secondary.opacity(0.35) : CCTheme.emerald)
                }
                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || sending)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.regularMaterial)
        }
        .navigationTitle("同频聊天")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Text("\(online) 人在线")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
        .task { @MainActor in await load() }
        .onReceive(timer) { _ in
            Task { @MainActor in await load(silent: true) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .ccSquareChanged)) { _ in
            Task { @MainActor in await load(silent: true) }
        }
    }

    private func bubble(_ m: CCSquareMessage) -> some View {
        HStack(alignment: .top, spacing: 9) {
            CCAvatar(name: m.fromName ?? "用户", imageURL: m.fromAvatarImage ?? "", index: m.fromAvatar ?? 0, size: 34)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(m.fromName ?? "用户").font(.system(size: 11.5)).foregroundColor(.secondary)
                    if m.vip == true { CCVIPTag() }
                    if m.official == true { CCOfficialTag() }
                    Text(CCTime.convText(m.createdAt)).font(.system(size: 10.5)).foregroundColor(.secondary.opacity(0.8))
                }
                if m.type == "image" {
                    CCAsyncImage(urlString: m.url ?? "")
                        .frame(width: 150, height: 150)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    Text(m.recalled == true ? "消息已撤回" : (m.text ?? ""))
                        .font(.system(size: 14.5))
                        .lineSpacing(2)
                        .padding(.horizontal, 11).padding(.vertical, 8)
                        .background(Color(uiColor: .systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            Spacer(minLength: 20)
        }
    }

    private func load(silent: Bool = false) async {
        if loading { return }
        loading = true
        do {
            let page = try await CCAPI.shared.square(limit: 60)
            msgs = page.messages
            online = page.online ?? 0
            today = page.today ?? 0
        } catch {
            if !silent { engine.toast = error.localizedDescription }
        }
        loading = false
    }

    private func send() async {
        let t = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        sending = true
        do {
            try await CCAPI.shared.squareSend(text: t)
            input = ""
            await load(silent: true)
        } catch {
            engine.toast = error.localizedDescription
        }
        sending = false
    }
}
