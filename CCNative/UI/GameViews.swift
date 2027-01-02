import SwiftUI

// MARK: - 游戏中心（与网页版 gc2 卡片一致）

@MainActor
struct GamesCenterPage: View {
    @EnvironmentObject private var engine: SyncEngine
    var onBack: () -> Void

    @State private var localMeta: CCGameMeta?
    @State private var inviteType: String?
    @State private var serverGame: CCGameState?

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "小游戏", onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("游戏中心")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(CC.text)
                                .tracking(-0.5)
                            Text("随手来一局，或者拉个好友开局")
                                .font(.system(size: 12))
                                .foregroundColor(CC.text3)
                                .padding(.top, 1)
                        }
                        Spacer()
                        CCIconView("i-gamepad", size: 22, color: CC.green)
                            .frame(width: 44, height: 44)
                            .background(CC.green.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .padding(.horizontal, 2)

                    ForEach(CCGameMeta.all) { m in
                        gameCard(m)
                    }

                    Text("人机对局不上传战绩，随开随玩 · 好友对局在聊天里进行")
                        .font(.system(size: 11))
                        .foregroundColor(CC.text3)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
        }
        .background(CC.bg)
        .onAppear {
            #if targetEnvironment(simulator)
            if CCSimSeed.sheet == "localgame" { localMeta = CCGameMeta.meta("gomoku") }
            #endif
        }
        .fullScreenCover(item: $localMeta) { m in
            LocalGameSheet(meta: m)
        }
        .sheet(item: Binding(get: { inviteType.map { CCGameMeta.meta($0) } },
                             set: { inviteType = $0?.key })) { m in
            InviteGameSheet(meta: m) { game in
                inviteType = nil
                serverGame = game
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: Binding(get: { serverGame.map { IdentifiedGame(game: $0) } },
                             set: { serverGame = $0?.game })) { wrap in
            ServerGameSheet(convId: wrap.game.convId ?? "", initial: wrap.game)
        }
    }

    // MARK: .gc2-card：86 方形封面 + 名字/标签/说明 + 人机对局·邀请好友

    private func gameCard(_ m: CCGameMeta) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                m.gradient
                // 封面右上角的白色高光（网页 ::after 的 135deg 白 20%）
                LinearGradient(colors: [Color.white.opacity(0.2), .clear],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                CCIconView(m.icon, size: 40, color: .white)
                    .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 3)
            }
            .frame(width: 86, height: 86)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(m.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(CC.text)
                        .tracking(-0.2)
                    Text(m.tag)
                        .font(.system(size: 10))
                        .foregroundColor(CC.text3)
                        .padding(.horizontal, 7).padding(.vertical, 1)
                        .background(CC.hover)
                        .clipShape(Capsule())
                }
                Text(m.desc)
                    .font(.system(size: 11.5))
                    .lineSpacing(2)
                    .foregroundColor(CC.text3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button { localMeta = m } label: {
                        Text("人机对局")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 13)
                            .frame(height: 30)
                            .background(CC.green)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button { inviteType = m.key } label: {
                        Text("邀请好友")
                            .font(.system(size: 12.5))
                            .foregroundColor(CC.text2)
                            .padding(.horizontal, 13)
                            .frame(height: 30)
                            .overlay(Capsule().stroke(CC.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 3)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(CC.card)
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(CC.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct IdentifiedGame: Identifiable {
    let game: CCGameState
    var id: String { game.id }
}

// MARK: - 人机对局

@MainActor
struct LocalGameSheet: View {
    let meta: CCGameMeta
    @Environment(\.dismiss) private var dismiss
    @StateObject private var game: CCLocalGame
    @ObservedObject private var sync = SyncEngine.shared

    init(meta: CCGameMeta) {
        self.meta = meta
        _game = StateObject(wrappedValue: CCLocalGame(type: meta.key))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                top
                playersCard
                Text(stateText)
                    .font(.system(size: 13))
                    .foregroundColor(stateTone)
                    .frame(maxWidth: .infinity)

                ZStack {
                    CCBoardView(type: game.type,
                                board: game.board,
                                lastMove: game.lastMove,
                                winLine: game.winLine,
                                hints: game.legalHints()) { idx in
                        game.tap(idx)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: Color(hexInt: 0x1E283C).opacity(0.28), radius: 14, x: 0, y: 8)

                    if game.over { resultOverlay }
                }
                .padding(.vertical, 2)

                if !game.hint.isEmpty {
                    Text(game.hint)
                        .font(.system(size: 12))
                        .foregroundColor(Color(hexInt: 0x9A6B12))
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .background(Color(hexInt: 0xF6BF4F).opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                HStack(spacing: 8) {
                    lgButton(game.aiFirst ? "我要先走" : "让电脑先走", primary: false) { game.swapSide() }
                    lgButton(game.over ? "再来一局" : "重新开局", primary: true) { game.reset() }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 26)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(CC.bg)
        .task {
            #if targetEnvironment(simulator)
            if CCSimSeed.sheet == "localgame" { game.seedDemo() }
            #endif
        }
    }

    // MARK: .lg-top：‹ 换一款 + 标题 + 重开

    private var top: some View {
        HStack(spacing: 8) {
            Button { dismiss() } label: {
                HStack(spacing: 2) {
                    CCIconView("i-chevron-left", size: 15, color: CC.text2)
                    Text("换一款").font(.system(size: 13)).foregroundColor(CC.text2)
                }
                .padding(.horizontal, 6).padding(.vertical, 5)
            }
            .buttonStyle(.plain)

            Text("\(meta.name) · 人机练习")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(CC.text)
                .frame(maxWidth: .infinity)

            Button { game.reset() } label: {
                Text("重开").font(.system(size: 13, weight: .semibold)).foregroundColor(CC.green)
                    .padding(.horizontal, 6).padding(.vertical, 5)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: .lg-players：白卡 16 圆角，右侧「电脑」反排右对齐，当前手不透明、对手 55%

    private var playersCard: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                // .lg-pl 用的是 avatarHtml(state.me,'sm')：34 / 圆 8 / 自己的头像色号
                CCAvatar(url: sync.me?.avatarImage,
                         name: sync.me?.displayName ?? "我",
                         size: 34,
                         radius: 8,
                         tint: sync.me?.avatar)
                VStack(alignment: .leading, spacing: 1) {
                    Text("你").font(.system(size: 13.5)).foregroundColor(CC.text).lineLimit(1)
                    Text(markLabel(game.myMark)).font(.system(size: 11.5)).foregroundColor(CC.text3)
                }
                Spacer(minLength: 0)
            }
            .opacity(turnIsMine ? 1 : 0.55)

            Text("VS").font(.system(size: 11, weight: .bold)).foregroundColor(CC.text3).tracking(0.5)

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 1) {
                    Text("电脑").font(.system(size: 13.5)).foregroundColor(CC.text).lineLimit(1)
                    Text(markLabel(game.aiMark)).font(.system(size: 11.5)).foregroundColor(CC.text3)
                }
                CCIconView(meta.icon, size: 17, color: CC.text2)
                    .frame(width: 32, height: 32)
                    .background(CC.hover)
                    .clipShape(Circle())
            }
            .opacity(turnIsAi ? 1 : 0.55)
        }
        .padding(12)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var turnIsMine: Bool { !game.over && game.turn == game.myMark }
    private var turnIsAi: Bool { !game.over && game.turn == game.aiMark }

    private func markLabel(_ mark: Int) -> String {
        let base: String
        switch game.type {
        case "connect4": base = mark == 1 ? "红" : "黄"
        default: base = mark == 1 ? "黑" : "白"
        }
        if game.type == "reversi" {
            let n = mark == game.myMark ? game.counts.mine : game.counts.theirs
            return "\(base) · \(n) 子"
        }
        return base
    }

    private var stateText: String {
        if game.over {
            if game.winner == -1 {
                return game.type == "reversi"
                    ? "和棋 · \(game.counts.mine) : \(game.counts.theirs)"
                    : "这一局平了"
            }
            return game.winner == game.myMark ? "这局你赢了" : "这局电脑赢了"
        }
        if game.turn == game.myMark {
            return game.type == "connect4" ? "轮到你 · 点一列放棋子" : "轮到你落子"
        }
        return game.thinking ? "电脑正在想…" : "电脑落子中"
    }

    private var stateTone: Color {
        if game.over {
            if game.winner == game.myMark { return CC.green }
            if game.winner == -1 { return CC.text2 }
            return CC.danger
        }
        return CC.text2
    }

    private var resultSub: String {
        if game.winner == -1 {
            if game.type == "reversi" { return "双方子数相同" }
            return "棋盘下满了"
        }
        if game.winner == game.myMark {
            switch game.type {
            case "gomoku": return "五子连珠"
            case "connect4": return "四子连线"
            default: return "子数 \(game.counts.mine) : \(game.counts.theirs)"
            }
        }
        if game.type == "reversi" { return "子数 \(game.counts.mine) : \(game.counts.theirs)" }
        return "再试试换个开局"
    }

    private var resultOverlay: some View {
        ZStack {
            Color(hexInt: 0x121820).opacity(0.32)
            VStack(spacing: 4) {
                Text(game.winner == game.myMark ? "你赢了" : (game.winner == -1 ? "平局" : "你输了"))
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(game.winner == game.myMark ? CC.green
                                     : (game.winner == -1 ? CC.text : CC.danger))
                Text(resultSub).font(.system(size: 12.5)).foregroundColor(CC.text3)
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
            .background(Color.white.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.28), radius: 20, x: 0, y: 10)
            .environment(\.colorScheme, .light)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func lgButton(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(primary ? .white : CC.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(primary ? CC.green : CC.card)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 邀请好友（从游戏中心）

@MainActor
struct InviteGameSheet: View {
    @EnvironmentObject private var engine: SyncEngine
    @Environment(\.dismiss) private var dismiss
    let meta: CCGameMeta
    var onStarted: (CCGameState) -> Void

    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("邀请好友玩\(meta.name)")
                        .font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                    Text("对局邀请会出现在聊天里，对方点一下才开始")
                        .font(.system(size: 11.5)).foregroundColor(CC.text3)
                }
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 10)

            ScrollView {
                VStack(spacing: 2) {
                    if engine.friends.isEmpty {
                        Text("还没有好友，先去通讯录加一个")
                            .font(.system(size: 13)).foregroundColor(CC.text3).padding(.top, 40)
                    }
                    ForEach(Array(engine.friends.prefix(40))) { f in
                        Button {
                            invite(f)
                        } label: {
                            HStack(spacing: 10) {
                                CCAvatar(url: f.avatarImage, name: f.displayName, size: 36)
                                Text(f.remark?.isEmpty == false ? (f.remark ?? "") : f.displayName)
                                    .font(.system(size: 14.5)).foregroundColor(CC.text)
                                Spacer()
                                Text("邀请").font(.system(size: 12, weight: .semibold)).foregroundColor(CC.greenDark)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let error {
                    Text(error).font(.system(size: 12)).foregroundColor(CC.danger).padding(.top, 8)
                }
            }
        }
        .background(CC.panel)
        .overlay { if busy { ProgressView().scaleEffect(1.1) } }
    }

    private func invite(_ f: CCUser) {
        guard !busy else { return }
        busy = true
        error = nil
        let convId = engine.convId(with: f)
        Task {
            do {
                let r = try await CCAPI.shared.createGame(convId: convId, type: meta.key)
                busy = false
                dismiss()
                onStarted(r.game)
            } catch {
                busy = false
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - 聊天里开局：选一款

@MainActor
struct GamePickerSheet: View {
    @EnvironmentObject private var engine: SyncEngine
    @Environment(\.dismiss) private var dismiss
    let convId: String
    var onStarted: (CCGameState) -> Void

    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("小游戏").font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                    Text("选一款，邀请好友一起玩").font(.system(size: 11.5)).foregroundColor(CC.text3)
                }
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 12)

            VStack(spacing: 10) {
                ForEach(CCGameMeta.all) { m in
                    Button {
                        start(m)
                    } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                m.gradient
                                CCIconView(m.icon, size: 24, color: .white)
                            }
                            .frame(width: 46, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.name).font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
                                Text(m.desc).font(.system(size: 12)).foregroundColor(CC.text3).lineLimit(1)
                            }
                            Spacer()
                            Text("开局").font(.system(size: 12.5, weight: .semibold)).foregroundColor(CC.greenDark)
                                .padding(.horizontal, 11).padding(.vertical, 6)
                                .background(CC.green.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .padding(11)
                        .background(CC.card)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(CC.line, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                if let error {
                    Text(error).font(.system(size: 12)).foregroundColor(CC.danger)
                }
                Text("邀请会作为一张对战卡片发到会话里")
                    .font(.system(size: 11)).foregroundColor(CC.text3).padding(.top, 2)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
        }
        .background(CC.panel)
    }

    private func start(_ m: CCGameMeta) {
        guard !busy else { return }
        busy = true
        error = nil
        Task {
            do {
                let r = try await CCAPI.shared.createGame(convId: convId, type: m.key)
                if let msg = r.message { engine.acceptSent(msg, convId: convId) }
                busy = false
                dismiss()
                onStarted(r.game)
            } catch {
                busy = false
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - 好友对局面板（走服务端 /games）

@MainActor
struct ServerGameSheet: View {
    @EnvironmentObject private var engine: SyncEngine
    @Environment(\.dismiss) private var dismiss
    let convId: String
    @State private var game: CCGameState
    @State private var busy = false
    @State private var error: String?

    init(convId: String, initial: CCGameState) {
        self.convId = convId
        _game = State(initialValue: initial)
    }

    private var myId: String { engine.myId }
    private var myMark: Int { (game.host ?? "") == myId ? 1 : 2 }
    private var mySide: String { myMark == 1 ? "host" : "guest" }
    private var isMyTurn: Bool { (game.status ?? "") == "playing" && (game.turn ?? "") == myId }
    private var meta: CCGameMeta { CCGameMeta.meta(game.type) }
    private var labels: [Int: String] {
        switch game.type {
        case "connect4": return [1: "红", 2: "黄"]
        default: return [1: "黑", 2: "白"]
        }
    }
    private var peerId: String { myMark == 1 ? (game.guest ?? "") : (game.host ?? "") }

    var body: some View {
        VStack(spacing: 0) {
            head
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                    players
                    if game.isWaiting {
                        waitingBlock
                    } else {
                        board
                    }
                    if !passTip.isEmpty {
                        Text(passTip)
                            .font(.system(size: 12)).foregroundColor(CC.text3)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 10)
                    }
                    if let error {
                        Text(error).font(.system(size: 12)).foregroundColor(CC.danger)
                            .frame(maxWidth: .infinity).padding(.top, 8)
                    }
                    }
                    .frame(minHeight: geo.size.height - 32, alignment: .top)
                    .padding(.horizontal, 18)
                    .padding(.top, 16)
                    .padding(.bottom, 16)
                }
            }
            foot
        }
        .background(CC.panel)
        // 网页版小游戏卡片是「贴着内容」的浮卡（#glCard），这里按内容高度给 detent
        .presentationDetents([.height(cardHeight)])
        .presentationDragIndicator(.hidden)
        .task { await poll() }
    }

    /// 头部 62 + 玩家行 74 + 棋盘(屏宽-36) + 底部 78 的贴内容高度
    private var cardHeight: CGFloat {
        let width = UIScreen.main.bounds.width
        let boardSide = width - 36
        let base: CGFloat = game.isWaiting ? 300 : (62 + 74 + boardSide + 78)
        return min(base, UIScreen.main.bounds.height * 0.9)
    }

    // MARK: #glHead：返回 + 标题/状态 + 关闭，顶部绿渐变、底部分隔线

    private var head: some View {
        HStack(spacing: 8) {
            Button { dismiss() } label: {
                CCIconView("i-chevron-left", size: 18, color: CC.text2)
                    .frame(width: 30, height: 30)
                    .background(CC.hover)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text(meta.name).font(.system(size: 15.5, weight: .semibold)).foregroundColor(CC.text)
                Text(stateText)
                    .font(.system(size: 12))
                    .foregroundColor(isMyTurn ? CC.greenDark : CC.text3)
            }
            Spacer(minLength: 0)
            Button { dismiss() } label: {
                CCIconView("i-x", size: 18, color: CC.text2)
                    .frame(width: 30, height: 30)
                    .background(CC.hover)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .background(
            LinearGradient(colors: [CC.green.opacity(0.07), .clear], startPoint: .top, endPoint: .bottom)
        )
        .overlay(alignment: .bottom) { Rectangle().fill(CC.line).frame(height: 0.5) }
    }

    private var stateText: String {
        if game.isWaiting { return (game.host ?? "") == myId ? "等待对方接受邀请" : "对方邀请你对战" }
        if game.isOver {
            if (game.winner ?? "") == "draw" { return "对局结束 · 平局" }
            return ((game.winner ?? "") == mySide) ? "对局结束 · 你赢了" : "对局结束 · 你输了"
        }
        if isMyTurn {
            return game.type == "connect4" ? "选一列，把棋子放下去" : "轮到你落子"
        }
        return "等待对方落子"
    }

    // MARK: .gm-players

    private var players: some View {
        HStack(spacing: 10) {
            playerChip(name: "你", id: myId, mark: myMark, active: isMyTurn)
            Text("VS").font(.system(size: 12, weight: .bold)).foregroundColor(CC.text3).tracking(0.5)
            playerChip(name: peerName, id: peerId, mark: myMark == 1 ? 2 : 1,
                       active: (game.status ?? "") == "playing" && !isMyTurn)
        }
        .padding(.bottom, 12)
    }

    private var peerName: String {
        if let u = engine.friends.first(where: { $0.id == peerId }) {
            return (u.remark?.isEmpty == false) ? (u.remark ?? "") : u.displayName
        }
        return "对手"
    }

    private func playerChip(name: String, id: String, mark: Int, active: Bool) -> some View {
        let count = game.counts?[String(mark)]
        let tag = (labels[mark] ?? "") + (count != nil ? " \(count!)" : "")
        let user = engine.friends.first { $0.id == id }
        return HStack(spacing: 9) {
            CCAvatar(url: user?.avatarImage, name: user?.displayName ?? name, size: 30, tint: user?.avatar)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(size: 13.5, weight: .semibold)).foregroundColor(CC.text).lineLimit(1)
                Text(tag).font(.system(size: 11.5)).foregroundColor(active ? CC.greenDark : CC.text3)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7).padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(active ? CC.green.opacity(0.07) : Color.clear)
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous)
            .stroke(active ? CC.green.opacity(0.42) : Color.clear, lineWidth: 1))
    }

    private var passTip: String {
        guard let p = game.passed, !p.isEmpty else { return "" }
        return p == mySide ? "你这边没有可下的位置，对方继续走" : "对方无处可下，跳过一手，你继续"
    }

    // MARK: 等待接受

    private var waitingBlock: some View {
        VStack(spacing: 10) {
            ZStack {
                meta.gradient
                CCIconView(meta.icon, size: 34, color: .white)
            }
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 12, x: 0, y: 8)

            Text(mySide == "guest" ? "对方邀请你对战" : "邀请已发出")
                .font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
            Text(mySide == "guest"
                 ? "点下面的按钮接受，马上开局"
                 : "邀请卡片已经发到聊天里，对方点一下就能开局")
                .font(.system(size: 12.5)).foregroundColor(CC.text3)
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                CCAvatar(url: engine.me?.avatarImage, name: engine.me?.displayName ?? "我", size: 34, tint: engine.me?.avatar)
                Text("VS").font(.system(size: 11, weight: .bold)).foregroundColor(CC.text3)
                CCAvatar(url: engine.friends.first { $0.id == peerId }?.avatarImage,
                         name: peerName, size: 34,
                         tint: engine.friends.first { $0.id == peerId }?.avatar)
            }
            .padding(.top, 4)

            if mySide == "guest" {
                Button { act("join") } label: {
                    Text("接受挑战").font(.system(size: 14.5, weight: .semibold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .background(LinearGradient(colors: [Color(hex: 0x34D399), CC.green, CC.greenDark],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(color: CC.green.opacity(0.26), radius: 9, x: 0, y: 6)
                }
                .buttonStyle(.plain)
                .disabled(busy)
                .padding(.top, 6)
            }
        }
        .padding(.vertical, 22)
    }

    // MARK: 棋盘 + 结果浮层

    private var board: some View {
        ZStack {
            CCBoardView(type: game.type,
                        board: game.board ?? [],
                        lastMove: lastMoveIndex,
                        winLine: game.winLine ?? [],
                        hints: reversiHints) { idx in
                move(idx)
            }
            if game.isOver { overOverlay }
        }
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .shadow(color: Color(hexInt: 0x604214).opacity(0.2), radius: 13, x: 0, y: 10)
    }

    private var resultSub: String {
        guard game.isOver else { return "" }
        if let r = game.resigned, !r.isEmpty {
            return r == mySide ? "你认输了这一局" : "对方认输"
        }
        if (game.winner ?? "") == "draw" {
            switch game.type {
            case "gomoku": return "棋盘已满，握手言和"
            case "connect4": return "棋盘下满了，平局"
            default: return "双方子数相同"
            }
        }
        if game.type == "reversi" {
            let a = game.counts?[String(myMark)] ?? 0
            let b = game.counts?[String(myMark == 1 ? 2 : 1)] ?? 0
            return "子数 \(a) : \(b)"
        }
        return game.type == "gomoku" ? "五子连珠" : "四子连线"
    }

    private var overOverlay: some View {
        let win = (game.winner ?? "") == mySide
        let draw = (game.winner ?? "") == "draw"
        return ZStack {
            RadialGradient(colors: [Color(hexInt: 0x08160F).opacity(0.30),
                                    Color(hexInt: 0x08160F).opacity(0.10),
                                    Color(hexInt: 0x08160F).opacity(0)],
                           center: .center, startRadius: 20, endRadius: 300)
            VStack(spacing: 5) {
                Text(draw ? "平局" : (win ? "你赢了" : "你输了"))
                    .font(.system(size: 21, weight: .bold)).tracking(1)
                    .foregroundColor(draw ? Color(hexInt: 0xA6781F) : (win ? Color(hexInt: 0x14824F) : Color(hexInt: 0xC65442)))
                Text(resultSub).font(.system(size: 12.5)).foregroundColor(Color(hexInt: 0x4C6157))
            }
            .padding(.horizontal, 22).padding(.top, 14).padding(.bottom, 15)
            .frame(minWidth: 176)
            .background(Color.white.opacity(0.97))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .shadow(color: Color(hexInt: 0x0A281A).opacity(0.3), radius: 17, x: 0, y: 14)
            .environment(\.colorScheme, .light)
        }
    }

    // MARK: #glFoot：上边框 + 两个按钮

    private var foot: some View {
        HStack(spacing: 10) {
            if game.isOver {
                glButton("退出", primary: false) { dismiss() }
                glButton("再来一局", primary: true) { act("rematch") }
            } else {
                glButton("认输", primary: false, danger: !game.isWaiting) { act("resign") }
                    .disabled(busy || game.isWaiting)
                    .opacity(game.isWaiting ? 0.45 : 1)
                glButton(game.isWaiting ? "先去聊聊" : "先不玩了", primary: false) { dismiss() }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .overlay(alignment: .top) { Rectangle().fill(CC.line).frame(height: 0.5) }
        .background(CC.panel)
    }

    private func glButton(_ title: String, primary: Bool, danger: Bool = false,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundColor(primary ? .white : (danger ? Color(hexInt: 0xD4553F) : CC.text2))
                .frame(maxWidth: .infinity).frame(height: 42)
                .background(
                    Group {
                        if primary {
                            LinearGradient(colors: [Color(hexInt: 0x34D399), CC.green, CC.greenDark],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                        } else {
                            CC.inputBg
                        }
                    }
                )
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(primary ? Color.clear : CC.line, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: primary ? CC.green.opacity(0.26) : .clear, radius: 9, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }

    private var lastMoveIndex: Int? {
        guard let m = game.lastMove else { return nil }
        switch game.type {
        case "connect4":
            if let c = m.col, let r = m.row { return r * 7 + c }
            return nil
        case "reversi":
            if let x = m.x, let y = m.y { return y * 8 + x }
            return nil
        default:
            if let x = m.x, let y = m.y { return y * 15 + x }
            return nil
        }
    }

    private var reversiHints: Set<Int> {
        guard game.type == "reversi", !game.isOver, isMyTurn, let b = game.board else { return [] }
        return Set(ccReversiLegal(b, myMark, cols: 8))
    }

    private func move(_ idx: Int) {
        guard !busy, !game.isOver, !game.isWaiting, isMyTurn else {
            if !isMyTurn && !game.isOver && !game.isWaiting { engine.toast = "等对手先走一步" }
            return
        }
        var body: [String: Any] = [:]
        switch game.type {
        case "connect4":
            body["col"] = idx % 7
        case "reversi":
            body["x"] = idx % 8
            body["y"] = idx / 8
        default:
            body["x"] = idx % 15
            body["y"] = idx / 15
        }
        busy = true
        Task {
            do {
                #if targetEnvironment(simulator)
                busy = false
                #else
                let r = try await CCAPI.shared.gameMove(game.id, body: body)
                game = r.game
                busy = false
                #endif
            } catch {
                busy = false
                self.error = error.localizedDescription
            }
        }
    }

    private func act(_ action: String) {
        guard !busy else { return }
        busy = true
        error = nil
        Task {
            do {
                #if targetEnvironment(simulator)
                busy = false
                #else
                let r = try await CCAPI.shared.gameAction(game.id, action)
                game = r.game
                busy = false
                #endif
            } catch {
                busy = false
                self.error = error.localizedDescription
            }
        }
    }

    private func poll() async {
        #if targetEnvironment(simulator)
        return
        #else
        // 对方落子 / 接受 / 再来一局都会变状态，页面开着时轻量轮询
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !game.isOver || game.isWaiting else { continue }
            if let r = try? await CCAPI.shared.gameState(game.id) {
                game = r.game
            }
        }
        #endif
    }
}

/// 黑白棋可落子位置（服务端同规则）
func ccReversiLegal(_ b: [Int], _ mark: Int, cols: Int) -> [Int] {
    let rows = b.count / max(cols, 1)
    let opp = mark == 1 ? 2 : 1
    var out: [Int] = []
    for i in 0..<b.count where b[i] == 0 {
        let x = i % cols, y = i / cols
        var ok = false
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)] {
            var cx = x + dx, cy = y + dy
            var found = false
            while cx >= 0 && cx < cols && cy >= 0 && cy < rows && b[cy * cols + cx] == opp {
                found = true; cx += dx; cy += dy
            }
            if found, cx >= 0, cx < cols, cy >= 0, cy < rows, b[cy * cols + cx] == mark { ok = true; break }
        }
        if ok { out.append(i) }
    }
    return out
}
