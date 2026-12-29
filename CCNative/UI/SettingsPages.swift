import SwiftUI
import PhotosUI
import UIKit

// MARK: - 设置

@MainActor
struct SettingsPage: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var onBack: () -> Void
    @State private var themeMode: CCThemeMode = CCThemeStore.mode
    @State private var showLogout = false

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "设置", onBack: onBack)
            ScrollView {
                VStack(spacing: 14) {
                    CCGroup(title: "账号") {
                        CCRow(icon: "person.crop.circle", title: "编辑资料", subtitle: "昵称、签名、头像") {
                            nav.push(.editProfile)
                        }
                        CCDivider()
                        CCRow(icon: "photo", title: "主页背景", subtitle: "自定义个人主页封面") {
                            nav.push(.editProfile)
                        }
                        CCDivider()
                        CCRow(icon: "lock.shield", title: "账号安全", subtitle: "密码、登录设备") {
                            nav.push(.security)
                        }
                    }

                    CCGroup(title: "通用") {
                        VStack(spacing: 0) {
                            HStack {
                                CCIconView("i-moon", size: 19, color: CC.text2)
                                    .font(.system(size: 16)).foregroundColor(CC.text2).frame(width: 26)
                                Text("深色模式").font(.system(size: 16)).foregroundColor(CC.text)
                                Spacer()
                                Picker("", selection: $themeMode) {
                                    ForEach(CCThemeMode.allCases, id: \.self) { m in
                                        Text(m.label).tag(m)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .frame(width: 200)
                            }
                            .padding(.horizontal, 14).frame(height: 52)
                        }
                    }

                    CCGroup(title: "隐私与合规") {
                        CCRow(icon: "hand.raised", title: "隐私保护指引") { nav.push(.legal("privacy")) }
                        CCDivider()
                        CCRow(icon: "list.bullet.rectangle", title: "个人信息收集清单") { nav.push(.legal("personal")) }
                        CCDivider()
                        CCRow(icon: "doc.text", title: "平台规则") { nav.push(.legal("rules")) }
                    }

                    CCGroup(title: "关于") {
                        CCRow(icon: "info.circle", title: "关于 CC", detail: CCConfig.appVersion) { nav.push(.about) }
                        CCDivider()
                        CCRow(icon: "sparkles", title: "功能介绍", subtitle: "核心功能与截图") { nav.push(.about) }
                    }

                    CCGroup {
                        CCRow(icon: "rectangle.portrait.and.arrow.right", title: "退出登录", chevron: false, danger: true) {
                            showLogout = true
                        }
                    }

                    Text("零钱由平台统一充值。客服与申诉请通过官方账号「CC 官方团队」联系。")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30).padding(.bottom, 20)
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
        .onChange(of: themeMode) { v in CCThemeStore.mode = v }
        .confirmationDialog("确定退出当前账号？", isPresented: $showLogout, titleVisibility: .visible) {
            Button("退出登录", role: .destructive) {
                engine.logout()
                onBack()
            }
            Button("取消", role: .cancel) {}
        }
    }
}

// MARK: - 关于

@MainActor
struct AboutPage: View {
    @EnvironmentObject private var nav: CCNav
    var onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "关于 CC", onBack: onBack)
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color(red: 0.016, green: 0.13, blue: 0.125))
                            .frame(width: 84, height: 84)
                            .overlay(Text("CC").font(.system(size: 34, weight: .bold)).foregroundColor(.white))
                        Text("CC").font(.system(size: 18, weight: .semibold)).foregroundColor(CC.text)
                        Text("版本 \(CCConfig.appVersion)").font(.system(size: 12)).foregroundColor(CC.text3)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 20)

                    CCGroup(title: "功能介绍") {
                        ForEach(features.indices, id: \.self) { i in
                            HStack(alignment: .top, spacing: 10) {
                                CCIconView(features[i].1, size: 20)
                                    .font(.system(size: 15)).foregroundColor(CC.green).frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(features[i].0).font(.system(size: 15)).foregroundColor(CC.text)
                                    Text(features[i].2).font(.system(size: 12)).foregroundColor(CC.text3)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 14).padding(.vertical, 10)
                        }
                    }

                    CCGroup(title: "备案信息") {
                        CCRow(icon: "building.2", title: "主办单位", detail: "湖北熠川文化传媒有限公司", chevron: false)
                        CCDivider()
                        CCRow(icon: "number", title: "备案号", detail: "鄂ICP备2025113322号-1", chevron: false)
                    }

                    Text("CC 是一款自研即时通讯产品，聊天记录加密传输，图片与消息按需缓存到本机。")
                        .font(.system(size: 11)).foregroundColor(CC.text3)
                        .multilineTextAlignment(.center).padding(.horizontal, 24)
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
    }

    private var features: [(String, String, String)] {
        [
            ("即时聊天", "bubble.left.and.bubble.right", "文字、图片、表情与已读回执，会话列表按最新消息排序"),
            ("本地存储", "internaldrive", "聊天记录写入本机 SQLite，二次进站秒开，不再整页刷新"),
            ("同频聊天", "dot.radiowaves.left.and.right", "全平台公共交流入口，随时开聊"),
            ("朋友圈与话题", "photo.on.rectangle.angled", "发动态、看好友动态，话题广场一起聊"),
            ("会员与钱包", "crown", "会员权益、卡包、零钱与交易明细"),
        ]
    }
}

