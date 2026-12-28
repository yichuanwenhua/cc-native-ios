import Foundation

/// 全局配置：服务的基址（默认线上 yccmhq.cn/cc），可在登录页「高级」里改成自己的测试服
enum CCConfig {
    static let defaultBase = "https://yccmhq.cn/cc"

    static var base: String {
        get { UserDefaults.standard.string(forKey: "cc.base") ?? defaultBase }
        set {
            var v = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if v.isEmpty { v = defaultBase }
            while v.hasSuffix("/") { v.removeLast() }
            if !v.lowercased().hasPrefix("http") { v = "https://" + v }
            UserDefaults.standard.set(v, forKey: "cc.base")
        }
    }

    /// 所有业务接口都在 <base>/api 下
    static var apiBase: String { base + "/api" }

    /// 会员漫游天数（仅用于本地展示「本机还有更早记录」的提示）
    static var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v)(\(b))"
    }

    /// APNs 环境：Debug 打包用 sandbox，Release/自签正式包用 production
    static var pushEnvironment: String {
        #if DEBUG
        return "sandbox"
        #else
        return "production"
        #endif
    }

    /// 是否已经引导过权限说明页
    static var onboardingDone: Bool {
        get { UserDefaults.standard.bool(forKey: "cc.onboarding.done") }
        set { UserDefaults.standard.set(newValue, forKey: "cc.onboarding.done") }
    }
}
