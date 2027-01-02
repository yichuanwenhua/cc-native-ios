import SwiftUI

// MARK: - 导航状态

enum CCTab: String, CaseIterable, Identifiable {
    case chat, contacts, discover, me
    var id: String { rawValue }
    var title: String {
        switch self {
        case .chat: return "消息"
        case .contacts: return "通讯录"
        case .discover: return "发现"
        case .me: return "我"
        }
    }
    var icon: String { CCIcon.tab(rawValue) }
    var iconFill: String { CCIcon.tabFilled(rawValue) }
}

enum CCDest: Hashable {
    case chat(String)
    case profile(String)
    case settings
    case vip
    case wallet
    case cards
    case nearby
    case topics
    case welfare
    case games
    case scan
    case square
    case moments
    case newFriends
    case addFriend
    case about
    case guide
    case legal(String)
    case editProfile
    case security
    case msgSearch
}

@MainActor
final class CCNav: ObservableObject {
    @Published var tab: CCTab = .chat
    @Published var dest: CCDest?
    @Published var conv: String?      // 宽屏右侧当前会话

    func push(_ d: CCDest) { dest = d }
    func back() { dest = nil }
    func select(_ convId: String) { conv = convId; dest = .chat(convId) }
}

// MARK: - 根视图

@MainActor
struct RootView: View {
    @EnvironmentObject private var engine: SyncEngine
    @StateObject private var nav = CCNav()
    @State private var loggedIn: Bool = {
        #if targetEnvironment(simulator)
        if CCSimSeed.enabled { return true }
        #endif
        return CCAPI.token != nil
    }()
    @State private var showOnboarding = false
    /// 好友送礼弹窗（网页 .gift-pop-layer）
    @State private var giftPop: CCGiftNotice?

    /// 模拟器截图专用：假 token 打接口必然 401，这类报错浮条不显示，否则压住整页内容
    private var suppressToast: Bool {
        #if targetEnvironment(simulator)
        return CCSimSeed.enabled
        #else
        return false
        #endif
    }

    init() {
        #if targetEnvironment(simulator)
        CCSimSeed.installIfNeeded()
        #endif
    }

