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
            CCPageHeader(title: "游戏中心", onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("游戏中心")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(CC.text)
                                .tracking(-0.3)
                            Text("随手来一局，或者拉个好友开局")
                                .font(.system(size: 11))
                                .foregroundColor(CC.text3)
                        }
                        Spacer()
                        CCIconView("i-gamepad", size: 19, color: CC.green)
                            .frame(width: 34, height: 34)
                            .background(CC.green.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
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
        .sheet(item: $localMeta) { m in
            LocalGameSheet(meta: m)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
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

    private func gameCard(_ m: CCGameMeta) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                m.gradient
                CCIconView(m.icon, size: 40, color: .white)
                    .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 3)
            }
            .frame(width: 66, height: 66)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(m.name).font(.system(size: 13.5, weight: .semibold)).foregroundColor(CC.text)
                    Text(m.tag)
                        .font(.system(size: 10))
                        .foregroundColor(CC.text3)
                        .padding(.horizontal, 7).padding(.vertical, 1)
                        .background(CC.hover)
                        .clipShape(Capsule())
                }
                Text(m.desc)
                    .font(.system(size: 11))
                    .foregroundColor(CC.text3)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Button {
                        localMeta = m
                    } label: {
                        Text("人机对局")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(CC.green)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        inviteType = m.key
                    } label: {
                        Text("邀请好友")
                            .font(.system(size: 11.5))
                            .foregroundColor(CC.text2)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .overlay(Capsule().stroke(CC.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 3)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(CC.card)
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CC.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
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

    init(meta: CCGameMeta) {
        self.meta = meta
        _game = StateObject(wrappedValue: CCLocalGame(type: meta.key))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                Spacer()
                Text(meta.name).font(.system(size: 15, weight: .semibold)).foregroundColor(CC.text)
                Spacer()
                Button { game.reset() } label: {
                    Text("重新开局").font(.system(size: 13, weight: .semibold)).foregroundColor(CC.green)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 52)

            ScrollView {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        playerChip(name: "你", sub: markName(game.myMark), active: game.turn == game.myMark && !game.over, avatar: "i-user-round")
                        Text("VS").font(.system(size: 11, weight: .bold)).foregroundColor(CC.text3)
                        playerChip(name: "电脑", sub: markName(game.aiMark), active: game.turn == game.aiMark && !game.over, avatar: "i-smartphone")
                    }
                    .padding(12)
                    .background(CC.card)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Text(game.turnText)
                        .font(.system(size: 13, weight: game.over ? .semibold : .regular))
                        .foregroundColor(game.over ? (game.winner == game.myMark ? CC.green : CC.danger) : CC.text2)

                    ZStack {
                        CCBoardView(type: game.type,
                                    board: game.board,
                                    lastMove: game.lastMove,
                                    winLine: game.winLine,
                                    hints: game.legalHints()) { idx in
                            game.tap(idx)
                        }
                        if game.over {
                            resultOverlay
                        }
                    }
                    .padding(.horizontal, 4)

                    if !game.hint.isEmpty {
                        Text(game.hint)
                            .font(.system(size: 12))
                            .foregroundColor(Color(hex: 0x9A6B12))
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .frame(maxWidth: .infinity)
                            .background(Color(hex: 0xF6BF4F).opacity(0.16))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    HStack(spacing: 10) {
                        Button {
                            if !game.over { game.over = true; game.winner = game.aiMark; game.winLine = [] }
                        } label: {
                            Text("认输").font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Color(hex: 0xD4553F))
                                .frame(maxWidth: .infinity).frame(height: 42)
                                .background(CC.inputBg)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(CC.line, lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(game.over)

                        Button { game.reset() } label: {
                            Text("再来一局").font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                                .frame(maxWidth: .infinity).frame(height: 42)
                                .background(LinearGradient(colors: [Color(hex: 0x34D399), CC.green, CC.greenDark],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }
        }
        .background(CC.panel)
    }

    private var resultOverlay: some View {
        VStack(spacing: 4) {
            Text(game.winner == game.myMark ? "你赢了" : (game.winner == -1 ? "平局" : "电脑赢了"))
                .font(.system(size: 19, weight: .bold))
                .foregroundColor(game.winner == game.myMark ? CC.green : (game.winner == -1 ? Color(hex: 0xE6A33C) : CC.danger))
            Text(game.winner == game.myMark ? "走得漂亮，再来一局？" : "再试一次，稳住中盘")
                .font(.system(size: 12.5))
                .foregroundColor(CC.text3)
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .background(Color.white.opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 18, x: 0, y: 8)
        .environment(\.colorScheme, .light)
    }

    private func markName(_ mark: Int) -> String {
        switch meta.key {
        case "connect4": return mark == 1 ? "红子" : "黄子"
        default: return mark == 1 ? "黑子" : "白子"
        }
    }

    private func playerChip(name: String, sub: String, active: Bool, avatar: String) -> some View {
        HStack(spacing: 8) {
            CCIconView(avatar, size: 16, color: CC.text2)
                .frame(width: 32, height: 32)
                .background(CC.hover)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(size: 13, weight: .semibold)).foregroundColor(CC.text)
                Text(sub).font(.system(size: 11)).foregroundColor(active ? CC.greenDark : CC.text3)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(active ? CC.green.opacity(0.07) : Color.clear)
        .overlay(RoundedRectangle(cornerRadius: 13)
            .stroke(active ? CC.green.opacity(0.42) : Color.clear, lineWidth: 1))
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
    private var isMyTurn: Bool { (game.turn ?? "") == myId }
    private var meta: CCGameMeta { CCGameMeta.meta(game.type) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(meta.name) · 好友对局")
                        .font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                    Text(statusText)
                        .font(.system(size: 12)).foregroundColor(isMyTurn && !game.isOver ? CC.greenDark : CC.text3)
                }
                Spacer()
                Button { dismiss() } label: {
                    CCIconView("i-x", size: 17, color: CC.text3).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        player(game.host ?? "", role: "房主", active: (game.turn ?? "") == (game.host ?? ""))
                        Text("VS").font(.system(size: 12, weight: .bold)).foregroundColor(CC.text3)
                        player(game.guest ?? "", role: "受邀方", active: (game.turn ?? "") == (game.guest ?? ""))
                    }
                    .padding(10)
                    .background(CC.card)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    if game.isWaiting {
                        VStack(spacing: 8) {
                            ZStack {
                                meta.gradient
                                CCIconView(meta.icon, size: 34, color: .white)
                            }
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .shadow(color: .black.opacity(0.18), radius: 12, x: 0, y: 8)
                            Text("等待对方接受").font(.system(size: 16, weight: .semibold)).foregroundColor(CC.text)
                            Text(mySide == "guest"
                                 ? "你被邀请来玩\(meta.name)，点下面的按钮接受"
                                 : "邀请已发出，对方在聊天里点开这张卡片就能接")
                                .font(.system(size: 12.5)).foregroundColor(CC.text3)
                                .multilineTextAlignment(.center)
                            if mySide == "guest" {
                                Button { act("join") } label: {
                                    Text("接受挑战").font(.system(size: 14.5, weight: .semibold)).foregroundColor(.white)
                                        .frame(maxWidth: .infinity).frame(height: 44)
                                        .background(LinearGradient(colors: [Color(hex: 0x34D399), CC.green, CC.greenDark],
                                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .disabled(busy)
                            }
                        }
                        .padding(.vertical, 18)
                    } else {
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
                        .padding(.horizontal, 4)
                    }

                    if let error {
                        Text(error).font(.system(size: 12)).foregroundColor(CC.danger)
                    }

                    HStack(spacing: 10) {
                        if game.isOver {
                            Button { act("rematch") } label: {
                                Text("再来一局").font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                                    .frame(maxWidth: .infinity).frame(height: 42)
                                    .background(CC.green)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button { act("resign") } label: {
                                Text("认输").font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Color(hex: 0xD4553F))
                                    .frame(maxWidth: .infinity).frame(height: 42)
                                    .background(CC.inputBg)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(CC.line, lineWidth: 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(busy || game.isWaiting)
                        }
                        Button { dismiss() } label: {
                            Text("关闭").font(.system(size: 14, weight: .semibold)).foregroundColor(CC.text2)
                                .frame(maxWidth: .infinity).frame(height: 42)
                                .background(CC.inputBg)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(CC.line, lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }
        }
        .background(CC.panel)
        .task { await poll() }
    }

    private var statusText: String {
        if game.isWaiting { return "等待对方接受" }
        if game.isOver {
            if (game.winner ?? "") == "draw" { return "平局" }
            return ((game.winner ?? "") == mySide) ? "你赢了" : "对手赢了"
        }
        return isMyTurn ? "轮到你落子" : "等对手落子"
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
        guard game.type == "reversi", !game.isOver, isMyTurn, let board = game.board else { return [] }
        return Set(ccReversiLegal(board, myMark, cols: 8))
    }

    private var overOverlay: some View {
        VStack(spacing: 4) {
            Text((game.winner ?? "") == "draw" ? "平局" : (((game.winner ?? "") == mySide) ? "你赢了" : "对手赢了"))
                .font(.system(size: 19, weight: .bold))
                .foregroundColor((game.winner ?? "") == mySide ? CC.green : ((game.winner ?? "") == "draw" ? Color(hex: 0xE6A33C) : CC.danger))
            Text("点「再来一局」继续").font(.system(size: 12.5)).foregroundColor(CC.text3)
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .background(Color.white.opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 18, x: 0, y: 8)
        .environment(\.colorScheme, .light)
    }

    private func player(_ id: String, role: String, active: Bool) -> some View {
        let user = engine.friends.first { $0.id == id }
        let name = id == myId ? "我" : (user.map { ($0.remark?.isEmpty == false ? ($0.remark ?? "") : $0.displayName) } ?? "对手")
        return HStack(spacing: 7) {
            if let user = user {
                CCAvatar(url: user.avatarImage, name: user.displayName, size: 30)
            } else {
                CCIconView("i-user-round", size: 15, color: CC.text2)
                    .frame(width: 30, height: 30)
                    .background(CC.hover)
                    .clipShape(Circle())
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(size: 13, weight: .semibold)).foregroundColor(CC.text).lineLimit(1)
                Text(role).font(.system(size: 11)).foregroundColor(active ? CC.greenDark : CC.text3)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7).padding(.vertical, 6)
        .background(active ? CC.green.opacity(0.07) : Color.clear)
        .overlay(RoundedRectangle(cornerRadius: 13)
            .stroke(active ? CC.green.opacity(0.42) : Color.clear, lineWidth: 1))
    }

    private func move(_ idx: Int) {
        guard !busy, !game.isOver, !game.isWaiting, isMyTurn else {
            if !isMyTurn && !game.isOver { engine.toast = "等对手先走一步" }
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
                let r = try await CCAPI.shared.gameMove(game.id, body: body)
                game = r.game
                busy = false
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
                let r = try await CCAPI.shared.gameAction(game.id, action)
                game = r.game
                busy = false
            } catch {
                busy = false
                self.error = error.localizedDescription
            }
        }
    }

    private func poll() async {
        // 对方落子 / 接受 / 再来一局都会变状态，页面开着时轻量轮询
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !game.isOver || game.isWaiting else { continue }
            if let r = try? await CCAPI.shared.gameState(game.id) {
                if r.game.status != game.status || r.game.turn != game.turn
                    || (r.game.board?.count ?? 0) != (game.board?.count ?? 0)
                    || r.game.rematch != game.rematch {
                    game = r.game
                } else {
                    game = r.game
                }
            }
        }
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
