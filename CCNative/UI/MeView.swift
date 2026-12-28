import SwiftUI
import UIKit

@MainActor
struct MeView: View {
    @EnvironmentObject private var engine: SyncEngine
    @ObservedObject private var push = PushManager.shared

    @State private var showLogout = false
    @State private var showAbout = false
    @State private var showClear = false
    @State private var msgCount = 0
    @State private var cacheSize: Int64 = 0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    profileCard
                        .listRowInsets(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
                }

                Section {
                    CCRow(icon: "bell.badge", title: "消息通知", detail: push.statusText)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if push.status == .notDetermined {
                                Task { @MainActor in await push.requestPermission() }
                            } else if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                            }
                        }
                }

                Section("本机数据") {
                    CCRow(icon: "internaldrive", title: "聊天记录", detail: "\(msgCount) 条")
                    CCRow(icon: "photo.stack", title: "图片缓存", detail: byteText(cacheSize))
                        .contentShape(Rectangle())
                        .onTapGesture { showClear = true }
                    CCRow(icon: "server.rack", title: "接口地址", detail: CCConfig.base.replacingOccurrences(of: "https://", with: ""))
                }

                Section {
                    CCRow(icon: "info.circle", title: "关于 CC", detail: "v\(CCConfig.appVersion)")
                        .contentShape(Rectangle())
                        .onTapGesture { showAbout = true }
                    Button {
                        showLogout = true
                    } label: {
                        HStack {
                            Spacer()
                            Text("退出登录").font(.system(size: 15)).foregroundColor(.red)
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    VStack(spacing: 4) {
                        Link(destination: URL(string: "https://beian.miit.gov.cn/")!) {
                            Text("鄂ICP备2025113322号-1").font(.system(size: 10.5)).foregroundColor(.secondary)
                        }
                        Text("湖北熠川文化传媒有限公司").font(.system(size: 10.5)).foregroundColor(.secondary.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("我的")
            .onAppear {
                msgCount = LocalDB.shared.messageCount()
                cacheSize = CCImageStore.shared.diskSize()
                push.refreshStatus()
            }
            .confirmationDialog("退出后本机聊天记录会保留在本地，重新登录还能看到", isPresented: $showLogout, titleVisibility: .visible) {
                Button("退出登录", role: .destructive) { engine.logout() }
                Button("取消", role: .cancel) {}
            }
            .confirmationDialog("清理后需要重新下载图片，文字聊天记录不受影响", isPresented: $showClear, titleVisibility: .visible) {
                Button("清理图片缓存", role: .destructive) {
                    CCImageStore.shared.clearDisk()
                    cacheSize = CCImageStore.shared.diskSize()
                }
                Button("取消", role: .cancel) {}
            }
            .sheet(isPresented: $showAbout) { AboutSheet() }
        }
    }

    private var profileCard: some View {
        HStack(spacing: 14) {
            CCAvatar(name: engine.me?.displayName ?? "我",
                     imageURL: engine.me?.avatarImage ?? "",
                     index: engine.me?.avatar ?? 0, size: 62)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(engine.me?.displayName ?? "未登录")
                        .font(.system(size: 18, weight: .semibold))
                    if engine.me?.isOfficialAccount == true {
                        CCOfficialTag(type: engine.me?.officialTypeValue ?? "platform")
                    }
                    if engine.me?.isVIP == true { CCVIPTag() }
                }
                Text("CC 号 \(engine.me?.account ?? "-")")
                    .font(.system(size: 12.5, design: .rounded))
                    .foregroundColor(.secondary)
                if let s = engine.me?.signature, !s.isEmpty {
                    Text(s).font(.system(size: 12)).foregroundColor(.secondary).lineLimit(2)
                }
            }
            Spacer()
        }
    }

    private func byteText(_ bytes: Int64) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return String(format: "%.0f KB", Double(bytes) / 1024) }
        return String(format: "%.1f MB", Double(bytes) / 1024 / 1024)
    }
}

@MainActor
struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(CCTheme.brandDeep)
                                .frame(width: 72, height: 72)
                            Text("CC").font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundColor(.white)
                        }
                        Text("CC 即时通讯").font(.system(size: 16, weight: .semibold))
                        Text("原生 iOS 版 v\(CCConfig.appVersion)")
                            .font(.system(size: 12)).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .listRowBackground(Color.clear)
                }
                Section {
                    Text("消息、图片与聊天记录优先保存在本机，服务器只保留平台的漫游窗口；打开 App 时先显示本地内容，再后台补差量，所以不会像网页那样每次重新加载。")
                        .font(.system(size: 13))
                        .lineSpacing(3)
                }
                Section {
                    Link("隐私保护指引", destination: URL(string: CCConfig.base + "/legal")!)
                    Link(destination: URL(string: "https://beian.miit.gov.cn/")!) {
                        Text("鄂ICP备2025113322号-1")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("关于")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