    var body: some View {
        ZStack {
            if loggedIn {
                MainShell()
                    .environmentObject(nav)
                    .transition(.opacity)
            } else {
                LoginView()
                    .transition(.opacity)
            }

            if loggedIn {
                CallOverlayHost()
            }

            if let gift = giftPop {
                GiftPopOverlay(notice: gift) {
                    withAnimation(.easeOut(duration: 0.2)) { giftPop = nil }
                } onMain: {
                    withAnimation(.easeOut(duration: 0.2)) { giftPop = nil }
                }
                .transition(.opacity)
                .zIndex(5)
            }

            if let toast = engine.toast, !suppressToast {
                VStack {
                    CCToast(text: toast)
                    Spacer()
                }
                .onAppear {
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 2_400_000_000)
                        engine.toast = nil
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: loggedIn)
        .onReceive(NotificationCenter.default.publisher(for: .ccAuthChanged)) { _ in
            #if targetEnvironment(simulator)
            loggedIn = CCSimSeed.enabled ? true : (CCAPI.token != nil)
            #else
            loggedIn = CCAPI.token != nil
            #endif
            if loggedIn && !CCConfig.onboardingDone { showOnboarding = true }
        }
        .onAppear {
            #if targetEnvironment(simulator)
            // 截图专用二进制：无视登录态直接进主界面，否则每张截图都是登录页
            if CCSimSeed.enabled {
                loggedIn = true
                engine.boot()
                engine.reloadLocal()
                Task { await applySimRoute() }
            } else {
                loggedIn = CCAPI.token != nil
            }
            #else
            loggedIn = CCAPI.token != nil
            #endif
            if loggedIn && !CCConfig.onboardingDone { showOnboarding = true }
        }
        .sheet(isPresented: $showOnboarding) {
            PermissionOnboardingView()
        }
    }
}

#if targetEnvironment(simulator)
extension RootView {
    /// 模拟器截图：按 CC_SIM_ROUTE 直接落到指定页面
    func applySimRoute() async {
        let r = CCSimSeed.route
        guard !r.isEmpty else { return }
        try? await Task.sleep(nanoseconds: 500_000_000)
        engine.reloadLocal()
        if !engine.conversations.isEmpty { nav.conv = engine.conversations.first?.convId }
        switch r {
        case "chat":
            nav.tab = .chat
            nav.select("d:u101:u102")
        case "contacts": nav.tab = .contacts
        case "discover": nav.tab = .discover
        case "me": nav.tab = .me
        case "settings": nav.push(.settings)
        case "guide": nav.push(.guide)
        case "about": nav.push(.about)
        case "vip": nav.push(.vip)
        case "wallet": nav.push(.wallet)
        case "cards": nav.push(.cards)
        case "profile": nav.push(.profile("u103"))
        case "moments", "compose": nav.push(.moments)
        case "topics": nav.push(.topics)
        case "nearby": nav.push(.nearby)
        case "welfare": nav.push(.welfare)
        case "localgame":
            nav.push(.games)
        case "gift":
            nav.push(.cards)
            try? await Task.sleep(nanoseconds: 400_000_000)
            let from = CCSimDemo.user("u103")
            giftPop = CCGiftNotice(fromName: from?.displayName ?? "陈亦然",
                                   fromAvatarTint: from?.avatar ?? 6,
                                   fromAvatarImage: from?.avatarImage,
                                   days: 30,
                                   note: "生日月，给你续上这张卡")
        case "games": nav.push(.games)
        case "scan": nav.push(.scan)
        case "square": nav.push(.square)
        case "edit": nav.push(.editProfile)
        case "newfriends": nav.push(.newFriends)
        case "addfriend": nav.push(.addFriend)
        case "search": nav.push(.msgSearch)
        case "listsearch": nav.tab = .chat
        case "group": nav.select("g:g200")
        case "packet":
            nav.tab = .chat
            nav.select("g:g200")
        case "transfer":
            nav.tab = .chat
            nav.select("d:u101:u102")
        case "packetdetail":
            nav.tab = .chat
            nav.select("g:g200")
        case "transferdetail":
            nav.tab = .chat
            nav.select("d:u101:u102")
        case "dark":
            nav.tab = .chat
        case "darksettings":
            nav.tab = .me
            nav.push(.settings)
        case "game":
            nav.tab = .chat
            nav.select("d:u101:u102")
        case "chatinfo":
            nav.tab = .chat
            nav.select("d:u101:u102")
        case "grouppanel", "groupmenu":
            nav.tab = .chat
            nav.select("g:g200")
        default: nav.tab = .chat
        }
    }
}
#endif

// MARK: - 主框架：宽屏三栏 / 手机单栏

@MainActor
struct MainShell: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 900
            Group {
                if wide {
                    HStack(spacing: 0) {
                        RailColumn()
                        Rectangle().fill(CC.line).frame(width: 0.5)
                        listColumn.frame(width: CC.sideW)
                        Rectangle().fill(CC.line).frame(width: 0.5)
                        detailPane
                    }
                } else {
                    ZStack {
                        VStack(spacing: 0) {
                            listColumn
                            BottomBar()
                        }
                        if nav.dest != nil {
                            destView
                                .transition(.asymmetric(
                                    insertion: .move(edge: .trailing),
                                    removal: .move(edge: .trailing)))
                        }
                    }
                }
            }
            .background(CC.bg)
            .onChange(of: engine.unreadTotal) { v in PushManager.shared.updateBadge(v) }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    @ViewBuilder private var listColumn: some View {
        switch nav.tab {
        case .chat: SessionListView()
        case .contacts: ContactsView()
        case .discover: DiscoverView()
        case .me: MeView()
        }
    }

    @ViewBuilder private var detailPane: some View {
        if let d = nav.dest {
            let _ = d
            destView
        } else if let c = nav.conv {
            ChatView(convId: c, onBack: { nav.conv = nil })
        } else {
            CCEmptyView(icon: "bubble.left.and.bubble.right", text: "选一个会话开始聊天")
                .background(CC.chatBg)
        }
    }

