import SwiftUI

@MainActor
struct ContactsView: View {
    @EnvironmentObject private var engine: SyncEngine
    @State private var showAdd = false
    @State private var keyword = ""

    private var official: [CCUser] { engine.friends.filter { $0.official == true } }
    private var normal: [CCUser] { engine.friends.filter { $0.official != true } }

    private var filtered: [CCUser] {
        let k = keyword.trimmingCharacters(in: .whitespaces)
        guard !k.isEmpty else { return normal }
        return normal.filter { ($0.nickname ?? "").localizedCaseInsensitiveContains(k) || ($0.account ?? "").contains(k) }
    }

    var body: some View {
        NavigationStack {
            List {
                if !official.isEmpty {
                    Section("官方") {
                        ForEach(official) { u in
                            NavigationLink(value: u.id) { row(u) }
                        }
                    }
                }

                Section(normal.isEmpty ? "还没有好友" : "好友（\(normal.count)）") {
                    if normal.isEmpty {
                        Button {
                            showAdd = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "person.badge.plus")
                                    .foregroundColor(CCTheme.brand)
                                Text("用 CC 号添加好友")
                                    .font(.system(size: 14))
                            }
                        }
                    } else {
                        ForEach(filtered) { u in
                            NavigationLink(value: u.id) { row(u) }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $keyword, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索好友昵称或 CC 号")
            .navigationTitle("通讯录")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAdd = true
                    } label: {
                        Text("添加好友").font(.system(size: 14, weight: .medium))
                    }
                }
            }
            .navigationDestination(for: String.self) { userId in
                if let u = engine.friends.first(where: { $0.id == userId }) {
                    ChatView(convId: engine.convId(with: u))
                } else {
                    Text("用户不存在")
                }
            }
            .sheet(isPresented: $showAdd) {
                AddFriendView()
            }
            .refreshable {
                try? await engine.bootstrap()
            }
        }
    }

    private func row(_ u: CCUser) -> some View {
        HStack(spacing: 12) {
            CCAvatar(name: u.remark?.isEmpty == false ? (u.remark ?? "") : u.displayName,
                     imageURL: u.avatarImage ?? "", index: u.avatar ?? 0, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(u.remark?.isEmpty == false ? (u.remark ?? "") : u.displayName)
                        .font(.system(size: 15, weight: .medium))
                    if u.official == true { CCOfficialTag(type: u.officialTypeValue) }
                    if u.isVIP { CCVIPTag() }
                }
                Text(u.signature?.isEmpty == false ? (u.signature ?? "") : "CC 号 \(u.account ?? "")")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if u.online == true {
                Circle().fill(Color.green).frame(width: 8, height: 8)
            }
        }
        .padding(.vertical, 3)
    }
}

// MARK: - 添加好友（必须精确输入完整 CC 号，和网页版规则一致）

@MainActor
struct AddFriendView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var engine: SyncEngine

    @State private var account = ""
    @State private var searching = false
    @State private var result: CCSearchUser?
    @State private var message: String?
    @State private var done = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("对方的完整 CC 号")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    HStack(spacing: 10) {
                        TextField("例如 100086", text: $account)
                            .keyboardType(.numberPad)
                            .font(.system(size: 16, design: .rounded))
                            .padding(.horizontal, 12)
                            .frame(height: 46)
                            .background(Color(uiColor: .secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        Button {
                            Task { @MainActor in await search() }
                        } label: {
                            if searching { ProgressView().scaleEffect(0.8).frame(width: 60, height: 46) }
                            else { Text("查找").font(.system(size: 14, weight: .medium)).frame(width: 60, height: 46) }
                        }
                        .foregroundColor(.white)
                        .background(CCTheme.brand)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .disabled(account.trimmingCharacters(in: .whitespaces).isEmpty || searching)
                    }
                    Text("CC 只支持按完整号码精确查找，不支持昵称模糊搜索")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                if let message {
                    Text(message).font(.system(size: 13)).foregroundColor(.secondary)
                }

                if let u = result {
                    HStack(spacing: 12) {
                        CCAvatar(name: u.nickname ?? "用户", imageURL: u.avatarImage ?? "", index: u.avatar ?? 0, size: 50)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Text(u.nickname ?? "用户").font(.system(size: 16, weight: .medium))
                                if u.official == true { CCOfficialTag() }
                            }
                            Text("CC 号 \(u.account ?? "")").font(.system(size: 12)).foregroundColor(.secondary)
                        }
                        Spacer()
                        Button {
                            Task { @MainActor in await add(u) }
                        } label: {
                            Text(u.isFriend == true ? "已添加" : "加好友")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(u.isFriend == true ? Color.gray : CCTheme.brand)
                                .clipShape(Capsule())
                        }
                        .disabled(u.isFriend == true)
                    }
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Spacer()
            }
            .padding(20)
            .navigationTitle("添加好友")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func search() async {
        searching = true
        message = nil
        result = nil
        do {
            let users = try await CCAPI.shared.searchUsers(account: account.trimmingCharacters(in: .whitespaces))
            if let u = users.first {
                result = u
            } else {
                message = "没找到这个 CC 号，检查一下有没有输错"
            }
        } catch {
            message = error.localizedDescription
        }
        searching = false
    }

    private func add(_ u: CCSearchUser) async {
        do {
            try await CCAPI.shared.addFriend(userId: u.id)
            try? await engine.bootstrap()
            message = "已添加，可以开始聊天了"
            result = u
        } catch {
            message = error.localizedDescription
        }
    }
}
