import SwiftUI

// MARK: - 转发给…（对应网页版 openForwardPicker / forwardTo）

@MainActor
struct ForwardSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var engine: SyncEngine

    let row: MsgRow
    var onDone: (String) -> Void

    @State private var convs: [ConvRow] = []
    @State private var keyword = ""
    @State private var busy = false
    @State private var error: String?

    private var filtered: [ConvRow] {
        let kw = keyword.trimmingCharacters(in: .whitespaces).lowercased()
        guard !kw.isEmpty else { return convs }
        return convs.filter { $0.title.lowercased().contains(kw) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("转发给…").font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                    Text(footTip).font(.system(size: 11.5)).foregroundColor(CC.text3)
                }
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)

            HStack(spacing: 8) {
                CCIconView("i-search", size: 16, color: CC.text3)
                TextField("搜索会话", text: $keyword)
                    .font(.system(size: 13.5))
                    .textInputAutocapitalization(.never)
            }
            .padding(.horizontal, 11)
            .frame(height: 36)
            .background(CC.inputBg)
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(CC.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .padding(.horizontal, 14)

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(filtered) { c in
                        Button { send(c) } label: {
                            HStack(spacing: 10) {
                                if c.type == "group" {
                                    CCAvatar(url: nil, name: c.title, size: 36, radius: 10)
                                } else {
                                    CCAvatar(url: nil, name: c.title, size: 36)
                                }
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(c.title).font(.system(size: 14.5)).foregroundColor(CC.text).lineLimit(1)
                                    Text(c.type == "group" ? "群聊" : "好友")
                                        .font(.system(size: 11)).foregroundColor(CC.text3)
                                }
                                Spacer()
                                Text("发送").font(.system(size: 12, weight: .semibold)).foregroundColor(CC.greenDark)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 7)
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)
                    }
                    if filtered.isEmpty {
                        Text("没有匹配的会话").font(.system(size: 12.5)).foregroundColor(CC.text3)
                            .padding(.top, 30)
                    }
                }
                if let error { Text(error).font(.system(size: 12)).foregroundColor(CC.danger).padding(.top, 8) }
            }
        }
        .background(CC.panel)
        .onAppear { convs = LocalDB.shared.conversations() }
    }

    private var footTip: String {
        switch row.type {
        case "text": return "转发后原消息内容不变"
        case "image": return "转发这张图片"
        default: return "转发这条消息"
        }
    }

    private func send(_ c: ConvRow) {
        guard !busy else { return }
        busy = true
        error = nil
        Task {
            do {
                try await CCAPI.shared.forwardMessage(convId: c.id, type: row.type,
                                                     text: row.text, url: row.url)
                engine.toast = "已转发给 \(c.title)"
                busy = false
                dismiss()
                onDone(c.id)
            } catch {
                busy = false
                self.error = error.localizedDescription
            }
        }
    }
}

extension CCAPI {
    func forwardMessage(convId: String, type: String, text: String, url: String) async throws {
        var body: [String: Any] = ["convId": convId, "type": type, "text": text]
        if !url.isEmpty { body["url"] = url }
        let _: CCEmpty = try await call("/messages", method: "POST", body: body, as: CCEmpty.self)
    }
}

// MARK: - 地区选择（省 / 市 / 区，数据来自网页版同源 regions.json）

struct CCRegion: Decodable {
    var name: String
    var children: [CCRegion]?
}

@MainActor
struct RegionPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    var current: String
    var onPick: (String) -> Void

    @State private var data: [CCRegion] = []
    @State private var province: CCRegion?
    @State private var city: CCRegion?
    @State private var loading = true
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("选择地区").font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)

            ScrollView {
                if loading {
                    ProgressView().padding(.top, 40)
                } else if data.isEmpty {
                    Text(error ?? "地区数据加载失败").font(.system(size: 13)).foregroundColor(CC.text3)
                        .padding(.top, 40)
                } else {
                    VStack(spacing: 0) {
                        if let province {
                            row(title: "省份", value: province.name, expanded: true) {
                                self.province = nil; self.city = nil
                            }
                        } else {
                            ForEach(data, id: \.name) { p in
                                tapRow(p.name) {
                                    province = p
                                    city = nil
                                    if (p.children ?? []).isEmpty {
                                        pick(p.name)
                                    }
                                }
                            }
                        }

                        if let province, !(province.children ?? []).isEmpty {
                            if let city {
                                row(title: province.name, value: city.name, expanded: true) {
                                    self.city = nil
                                }
                                ForEach(city.children ?? [], id: \.name) { d in
                                    tapRow(d.name) { pick([province.name, city.name, d.name].joined(separator: " ")) }
                                }
                            } else {
                                ForEach(province.children ?? [], id: \.name) { c in
                                    tapRow(c.name) {
                                        if (c.children ?? []).isEmpty {
                                            pick([province.name, c.name].joined(separator: " "))
                                        } else {
                                            city = c
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
        }
        .background(CC.panel)
        .task { await load() }
    }

    private func row(title: String, value: String, expanded: Bool, onTap: @escaping () -> Void) -> some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Text(title).font(.system(size: 12)).foregroundColor(CC.text3)
                Text(value).font(.system(size: 14, weight: .medium)).foregroundColor(CC.greenDark)
                Spacer()
                Text("重选").font(.system(size: 11.5)).foregroundColor(CC.text3)
            }
            .padding(.horizontal, 10).padding(.vertical, 10)
            .background(CC.green.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .padding(.bottom, 6)
        }
        .buttonStyle(.plain)
    }

    private func tapRow(_ title: String, onTap: @escaping () -> Void) -> some View {
        Button(action: onTap) {
            HStack {
                Text(title).font(.system(size: 14.5)).foregroundColor(CC.text)
                Spacer()
                CCIconView("i-chevron-right", size: 13, color: CC.text3)
            }
            .padding(.horizontal, 10).padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .bottom)
    }

    private func pick(_ v: String) {
        onPick(v)
        dismiss()
    }

    private func load() async {
        guard data.isEmpty else { return }
        loading = true
        defer { loading = false }
        let base = CCConfig.apiBase.replacingOccurrences(of: "/api", with: "")
        guard let url = URL(string: base + "/data/regions.json") else { return }
        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 20
            let (bytes, _) = try await URLSession.shared.data(for: req)
            data = try JSONDecoder().decode([CCRegion].self, from: bytes)
        } catch {
            self.error = "地区数据加载失败，请稍后重试"
        }
    }
}
