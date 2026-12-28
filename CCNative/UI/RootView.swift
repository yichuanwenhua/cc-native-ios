import SwiftUI

@MainActor
struct RootView: View {
    @EnvironmentObject private var engine: SyncEngine
    @State private var loggedIn = CCAPI.token != nil
    @State private var showOnboarding = false

    var body: some View {
        ZStack {
            if loggedIn {
                MainTabView()
                    .transition(.opacity)
            } else {
                LoginView()
                    .transition(.opacity)
            }

            if let toast = engine.toast {
                VStack {
                    CCToast(text: toast)
                    Spacer()
                }
                .onAppear {
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 2_400_000_000)
                        await MainActor.run { engine.toast = nil }
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: loggedIn)
        .onReceive(NotificationCenter.default.publisher(for: .ccAuthChanged)) { _ in
            loggedIn = CCAPI.token != nil
            if loggedIn && !CCConfig.onboardingDone { showOnboarding = true }
        }
        .onAppear {
            loggedIn = CCAPI.token != nil
            if loggedIn && !CCConfig.onboardingDone { showOnboarding = true }
        }
        .sheet(isPresented: $showOnboarding) {
            PermissionOnboardingView()
                .interactiveDismissDisabled(false)
        }
    }
}

// MARK: - 主框架

@MainActor
struct MainTabView: View {
    @EnvironmentObject private var engine: SyncEngine
    @State private var tab: Int = 0

    var body: some View {
        TabView(selection: $tab) {
            ConversationsView()
                .tabItem { Label("消息", systemImage: tab == 0 ? "bubble.left.and.bubble.right.fill" : "bubble.left.and.bubble.right") }
                .badge(engine.unreadTotal)
                .tag(0)

            ContactsView()
                .tabItem { Label("通讯录", systemImage: tab == 1 ? "person.2.fill" : "person.2") }
                .tag(1)

            DiscoverView()
                .tabItem { Label("发现", systemImage: tab == 2 ? "safari.fill" : "safari") }
                .tag(2)

            MeView()
                .tabItem { Label("我的", systemImage: tab == 3 ? "person.crop.circle.fill" : "person.crop.circle") }
                .tag(3)
        }
        .tint(CCTheme.brand)
        .onChange(of: engine.unreadTotal) { newValue in
            PushManager.shared.updateBadge(newValue)
        }
    }
}