    @ViewBuilder private var destView: some View {
        switch nav.dest {
        case .chat(let convId):
            ChatView(convId: convId, onBack: { nav.back() })
        case .profile(let userId):
            ProfilePage(userId: userId, onBack: { nav.back() })
        case .settings:
            SettingsPage(onBack: { nav.back() })
        case .vip:
            VipCenterPage(onBack: { nav.back() })
        case .wallet:
            WalletPage(onBack: { nav.back() })
        case .cards:
            CardsPage(onBack: { nav.back() })
        case .nearby:
            NearbyPage(onBack: { nav.back() })
        case .topics:
            TopicsPage(onBack: { nav.back() })
        case .welfare:
            WelfarePage(onBack: { nav.back() })
        case .games:
            GamesCenterPage(onBack: { nav.back() })
        case .scan:
            ScanPage(onBack: { nav.back() })
        case .square:
            SquarePage(onBack: { nav.back() })
        case .moments:
            MomentsPage(onBack: { nav.back() })
        case .newFriends:
            NewFriendsPage(onBack: { nav.back() })
        case .addFriend:
            AddFriendPage(onBack: { nav.back() })
        case .about:
            AboutPage(onBack: { nav.back() })
        case .guide:
            GuidePage(onBack: { nav.back() })
        case .legal(let kind):
            LegalPage(kind: kind, onBack: { nav.back() })
        case .editProfile:
            EditProfilePage(onBack: { nav.back() })
        case .security:
            SecurityPage(onBack: { nav.back() })
        case .msgSearch:
            SearchMessagesPage(onBack: { nav.back() })
        case .none:
            EmptyView()
        }
    }
}

// MARK: - 左侧竖栏（宽屏）

@MainActor
private struct RailColumn: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav

    var body: some View {
        VStack(spacing: 6) {
            Button {
                nav.tab = .me
            } label: {
                CCAvatar(url: engine.me?.avatarImage, name: engine.me?.displayName ?? "我", size: 40, radius: 10)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 0.5))
            }
            .padding(.top, 18)
            .padding(.bottom, 10)

            ForEach(CCTab.allCases) { t in
                Button {
                    nav.tab = t
                    nav.dest = nil
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(nav.tab == t ? CC.green.opacity(0.16) : Color.clear)
                            .frame(width: 46, height: 46)
                        CCIconView(nav.tab == t ? t.iconFill : t.icon, size: 23,
                                   color: nav.tab == t ? CC.green : CC.railFg)
                        if t == .chat && engine.unreadTotal > 0 {
                            CCBadge(count: engine.unreadTotal)
                                .offset(x: 14, y: -14)
                        }
                    }
                    .frame(width: 46, height: 46)
                }
                .buttonStyle(.plain)
            }

            Spacer()

            Button {
                let next: CCThemeMode
                switch CCThemeStore.mode {
                case .auto: next = .light
                case .light: next = .dark
                case .dark: next = .auto
                }
                CCThemeStore.mode = next
            } label: {
                CCIconView("i-moon", size: 19)
                    .foregroundColor(CC.railFg)
                    .frame(width: 42, height: 42)
            }
            .padding(.bottom, 16)
        }
        .frame(width: CC.railW)
        .background(CC.railBg.ignoresSafeArea())
    }
}

// MARK: - 底部导航（手机）

@MainActor
private struct BottomBar: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav

    var body: some View {
        HStack(spacing: 0) {
            ForEach(CCTab.allCases) { t in
                Button {
                    nav.tab = t
                } label: {
                    VStack(spacing: 3) {
                        ZStack {
                            CCIconView(nav.tab == t ? t.iconFill : t.icon, size: 22)
                                .foregroundColor(nav.tab == t ? CC.green : CC.text3)
                            if t == .chat && engine.unreadTotal > 0 {
                                CCBadge(count: engine.unreadTotal).offset(x: 13, y: -9)
                            }
                        }
                        Text(t.title)
                            .font(.system(size: 10.5))
                            .foregroundColor(nav.tab == t ? CC.green : CC.text3)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                }
            }
        }
        .padding(.bottom, 2)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .top)
    }
}
