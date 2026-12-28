import SwiftUI
import PhotosUI
import UIKit

@MainActor
struct ChatView: View {
    let convId: String

    @EnvironmentObject private var engine: SyncEngine
    @State private var rows: [MsgRow] = []
    @State private var input = ""
    @State private var sending = false
    @State private var pickItem: PhotosPickerItem?
    @State private var fullImage: UIImage?
    @State private var title = "聊天"
    @State private var loadingOlder = false
    @State private var noMore = false
    @FocusState private var focused: Bool

    private var isGroup: Bool { convId.hasPrefix("g:") }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        olderButton
                        ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                            if showTime(idx) {
                                Text(CCTime.text(row.createdAt))
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .padding(.vertical, 6)
                            }
                            MessageBubble(row: row,
                                          isMine: row.fromId == engine.myId,
                                          showName: isGroup,
                                          name: senderName(row),
                                          avatarURL: avatarURL(row),
                                          avatarIndex: 0,
                                          myName: engine.me?.displayName ?? "我",
                                          myAvatar: engine.me?.avatarImage ?? "",
                                          onTapImage: { img in fullImage = img })
                                .id(row.id)
                        }
                        Color.clear.frame(height: 6).id("bottom")
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: rows.count) { _ in
                    guard !loadingOlder else { return }
                    withAnimation(.easeOut(duration: 0.18)) { proxy.scrollTo("bottom", anchor: .bottom) }
                }
                .onAppear {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }

            inputBar
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { @MainActor in
            engine.openConvId = convId
            engine.ensureConversation(convId: convId)
            loadLocal()
            await engine.markRead(convId)
            await engine.ensureMessages(convId)
            loadLocal()
        }
        .onDisappear { engine.openConvId = nil }
        .onReceive(NotificationCenter.default.publisher(for: .ccMessagesChanged)) { note in
            if let c = note.object as? String, c != convId { return }
            loadLocal()
            if engine.openConvId == convId { Task { @MainActor in await engine.markRead(convId) } }
        }
        .onChange(of: pickItem) { item in
            guard let item else { return }
            Task { @MainActor in await sendPhoto(item) }
        }
        .fullScreenCover(item: Binding(
            get: { fullImage.map { ImageBox(image: $0) } },
            set: { _ in fullImage = nil }
        )) { box in
            ImageViewer(image: box.image)
        }
    }

    // MARK: - 子视图

    private var olderButton: some View {
        Group {
            if !rows.isEmpty && !noMore {
                Button {
                    Task { @MainActor in await loadOlderPage() }
                } label: {
                    HStack(spacing: 6) {
                        if loadingOlder { ProgressView().scaleEffect(0.7) }
                        Text(loadingOlder ? "加载中…" : "查看更早的消息")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 10)
                }
            }
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            PhotosPicker(selection: $pickItem, matching: .images, photoLibrary: .shared()) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 19, weight: .regular))
                    .foregroundColor(CCTheme.brand)
                    .frame(width: 34, height: 34)
            }

            TextField("发送消息…", text: $input, axis: .vertical)
                .font(.system(size: 15))
                .lineLimit(1...4)
                .focused($focused)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(uiColor: .secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            Button {
                sendText()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(canSend ? CCTheme.brand : Color.secondary.opacity(0.35))
            }
            .disabled(!canSend)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.regularMaterial)
        .overlay(alignment: .top) {
            Divider().opacity(0.35)
        }
    }

    private var canSend: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !sending
    }

    // MARK: - 数据

    private func loadLocal() {
        rows = LocalDB.shared.messages(convId: convId, limit: 200)
        title = LocalDB.shared.convTitle(convId) ?? "聊天"
    }

    private func showTime(_ i: Int) -> Bool {
        if i == 0 { return true }
        return rows[i].createdAt - rows[i - 1].createdAt > 5 * 60 * 1000
    }

    private func senderName(_ row: MsgRow) -> String {
        if !row.fromName.isEmpty { return row.fromName }
        return "用户"
    }

    private func avatarURL(_ row: MsgRow) -> String {
        if row.fromId == engine.myId { return engine.me?.avatarImage ?? "" }
        if let f = engine.friends.first(where: { $0.id == row.fromId }) { return f.avatarImage ?? "" }
        return ""
    }

    private func loadOlderPage() async {
        guard !loadingOlder else { return }
        loadingOlder = true
        let hasMore = await engine.loadOlder(convId)
        if !hasMore { noMore = true }
        loadLocal()
        loadingOlder = false
    }

    // MARK: - 发送

    private func sendText() {
        let t = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !sending else { return }
        input = ""
        sending = true
        Task { @MainActor in
            do {
                try await engine.send(text: t, to: convId)
            } catch {
                engine.toast = error.localizedDescription
                input = t
            }
            loadLocal()
            sending = false
        }
    }

    private func sendPhoto(_ item: PhotosPickerItem) async {
        defer { pickItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let raw = UIImage(data: data) else {
            engine.toast = "读取图片失败"
            return
        }
        let image = raw.ccResized(maxSide: 1600)
        sending = true
        do {
            try await engine.send(image: image, to: convId)
        } catch {
            engine.toast = error.localizedDescription
        }
        sending = false
        loadLocal()
    }
}

