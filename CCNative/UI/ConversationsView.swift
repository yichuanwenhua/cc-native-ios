import SwiftUI

@MainActor
struct ConversationsView: View {
    @EnvironmentObject private var engine: SyncEngine
    @State private var path: [String] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if engine.conversations.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(engine.conversations) { conv in
                            NavigationLink(value: conv.convId) {
                                row(conv)
                            }
                            .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14))
                        }
                    }
                    .listStyle(.plain)
                    .refreshable { await engine.deltaSync() }
                }
            }
            .navigationTitle("消息")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { statusDot }
            }
            .navigationDestination(for: String.self) { convId in
                ChatView(convId: convId)
            }
            .onReceive(NotificationCenter.default.publisher(for: .ccOpenConversation)) { note in
                if let conv = note.object as? String, !conv.isEmpty { path = [conv] }
            }
            .onAppear {
                if let conv = PushManager.shared.pendingConvId, !conv.isEmpty {
                    PushManager.shared.pendingConvId = nil
                    path = [conv]
                }
            }
        }
    }

    private var statusDot: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(engine.connected ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
            Text(engine.connected ? "在线" : "重连中")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 40, weight: .light))
                .foregroundColor(.secondary.opacity(0.5))
            Text("还没有会话")
                .font(.system(size: 15, weight: .medium))
            Text("到「通讯录」用对方的 CC 号添加好友，就能开始聊天")
                .font(.system(size: 12.5))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }

    private func row(_ conv: ConvRow) -> some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                CCAvatar(name: conv.title, imageURL: conv.peerAvatarImage,
                         index: conv.peerAvatar, size: 48,
                         square: conv.isGroup)
                if conv.online && !conv.isGroup {
                    Circle().fill(Color.green)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2))
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(conv.title).font(.system(size: 15.5, weight: .medium)).lineLimit(1)
                    if conv.official { CCOfficialTag(type: "platform") }
                    Spacer(minLength: 4)
                    Text(CCTime.convText(conv.lastAt))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                HStack(spacing: 6) {
                    Text(conv.lastText.isEmpty ? " " : conv.lastText)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    CCBadge(count: conv.unread)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
