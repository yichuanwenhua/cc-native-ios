import Foundation
import UIKit
import UserNotifications

/// 通知中心：负责「首启引导 → 申请系统权限 → 上报 deviceToken → 点通知直达会话」
/// 注意：远程推送需要一份带 Push Notifications 能力的描述文件（付费开发者账号才有），
/// 免费 Apple ID 自签只能拿到本地通知，收不到服务器推来的消息提醒。
@MainActor
final class PushManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = PushManager()

    @Published private(set) var status: UNAuthorizationStatus = .notDetermined
    @Published private(set) var deviceToken: String?
    /// 冷启动时点通知，先记下来，等会话列表出现再跳
    @Published var pendingConvId: String?

    private let center = UNUserNotificationCenter.current()

    var isAuthorized: Bool { status == .authorized || status == .provisional }

    var statusText: String {
        switch status {
        case .authorized: return "已开启"
        case .provisional: return "已开启（静默）"
        case .denied: return "已关闭"
        case .notDetermined: return "未设置"
        case .ephemeral: return "临时授权"
        @unknown default: return "未设置"
        }
    }

    func setup() {
        center.delegate = self
        deviceToken = UserDefaults.standard.string(forKey: "cc.deviceToken")
        refreshStatus()
    }

    func refreshStatus() {
        center.getNotificationSettings { settings in
            let s = settings.authorizationStatus
            Task { @MainActor in
                self.status = s
                if s == .authorized || s == .provisional {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
    }

    /// 真正弹系统授权框；返回是否拿到权限
    @discardableResult
    func requestPermission() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            refreshStatus()
            if granted { UIApplication.shared.registerForRemoteNotifications() }
            return granted
        } catch {
            return false
        }
    }

    /// 登录成功后补一次注册（此时才有 token 可以关联用户）
    func onLoginSuccess() {
        refreshStatus()
        if isAuthorized { UIApplication.shared.registerForRemoteNotifications() }
        if let t = deviceToken { uploadToken(t) }
        updateBadge(SyncEngine.shared.unreadTotal)
    }

    func handleDeviceToken(_ data: Data) {
        let hex = data.map { String(format: "%02x", $0) }.joined()
        deviceToken = hex
        UserDefaults.standard.set(hex, forKey: "cc.deviceToken")
        uploadToken(hex)
    }

    func uploadToken(_ hex: String) {
        guard CCAPI.token != nil else { return }
        Task {
            do { try await CCAPI.shared.registerPush(token: hex) }
            catch { /* 服务端还没加推送接口时静默失败，不影响使用 */ }
        }
    }

    func updateBadge(_ count: Int) {
        if #available(iOS 16.0, *) {
            center.setBadgeCount(max(0, count))
        } else {
            UIApplication.shared.applicationIconBadgeNumber = max(0, count)
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                               willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        // App 在前台也把横幅弹出来，并且顺手拉一次差量，保证列表里的内容是新的
        await SyncEngine.shared.deltaSync()
        return [.banner, .list, .sound, .badge]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                               didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let convId = (info["convId"] as? String) ?? (info["conversationId"] as? String) ?? ""
        if !convId.isEmpty {
            pendingConvId = convId
            NotificationCenter.default.post(name: .ccOpenConversation, object: convId)
        }
    }
}