// MARK: - 气泡

@MainActor
struct MessageBubble: View {
    let row: MsgRow
    let isMine: Bool
    let showName: Bool
    let name: String
    let avatarURL: String
    let avatarIndex: Int
    let myName: String
    let myAvatar: String
    let onTapImage: (UIImage) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if isMine { Spacer(minLength: 40) }

            if !isMine {
                CCAvatar(name: name, imageURL: avatarURL, index: avatarIndex, size: 36)
            }

            VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                if showName && !isMine {
                    Text(name).font(.system(size: 11)).foregroundColor(.secondary).padding(.leading, 2)
                }
                content
            }

            if isMine {
                CCAvatar(name: myName, imageURL: myAvatar, index: 0, size: 36)
            }
            if !isMine { Spacer(minLength: 40) }
        }
        .padding(.vertical, 1)
    }

    @ViewBuilder
    private var content: some View {
        switch row.type {
        case "system":
            Text(row.text)
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Color(uiColor: .tertiarySystemFill))
                .clipShape(Capsule())
                .frame(maxWidth: .infinity)

        case "image":
            ImageBubble(row: row, onTap: onTapImage)

        case "voice":
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                Text("\(row.dur)\"")
            }
            .font(.system(size: 13))
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(bubbleBG)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

        default:
            Text(row.recalled ? "消息已撤回" : (row.text.isEmpty ? "[\(row.type)]" : row.text))
                .font(.system(size: 15))
                .foregroundColor(row.recalled ? .secondary : (isMine ? .black : .primary))
                .textSelection(.enabled)
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(bubbleBG)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var bubbleBG: Color {
        isMine ? CCTheme.bubbleMine : CCTheme.bubbleOther
    }
}

@MainActor
struct ImageBubble: View {
    let row: MsgRow
    let onTap: (UIImage) -> Void

    @State private var loaded: UIImage?

    var body: some View {
        Group {
            if let img = loaded {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                CCAsyncImage(urlString: row.url)
            }
        }
        .frame(width: 168, height: 168)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            if let img = loaded { onTap(img) }
        }
        .task { @MainActor in
            if !row.localPath.isEmpty, let d = try? Data(contentsOf: URL(fileURLWithPath: row.localPath)) {
                loaded = UIImage(data: d)
            } else if let img = CCImageStore.shared.cached(row.url) {
                loaded = img
            } else {
                loaded = await CCImageStore.shared.download(row.url)
            }
        }
    }
}

struct ImageBox: Identifiable {
    let image: UIImage
    var id: String { "\(image.hashValue)" }
}

@MainActor
struct ImageViewer: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.white.opacity(0.85))
                    }
                    .padding(16)
                }
                Spacer()
            }
        }
        .statusBarHidden(false)
    }
}

extension UIImage {
    /// 发送前压一下尺寸，12MB 的上传上限也不容易踩到
    func ccResized(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let scale = maxSide / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
