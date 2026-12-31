import SwiftUI
import UIKit
import UserNotifications

@main
struct CCNativeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var engine = SyncEngine.shared
    /// 网页版深色模式三档：跟随系统 / 浅色 / 深色（存 cc.themeMode）
    @AppStorage("cc.themeMode") private var themeRaw = "auto"
    private var scheme: ColorScheme? {
        switch CCThemeMode(rawValue: themeRaw) ?? CCThemeMode.auto {
        case .auto: return nil
        case .light: return ColorScheme.light
        case .dark: return ColorScheme.dark
        }
    }
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(engine)
                .preferredColorScheme(scheme)
                .tint(CCTheme.brand)
                .task { @MainActor in
                    engine.boot()
                    PushManager.shared.setup()
                }
                .onChange(of: scenePhase) { phase in
                    switch phase {
                    case .active:
                        engine.refreshIfNeeded()
                        engine.startRealtime()
                        PushManager.shared.refreshStatus()
                    case .background:
                        // 切后台后不用再挂着长连接，靠推送唤醒即可，省电
                        engine.stopRealtime()
                    default:
                        break
                    }
                }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = PushManager.shared
        return true
    }

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { @MainActor in
            PushManager.shared.handleDeviceToken(deviceToken)
        }
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // 模拟器、未带推送描述文件的自签包都会走到这里，属于预期情况
        #if DEBUG
        print("[CC] APNs 注册失败：\(error.localizedDescription)")
        #endif
    }

    /// 静默推送 / 带 content-available 的推送到达时，顺手补一次差量
    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        Task { @MainActor in
            await SyncEngine.shared.deltaSync()
            completionHandler(.newData)
        }
    }

    func application(_ application: UIApplication,
                     performFetchWithCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        Task { @MainActor in
            await SyncEngine.shared.deltaSync()
            completionHandler(.newData)
        }
    }
}