// MARK: - 合规文本

@MainActor
struct LegalPage: View {
    var kind: String
    var onBack: () -> Void
    @State private var title = ""
    @State private var body_ = ""
    @State private var updated = ""
    @State private var error = ""

    private var fallbackTitle: String {
        switch kind {
        case "privacy": return "隐私保护指引"
        case "personal": return "个人信息收集清单"
        case "rules": return "平台规则"
        default: return "合规文本"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: title.isEmpty ? fallbackTitle : title, onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if !updated.isEmpty {
                        Text("更新日期：\(updated)").font(.system(size: 11)).foregroundColor(CC.text3)
                    }
                    if !error.isEmpty {
                        Text(error).font(.system(size: 13)).foregroundColor(CC.danger)
                    }
                    Text(body_.isEmpty ? "正在加载…" : body_)
                        .font(.system(size: 13.5))
                        .foregroundColor(CC.text)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
            }
        }
        .background(CC.bg)
        .task {
            do {
                let r = try await CCAPI.shared.legal(kind: kind)
                if let t = r.title, !t.isEmpty { title = t }
                if let u = r.updated { updated = u }
                if let b = r.body, !b.isEmpty { body_ = b }
                else if let d = r.doc {
                    body_ = Self.flatten(d)
                }
            } catch {
                self.error = "加载失败：\(error.localizedDescription)"
            }
        }
    }

    static func flatten(_ any: CCAny) -> String {
        switch any {
        case .string(let s): return s
        case .array(let a): return a.map { flatten($0) }.joined(separator: "\n\n")
        case .object(let o):
            return o.keys.sorted().map { k in "\(k)\n\(flatten(o[k] ?? .null))" }.joined(separator: "\n\n")
        case .number(let n): return String(n)
        case .bool(let b): return b ? "true" : "false"
        case .null: return ""
        }
    }
}

// MARK: - 编辑资料

