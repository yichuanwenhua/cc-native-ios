import SwiftUI

@MainActor
struct LoginView: View {
    @EnvironmentObject private var engine: SyncEngine

    @State private var account = ""
    @State private var password = ""
    @State private var loading = false
    @State private var error: String?
    @State private var showAdvanced = false
    @State private var serverText = CCConfig.base
    @State private var showPrivacy = false

    @FocusState private var focus: Field?
    private enum Field { case account, password }

    var body: some View {
        ZStack {
            background
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 44)
                    logo
                    titleBlock
                    form
                    if let error {
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    loginButton
                    advanced
                    Spacer(minLength: 16)
                    footer
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onTapGesture { focus = nil }
        .sheet(isPresented: $showPrivacy) {
            PrivacySheet()
        }
    }

    // MARK: - 视觉

    private var background: some View {
        LinearGradient(
            colors: [CCTheme.brandDeep, CCTheme.brand.opacity(0.92), CCTheme.brandDeep],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .overlay(
            Circle()
                .fill(Color.white.opacity(0.10))
                .frame(width: 420, height: 420)
                .blur(radius: 90)
                .offset(x: 120, y: -160)
        )
        .ignoresSafeArea()
    }

    private var logo: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.10))
                .frame(width: 92, height: 92)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
            Text("CC")
                .font(.system(size: 38, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .kerning(1.5)
        }
        .shadow(color: .black.opacity(0.25), radius: 18, y: 10)
    }

    private var titleBlock: some View {
        VStack(spacing: 6) {
            Text("登录 CC").font(.system(size: 22, weight: .semibold)).foregroundColor(.white)
            Text("原生 App 版 · 消息与聊天记录都留在本机")
                .font(.system(size: 12.5))
                .foregroundColor(.white.opacity(0.65))
        }
    }

    private var form: some View {
        VStack(spacing: 12) {
            field(icon: "person.fill", placeholder: "CC 号", text: $account, secure: false, field: .account)
            field(icon: "lock.fill", placeholder: "密码", text: $password, secure: true, field: .password)
        }
    }

    private func field(icon: String, placeholder: String, text: Binding<String>, secure: Bool, field: Field) -> some View {
        HStack(spacing: 10) {
            CCIconView(icon, size: 20)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white.opacity(0.55))
                .frame(width: 20)
            Group {
                if secure {
                    SecureField("", text: text, prompt: Text(placeholder).foregroundColor(.white.opacity(0.45)))
                } else {
                    TextField("", text: text, prompt: Text(placeholder).foregroundColor(.white.opacity(0.45)))
                }
            }
            .font(.system(size: 15))
            .foregroundColor(.white)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .focused($focus, equals: field)
            .submitLabel(field == .account ? .next : .done)
            .onSubmit { focus = field == .account ? .password : nil }
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .background(Color.white.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(focus == field ? 0.42 : 0.14), lineWidth: 1)
        )
    }

    private var loginButton: some View {
        Button {
            submit()
        } label: {
            HStack(spacing: 8) {
                if loading { ProgressView().tint(.white).scaleEffect(0.85) }
                Text(loading ? "正在登录…" : "登录")
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundColor(CCTheme.brandDeep)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .disabled(loading || account.isEmpty || password.isEmpty)
        .opacity(account.isEmpty || password.isEmpty ? 0.55 : 1)
    }

    private var advanced: some View {
        VStack(spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showAdvanced.toggle() }
            } label: {
                Text(showAdvanced ? "收起高级设置" : "高级设置（服务器地址）")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.55))
            }
            if showAdvanced {
                VStack(alignment: .leading, spacing: 8) {
                    Text("接口基址").font(.system(size: 11)).foregroundColor(.white.opacity(0.5))
                    TextField("https://yccmhq.cn/cc", text: $serverText)
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .keyboardType(.URL)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(Color.white.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Button("保存地址") {
                        CCConfig.base = serverText
                        serverText = CCConfig.base
                        error = "已切换到 \(CCConfig.base)"
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                }
                .padding(14)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text("登录即表示同意")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.45))
            HStack(spacing: 6) {
                Button("隐私保护指引") { showPrivacy = true }
                Text("·").foregroundColor(.white.opacity(0.35))
                Button("平台规则") { showPrivacy = true }
            }
            .font(.system(size: 11))
            .foregroundColor(.white.opacity(0.7))

            Link(destination: URL(string: "https://beian.miit.gov.cn/")!) {
                Text("鄂ICP备2025113322号-1")
                    .font(.system(size: 10.5))
                    .foregroundColor(.white.opacity(0.45))
            }
            Text("湖北熠川文化传媒有限公司")
                .font(.system(size: 10.5))
                .foregroundColor(.white.opacity(0.35))
        }
        .padding(.top, 6)
    }

    // MARK: - 动作

    private func submit() {
        guard !loading else { return }
        focus = nil
        loading = true
        error = nil
        CCConfig.base = serverText
        Task { @MainActor in
            do {
                try await engine.login(account: account.trimmingCharacters(in: .whitespaces),
                                       password: password)
            } catch {
                self.error = error.localizedDescription
            }
            loading = false
        }
    }
}

// MARK: - 隐私/规则

@MainActor
struct PrivacySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = "正在读取…"

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text)
                    .font(.system(size: 13.5))
                    .lineSpacing(4)
                    .padding(18)
            }
            .navigationTitle("隐私与规则")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .task { @MainActor in
            do {
                let r = try await CCAPI.shared.call("/legal", authorized: false, as: CCJSONText.self)
                var parts: [String] = []
                if let docs = r.docs {
                    for d in docs {
                        parts.append("【\(d.title ?? "")】\n\(d.summary ?? "")")
                    }
                }
                text = parts.isEmpty ? "暂无内容" : parts.joined(separator: "\n\n")
            } catch {
                text = "暂时无法获取，请稍后再试。"
            }
        }
    }
}

struct CCJSONText: Decodable {
    struct Doc: Decodable {
        var key: String?
        var title: String?
        var summary: String?
    }
    var updated: String?
    var version: String?
    var docs: [Doc]?
}
