import SwiftUI

@MainActor
struct DiscoverView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        MomentsView()
                    } label: {
                        entry(icon: "circle.dotted", title: "朋友圈", tint: CCTheme.brand)
                    }
                    NavigationLink {
                        SquareView()
                    } label: {
                        entry(icon: "antenna.radiowaves.left.and.right", title: "同频聊天", tint: CCTheme.emerald)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("发现")
        }
    }

    private func entry(icon: String, title: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(tint)
                .frame(width: 26)
            Text(title).font(.system(size: 15.5))
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 朋友圈

@MainActor
struct MomentsView: View {
    @State private var items: [CCMoment] = []
    @State private var loading = false
    @State private var hasMore = true

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(items) { m in
                    MomentCard(moment: m) {
                        Task { @MainActor in await like(m) }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    Divider().padding(.leading, 16)
                }
                if hasMore && !items.isEmpty {
                    Button {
                        Task { @MainActor in await loadMore() }
                    } label: {
                        Text(loading ? "加载中…" : "加载更早的动态")
                            .font(.system(size: 12.5))
                            .foregroundColor(.secondary)
                            .padding(.vertical, 16)
                    }
                }
                if items.isEmpty && !loading {
                    VStack(spacing: 8) {
                        Image(systemName: "photo.on.rectangle").font(.system(size: 34, weight: .light)).foregroundColor(.secondary.opacity(0.5))
                        Text("还没有动态").font(.system(size: 14)).foregroundColor(.secondary)
                    }
                    .padding(.top, 80)
                }
            }
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("朋友圈")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load(reset: true) }
        .task { @MainActor in if items.isEmpty { await load(reset: true) } }
        .onReceive(NotificationCenter.default.publisher(for: .ccSquareChanged)) { _ in }
    }

    private func load(reset: Bool) async {
        if loading { return }
        loading = true
        do {
            let before = reset ? nil : items.last?.at
            let page = try await CCAPI.shared.moments(before: before, limit: 20)
            if reset { items = page.moments } else { items += page.moments }
            hasMore = page.hasMore ?? false
        } catch {
            hasMore = false
        }
        loading = false
    }

    private func loadMore() async { await load(reset: false) }

    private func like(_ m: CCMoment) async {
        try? await CCAPI.shared.likeMoment(id: m.id)
        await load(reset: true)
    }
}

@MainActor
struct MomentCard: View {
    let moment: CCMoment
    let onLike: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                CCAvatar(name: moment.fromName ?? "用户",
                         imageURL: moment.fromAvatarImage ?? "",
                         index: moment.fromAvatar ?? 0, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(moment.fromName ?? "用户").font(.system(size: 14.5, weight: .semibold))
                        if moment.vip == true { CCVIPTag() }
                        if moment.official == true { CCOfficialTag(type: moment.officialType ?? "platform") }
                    }
                    if let t = moment.text, !t.isEmpty {
                        Text(t)
                            .font(.system(size: 14.5))
                            .lineSpacing(3)
                            .textSelection(.enabled)
                    }
                }
                Spacer(minLength: 0)
            }

            if let imgs = moment.images, !imgs.isEmpty {
                imageGrid(imgs)
            }

            HStack(spacing: 14) {
                Text(CCTime.momentText(moment.at))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Spacer()
                Button(action: onLike) {
                    HStack(spacing: 4) {
                        Image(systemName: (moment.likes?.isEmpty == false) ? "heart.fill" : "heart")
                            .font(.system(size: 12))
                        Text((moment.likes?.count ?? 0) > 0 ? "\(moment.likes?.count ?? 0)" : "赞")
                            .font(.system(size: 12))
                    }
                    .foregroundColor((moment.likes?.isEmpty == false) ? .red : .secondary)
                }
                .buttonStyle(.plain)
                HStack(spacing: 4) {
                    Image(systemName: "bubble.right").font(.system(size: 12))
                    Text("\(moment.comments?.count ?? 0)").font(.system(size: 12))
                }
                .foregroundColor(.secondary)
            }
            .padding(.leading, 50)

            if let comments = moment.comments, !comments.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(comments.enumerated()), id: \.offset) { _, c in
                        (Text(c.name ?? "用户").font(.system(size: 12.5, weight: .medium))
                         + Text("：\(c.text ?? "")").font(.system(size: 12.5)))
                            .foregroundColor(.primary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.leading, 50)
            }
        }
    }

    private func imageGrid(_ imgs: [String]) -> some View {
        let columns = imgs.count == 1
            ? [GridItem(.flexible())]
            : [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)]
        return LazyVGrid(columns: columns, spacing: 4) {
            ForEach(imgs.prefix(9), id: \.self) { u in
                CCAsyncImage(urlString: u)
                    .frame(height: imgs.count == 1 ? 220 : 96)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
        .padding(.leading, 50)
    }
}