@MainActor
struct EditProfilePage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void

    @State private var nickname = ""
    @State private var signature = ""
    @State private var region = ""
    @State private var showRegion = false
    @State private var avatarItem: PhotosPickerItem? = nil
    @State private var coverItem: PhotosPickerItem? = nil
    @State private var busy = false

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "编辑资料", onBack: onBack) {
                Button("保存") { save() }
                    .font(.system(size: 15, weight: .medium)).foregroundColor(CC.green)
                    .disabled(busy)
            }
            ScrollView {
                VStack(spacing: 14) {
                    CCGroup {
                        HStack {
                            Text("头像").font(.system(size: 16)).foregroundColor(CC.text)
                            Spacer()
                            PhotosPicker(selection: $avatarItem, matching: .images) {
                                CCAvatar(url: engine.me?.avatarImage, name: engine.me?.displayName ?? "我", size: 50)
                            }
                        }
                        .padding(.horizontal, 14).frame(height: 68)
                        CCDivider()
                        HStack {
                            Text("主页背景").font(.system(size: 16)).foregroundColor(CC.text)
                            Spacer()
                            PhotosPicker(selection: $coverItem, matching: .images) {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(CC.hover).frame(width: 66, height: 40)
                                    .overlay(CCIconView("photo", size: 20, color: CC.text3))
                            }
                        }
                        .padding(.horizontal, 14).frame(height: 62)
                    }

                    CCGroup {
                        field("昵称", text: $nickname, placeholder: "你的昵称")
                        CCDivider()
                        field("签名", text: $signature, placeholder: "一句话介绍自己")
                        CCDivider()
                        CCRow(icon: "i-map-pin", title: "地区",
                              detail: region.isEmpty ? "未设置" : region) { showRegion = true }
                        CCDivider()
                        CCRow(icon: "i-hash", title: "CC 号", detail: engine.me?.account ?? "", chevron: false)
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
        .onAppear {
            nickname = engine.me?.nickname ?? ""
            signature = engine.me?.signature ?? ""
            region = engine.me?.region ?? ""
        }
        .onChange(of: avatarItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data),
                   let jpeg = img.jpegData(compressionQuality: 0.8) {
                    do {
                        try await CCAPI.shared.updateAvatar(jpeg: jpeg)
                        await refreshMe()
                        engine.toast = "头像已更新"
                    } catch { engine.toast = error.localizedDescription }
                }
                avatarItem = nil
            }
        }
        .onChange(of: coverItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data),
                   let jpeg = img.jpegData(compressionQuality: 0.8) {
                    do {
                        try await CCAPI.shared.updateCover(jpeg: jpeg)
                        await refreshMe()
                        engine.toast = "背景已更新"
                    } catch { engine.toast = error.localizedDescription }
                }
                coverItem = nil
            }
        }
        .sheet(isPresented: $showRegion) {
            RegionPickerSheet(current: region) { v in
                region = v
                engine.toast = "地区已选：\(v)"
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func field(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        HStack(spacing: 12) {
            Text(label).font(.system(size: 16)).foregroundColor(CC.text).frame(width: 52, alignment: .leading)
            TextField(placeholder, text: text).textFieldStyle(.plain).font(.system(size: 15))
        }
        .padding(.horizontal, 14).frame(height: 50)
    }

    private func save() {
        busy = true
        Task {
            do {
                try await CCAPI.shared.updateProfile([
                    "nickname": nickname, "signature": signature, "region": region,
                ])
                await refreshMe()
                engine.toast = "资料已保存"
                onBack()
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }

    private func refreshMe() async {
        if let u = try? await CCAPI.shared.me() {
            engine.reloadLocal()
            _ = u
        }
        try? await engine.bootstrap()
    }
}

// MARK: - 账号安全

@MainActor
struct SecurityPage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void
    @State private var oldPwd = ""
    @State private var newPwd = ""
    @State private var confirmPwd = ""
    @State private var busy = false

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "账号安全", onBack: onBack)
            ScrollView {
                VStack(spacing: 14) {
                    CCGroup(title: "修改密码", footer: "修改后其他设备需要重新登录") {
                        secureField("当前密码", text: $oldPwd)
                        CCDivider()
                        secureField("新密码", text: $newPwd)
                        CCDivider()
                        secureField("确认新密码", text: $confirmPwd)
                    }

                    CCGroup {
                        CCRow(icon: "iphone", title: "登录设备", detail: "本机", chevron: false)
                        CCDivider()
                        CCRow(icon: "envelope", title: "绑定邮箱", detail: "未绑定", chevron: false)
                    }

                    Button {
                        changePassword()
                    } label: {
                        Text("保存新密码")
                            .font(.system(size: 16, weight: .medium)).foregroundColor(.white)
                            .frame(maxWidth: .infinity).frame(height: 46)
                            .background(CC.green)
                            .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                    }
                    .disabled(busy)
                    .padding(.horizontal, 12)
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
    }

    private func secureField(_ label: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Text(label).font(.system(size: 16)).foregroundColor(CC.text).frame(width: 92, alignment: .leading)
            SecureField("", text: text).textFieldStyle(.plain).font(.system(size: 15))
        }
        .padding(.horizontal, 14).frame(height: 50)
    }

    private func changePassword() {
        guard newPwd.count >= 6 else { engine.toast = "新密码至少 6 位"; return }
        guard newPwd == confirmPwd else { engine.toast = "两次输入的新密码不一致"; return }
        busy = true
        Task {
            do {
                try await CCAPI.shared.changePassword(old: oldPwd, new: newPwd)
                engine.toast = "密码已修改"
                oldPwd = ""; newPwd = ""; confirmPwd = ""
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}
