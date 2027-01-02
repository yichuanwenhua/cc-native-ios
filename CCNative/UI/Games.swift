import SwiftUI
import Combine

// MARK: - 游戏元数据（与网页版 GAME_META 一致）

struct CCGameMeta: Identifiable {
    let key: String
    let name: String
    let tag: String
    let desc: String
    let icon: String
    let tone: Int
    var id: String { key }

    static let all: [CCGameMeta] = [
        .init(key: "gomoku", name: "五子棋", tag: "经典棋类", desc: "15×15 棋盘，先连成五子获胜",
              icon: "i-gomoku", tone: 0),
        .init(key: "connect4", name: "四子棋", tag: "快节奏", desc: "7×6 棋盘，四子连线获胜",
              icon: "i-connect4", tone: 1),
        .init(key: "reversi", name: "黑白棋", tag: "策略对弈", desc: "8×8 棋盘，夹住对方就能翻子",
              icon: "i-reversi", tone: 2),
    ]
    static func meta(_ key: String) -> CCGameMeta {
        all.first { $0.key == key } ?? all[0]
    }
    /// 网页版 .gc2-card.tone-a/b/c 的 150deg 深色封面（a 藏青、b 赭红、c 墨绿）
    var toneColors: [Color] {
        switch tone {
        case 0: return [Color(hex: 0x33447A), Color(hex: 0x1B2743)]
        case 1: return [Color(hex: 0xC2542A), Color(hex: 0x7C2C16)]
        default: return [Color(hex: 0x1F6B52), Color(hex: 0x0D3A2B)]
        }
    }
    var gradient: LinearGradient {
        LinearGradient(colors: toneColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    /// 网页版 .gm-art / .gm-wait-art 用的亮色渐变（140deg）
    var brightColors: [Color] {
        switch tone {
        case 0: return [Color(hex: 0x2FB27A), Color(hex: 0x0F8A56)]
        case 1: return [Color(hex: 0x6D7CF5), Color(hex: 0x4452CF)]
        default: return [Color(hex: 0xF5A623), Color(hex: 0xE0762B)]
        }
    }
    var brightGradient: LinearGradient {
        LinearGradient(colors: brightColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - 本地人机对局引擎（规则与服务端 / 网页版一致）

@MainActor
final class CCLocalGame: ObservableObject {
    let type: String
    @Published var board: [Int]
    @Published var turn: Int = 1
    @Published var over: Bool = false
    @Published var winner: Int = 0        // 0 无 / -1 平局 / 1 我 / 2 电脑
    @Published var winLine: [Int] = []
    @Published var lastMove: Int? = nil
    @Published var thinking: Bool = false
    @Published var hint: String = ""
    /// 网页版「让电脑先走 / 我要先走」：谁先手
    @Published var aiFirst: Bool = false

    let cols: Int
    let rows: Int
    let myMark: Int = 1
    let aiMark: Int = 2

    init(type: String) {
        self.type = type
        switch type {
        case "connect4": cols = 7; rows = 6
        case "reversi": cols = 8; rows = 8
        default: cols = 15; rows = 15
        }
        var b = [Int](repeating: 0, count: cols * rows)
        if type == "reversi" {
            b[3 * 8 + 3] = 2
            b[3 * 8 + 4] = 1
            b[4 * 8 + 3] = 1
            b[4 * 8 + 4] = 2
        }
        board = b
        if type == "reversi" { hint = "夹住对方的子就能翻面" }
    }

    /// 黑白棋双方子数（网页版 lgCounts）
    var counts: (mine: Int, theirs: Int) {
        (board.filter { $0 == myMark }.count, board.filter { $0 == aiMark }.count)
    }

    /// 模拟器截图用：摆几颗子，停在「该你走」的状态
    func seedDemo() {
        guard type == "gomoku", board.filter({ $0 != 0 }).count == 0 else { return }
        let moves: [(Int, Int)] = [(7, 7), (8, 8), (6, 8), (8, 6), (8, 7), (6, 6), (9, 7), (5, 9), (7, 9), (4, 10)]
        for (i, p) in moves.enumerated() {
            board[p.1 * 15 + p.0] = i % 2 == 0 ? 1 : 2
        }
        lastMove = 10 * 15 + 4
        turn = myMark
    }

    /// 交换先手并重开（网页版 data-action="lg-side"）
    func swapSide() {
        aiFirst.toggle()
        reset()
        if aiFirst {
            turn = aiMark
            aiTurn()
        }
    }

    func reset() {
        var b = [Int](repeating: 0, count: cols * rows)
        if type == "reversi" {
            b[3 * 8 + 3] = 2
            b[3 * 8 + 4] = 1
            b[4 * 8 + 3] = 1
            b[4 * 8 + 4] = 2
        }
        board = b
        turn = 1
        over = false
        winner = 0
        winLine = []
        lastMove = nil
        thinking = false
    }

    var turnText: String {
        if over {
            if winner == -1 { return "平局，再来一局？" }
            return winner == myMark ? "你赢了" : "电脑赢了"
        }
        return turn == myMark ? "轮到你落子" : "电脑思考中…"
    }

    // MARK: 我的落子
    func tap(_ idx: Int) {
        guard !over, turn == myMark else { return }
        if type == "connect4" {
            let col = idx % cols
            var row = -1
            for r in (0..<rows).reversed() where board[r * cols + col] == 0 {
                row = r; break
            }
            guard row >= 0 else { return }
            place(row * cols + col, col: col, row: row, mark: myMark)
            return
        }
        guard board[idx] == 0 else { return }
        if type == "reversi" {
            let flips = revFlips(board, idx, myMark, cols: cols)
            if flips.isEmpty { hint = "这一步翻不掉对方的子，换个位置"; return }
            hint = ""
            board[idx] = myMark
            flips.forEach { board[$0] = myMark }
            lastMove = idx
            turn = aiMark
            if checkReversiEnd() { return }
            aiTurn()
            return
        }
        place(idx, col: 0, row: 0, mark: myMark)
    }

    private func place(_ idx: Int, col: Int, row: Int, mark: Int) {
        board[idx] = mark
        lastMove = idx
        if type == "gomoku" {
            let line = gomokuWin(board, idx, mark)
            if !line.isEmpty {
                over = true; winner = mark; winLine = line
                return
            }
            if !board.contains(0) { over = true; winner = -1; return }
        } else if type == "connect4" {
            let line = connect4Win(board, x: col, y: row, mark: mark, cols: cols, rows: rows)
            if !line.isEmpty {
                over = true; winner = mark; winLine = line
                return
            }
            if !board.contains(0) { over = true; winner = -1; return }
        }
        turn = mark == myMark ? aiMark : myMark
        if turn == aiMark { aiTurn() } else { hint = "" }
    }

    private func aiTurn() {
        guard !over else { return }
        thinking = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 380_000_000)
            var idx = -1
            switch self.type {
            case "gomoku": idx = self.aiGomoku()
            case "connect4": idx = self.aiConnect4()
            default: idx = self.aiReversi()
            }
            self.thinking = false
            guard !self.over else { return }
            if idx < 0 {
                // 无子可下
                if self.type == "reversi" { self.turn = self.myMark } else { self.over = true; self.winner = -1 }
                return
            }
            self.aiPlay(idx)
        }
    }

    private func aiPlay(_ idx: Int) {
        switch type {
        case "connect4":
            let col = idx % cols
            var row = -1
            for r in (0..<rows).reversed() where board[r * cols + col] == 0 { row = r; break }
            guard row >= 0 else { return }
            place(row * cols + col, col: col, row: row, mark: aiMark)
        case "reversi":
            let flips = revFlips(board, idx, aiMark, cols: cols)
            board[idx] = aiMark
            flips.forEach { board[$0] = aiMark }
            lastMove = idx
            turn = myMark
            if checkReversiEnd() { return }
            if revLegal(board, myMark, cols: cols).isEmpty {
                hint = "你没有可下的位置，电脑继续"
                turn = aiMark
                aiTurn()
            }
        default:
            place(idx, col: 0, row: 0, mark: aiMark)
        }
    }

    private func checkReversiEnd() -> Bool {
        if revLegal(board, myMark, cols: cols).isEmpty && revLegal(board, aiMark, cols: cols).isEmpty {
            over = true
            let c1 = board.filter { $0 == 1 }.count
            let c2 = board.filter { $0 == 2 }.count
            winner = c1 == c2 ? -1 : (c1 > c2 ? 1 : 2)
            return true
        }
        return false
    }

    // MARK: 电脑策略
    private func aiGomoku() -> Int {
        let n = 15
        var best = -1
        var bestScore = -1
        for y in 0..<n {
            for x in 0..<n {
                let idx = y * n + x
                if board[idx] != 0 { continue }
                let attack = gomokuScore(board, x: x, y: y, mark: aiMark)
                let defend = gomokuScore(board, x: x, y: y, mark: myMark)
                let center = 7 - max(abs(x - 7), abs(y - 7))
                let score = attack * 11 + defend * 10 + center
                if score > bestScore { bestScore = score; best = idx }
            }
        }
        return best
    }

    private func gomokuScore(_ b: [Int], x: Int, y: Int, mark: Int) -> Int {
        let n = 15
        let dirs = [(1, 0), (0, 1), (1, 1), (1, -1)]
        var total = 0
        for (dx, dy) in dirs {
            var count = 1
            var open = 0
            for sign in [1, -1] {
                var cx = x + dx * sign, cy = y + dy * sign
                while cx >= 0 && cx < n && cy >= 0 && cy < n && b[cy * n + cx] == mark {
                    count += 1; cx += dx * sign; cy += dy * sign
                }
                if cx >= 0 && cx < n && cy >= 0 && cy < n && b[cy * n + cx] == 0 { open += 1 }
            }
            if count >= 5 { total += 1_000_000 }
            else if count == 4 { total += open >= 1 ? 12_000 : 3000 }
            else if count == 3 { total += open >= 2 ? 900 : 160 }
            else if count == 2 { total += open >= 2 ? 70 : 18 }
            else { total += 4 }
        }
        return total
    }

    private func aiConnect4() -> Int {
        let cols = 7, rows = 6
        // 1. 能赢就赢
        for c in 0..<cols where board[c] == 0 {
            let r = dropRow(c)
            if r < 0 { continue }
            var b = board; b[r * cols + c] = aiMark
            if !connect4Win(b, x: c, y: r, mark: aiMark, cols: cols, rows: rows).isEmpty { return c }
        }
        // 2. 挡住对手
        for c in 0..<cols where board[c] == 0 {
            let r = dropRow(c)
            if r < 0 { continue }
            var b = board; b[r * cols + c] = myMark
            if !connect4Win(b, x: c, y: r, mark: myMark, cols: cols, rows: rows).isEmpty { return c }
        }
        // 3. 中间优先 + 一格前瞻
        let order = [3, 2, 4, 1, 5, 0, 6]
        for c in order where board[c] == 0 {
            let r = dropRow(c)
            if r < 0 { continue }
            var b = board; b[r * cols + c] = aiMark
            var danger = false
            for c2 in 0..<cols where b[c2] == 0 {
                let r2 = dropRow(c2, in: b)
                if r2 < 0 { continue }
                var b2 = b; b2[r2 * cols + c2] = myMark
                if !connect4Win(b2, x: c2, y: r2, mark: myMark, cols: cols, rows: rows).isEmpty { danger = true; break }
            }
            if !danger { return c }
        }
        for c in order where board[c] == 0 { return c }
        return -1
    }

    private func dropRow(_ col: Int, in b: [Int]? = nil) -> Int {
        let arr = b ?? board
        for r in (0..<rows).reversed() where arr[r * cols + col] == 0 { return r }
        return -1
    }

    private func aiReversi() -> Int {
        let legal = revLegal(board, aiMark, cols: cols)
        if legal.isEmpty { return -1 }
        var best = legal[0]
        var bestScore = -1_000_000
        for idx in legal {
            let x = idx % cols, y = idx / cols
            let corner = (x == 0 || x == cols - 1) && (y == 0 || y == rows - 1)
            let edge = x == 0 || x == cols - 1 || y == 0 || y == rows - 1
            var score = revFlips(board, idx, aiMark, cols: cols).count * 10
            if corner { score += 120 } else if edge { score += 12 } else { score -= 14 }
            if score > bestScore { bestScore = score; best = idx }
        }
        return best
    }

    func legalHints() -> Set<Int> {
        guard type == "reversi" else { return [] }
        return Set(revLegal(board, myMark, cols: cols))
    }

    // MARK: 规则
    private func gomokuWin(_ b: [Int], _ idx: Int, _ mark: Int) -> [Int] {
        let n = 15
        let x = idx % n, y = idx / n
        for (dx, dy) in [(1, 0), (0, 1), (1, 1), (1, -1)] {
            var line = [idx]
            for sign in [1, -1] {
                var cx = x + dx * sign, cy = y + dy * sign
                while cx >= 0 && cx < n && cy >= 0 && cy < n && b[cy * n + cx] == mark {
                    line.append(cy * n + cx); cx += dx * sign; cy += dy * sign
                }
            }
            if line.count >= 5 { return line }
        }
        return []
    }

    private func connect4Win(_ b: [Int], x: Int, y: Int, mark: Int, cols: Int, rows: Int) -> [Int] {
        for (dx, dy) in [(1, 0), (0, 1), (1, 1), (1, -1)] {
            var line = [y * cols + x]
            for sign in [1, -1] {
                var cx = x + dx * sign, cy = y + dy * sign
                while cx >= 0 && cx < cols && cy >= 0 && cy < rows && b[cy * cols + cx] == mark {
                    line.append(cy * cols + cx); cx += dx * sign; cy += dy * sign
                }
            }
            if line.count >= 4 { return line }
        }
        return []
    }

    private func revFlips(_ b: [Int], _ idx: Int, _ mark: Int, cols: Int) -> [Int] {
        let rows = b.count / cols
        let x = idx % cols, y = idx / cols
        if b[idx] != 0 { return [] }
        let opp = mark == 1 ? 2 : 1
        var out: [Int] = []
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)] {
            var cx = x + dx, cy = y + dy
            var buf: [Int] = []
            while cx >= 0 && cx < cols && cy >= 0 && cy < rows && b[cy * cols + cx] == opp {
                buf.append(cy * cols + cx); cx += dx; cy += dy
            }
            if !buf.isEmpty, cx >= 0, cx < cols, cy >= 0, cy < rows, b[cy * cols + cx] == mark {
                out.append(contentsOf: buf)
            }
        }
        return out
    }

    private func revLegal(_ b: [Int], _ mark: Int, cols: Int) -> [Int] {
        var out: [Int] = []
        for i in 0..<b.count where b[i] == 0 {
            if !revFlips(b, i, mark, cols: cols).isEmpty { out.append(i) }
        }
        return out
    }
}

// MARK: - 棋盘绘制（本地对局与好友对局共用）

struct CCBoardView: View {
    let type: String
    let board: [Int]
    let lastMove: Int?
    let winLine: [Int]
    var hints: Set<Int> = []
    var onTap: ((Int) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                switch type {
                case "connect4": connect4(side)
                case "reversi": reversi(side)
                default: gomoku(side)
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { v in
                guard let idx = hitTest(v.location, side: side) else { return }
                onTap?(idx)
            })
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func hitTest(_ p: CGPoint, side: CGFloat) -> Int? {
        switch type {
        case "connect4":
            let pad = side * 0.035
            let cw = (side - pad * 2) / 7
            let col = Int(floor((p.x - pad) / cw))
            guard col >= 0, col <= 6 else { return nil }
            return col
        case "reversi":
            let pad = side * 0.045
            let cell = (side - pad * 2) / 8
            let x = Int(floor((p.x - pad) / cell))
            let y = Int(floor((p.y - pad) / cell))
            guard x >= 0, x <= 7, y >= 0, y <= 7 else { return nil }
            return y * 8 + x
        default:
            let pad = side * 0.048
            let step = (side - pad * 2) / 14
            let x = Int(((p.x - pad) / step).rounded())
            let y = Int(((p.y - pad) / step).rounded())
            guard x >= 0, x <= 14, y >= 0, y <= 14 else { return nil }
            return y * 15 + x
        }
    }

    private func gomoku(_ side: CGFloat) -> some View {
        let pad = side * 0.048
        let step = (side - pad * 2) / 14
        return ZStack {
            LinearGradient(colors: [Color(hex: 0xEFD3A2), Color(hex: 0xE2BC81)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { ctx, size in
                var path = Path()
                for i in 0..<15 {
                    let p = pad + CGFloat(i) * step
                    path.move(to: CGPoint(x: pad, y: p))
                    path.addLine(to: CGPoint(x: size.width - pad, y: p))
                    path.move(to: CGPoint(x: p, y: pad))
                    path.addLine(to: CGPoint(x: p, y: size.height - pad))
                }
                ctx.stroke(path, with: .color(Color(hex: 0x8A6A3A).opacity(0.75)), lineWidth: 0.8)
                for (sx, sy) in [(3, 3), (11, 3), (3, 11), (11, 11), (7, 7)] {
                    let c = CGPoint(x: pad + CGFloat(sx) * step, y: pad + CGFloat(sy) * step)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2.2, y: c.y - 2.2, width: 4.4, height: 4.4)),
                             with: .color(Color(hex: 0x7A5C30)))
                }
            }
            ForEach(0..<225, id: \.self) { i in
                let v = i < board.count ? board[i] : 0
                if v != 0 {
                    let x = pad + CGFloat(i % 15) * step
                    let y = pad + CGFloat(i / 15) * step
                    Circle()
                        .fill(RadialGradient(colors: v == 1
                                             ? [Color(hex: 0x555555), Color(hex: 0x0D0D0D)]
                                             : [Color.white, Color(hex: 0xD8D8D8)],
                                             center: .init(x: 0.35, y: 0.3), startRadius: 0.5, endRadius: step * 0.55))
                        .frame(width: step * 0.92, height: step * 0.92)
                        .overlay(Circle().stroke(Color.black.opacity(v == 1 ? 0.5 : 0.15), lineWidth: 0.6))
                        .overlay(winLine.contains(i) ? Circle().stroke(CC.green.opacity(0.5), lineWidth: 2) : nil)
                        .position(x: x, y: y)
                }
            }
            if let last = lastMove {
                let x = pad + CGFloat(last % 15) * step
                let y = pad + CGFloat(last / 15) * step
                let mark = last < board.count ? board[last] : 0
                // 网页版：最后一手是一颗淡绿实心小点，不是描边环
                Circle()
                    .fill(mark == 1 ? Color(hex: 0x78EBAF).opacity(0.95) : CC.green.opacity(0.95))
                    .frame(width: max(2.6, step * 0.36), height: max(2.6, step * 0.36))
                    .position(x: x, y: y)
            }
        }
    }

    private func connect4(_ side: CGFloat) -> some View {
        let pad = side * 0.035
        let cw = (side - pad * 2) / 7
        return ZStack {
            LinearGradient(colors: [Color(hex: 0x3D6FD8), Color(hex: 0x2A52A8)],
                           startPoint: .top, endPoint: .bottom)
            ForEach(0..<42, id: \.self) { i in
                let col = i % 7, row = i / 7
                let cx = pad + cw * (CGFloat(col) + 0.5)
                let cy = pad + cw * (CGFloat(row) + 0.5)
                let idx = row * 7 + col
                let v = idx < board.count ? board[idx] : 0
                ZStack {
                    Circle().fill(Color.black.opacity(0.28))
                        .frame(width: cw * 0.78, height: cw * 0.78)
                    if v != 0 {
                        Circle()
                            .fill(RadialGradient(colors: v == 1
                                                 ? [Color(hex: 0xF26B5C), Color(hex: 0xD03A2C)]
                                                 : [Color(hex: 0xFFD769), Color(hex: 0xE8A81B)],
                                                 center: .init(x: 0.35, y: 0.3), startRadius: 1, endRadius: cw * 0.5))
                            .frame(width: cw * 0.74, height: cw * 0.74)
                            .overlay(Circle().fill(Color.white.opacity(v == 1 ? 0.14 : 0.30))
                                .frame(width: cw * 0.74 * 0.84, height: cw * 0.74 * 0.84))
                            .overlay(winLine.contains(idx)
                                     ? Circle().stroke(Color.white.opacity(0.9), lineWidth: 2.5)
                                     : (lastMove == idx ? Circle().stroke(Color.white.opacity(0.55), lineWidth: 2) : nil))
                    }
                }
                .position(x: cx, y: cy)
            }
        }
    }

    private func reversi(_ side: CGFloat) -> some View {
        let pad = side * 0.045
        let cell = (side - pad * 2) / 8
        return ZStack {
            LinearGradient(colors: [Color(hex: 0x2AA277), Color(hex: 0x1C8A63), Color(hex: 0x126B4B)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { ctx, size in
                var path = Path()
                for i in 0...8 {
                    let p = pad + CGFloat(i) * cell
                    path.move(to: CGPoint(x: pad, y: p))
                    path.addLine(to: CGPoint(x: size.width - pad, y: p))
                    path.move(to: CGPoint(x: p, y: pad))
                    path.addLine(to: CGPoint(x: p, y: size.height - pad))
                }
                ctx.stroke(path, with: .color(Color.black.opacity(0.35)), lineWidth: 0.8)
            }
            ForEach(0..<64, id: \.self) { i in
                let v = i < board.count ? board[i] : 0
                let x = pad + cell * (CGFloat(i % 8) + 0.5)
                let y = pad + cell * (CGFloat(i / 8) + 0.5)
                if v != 0 {
                    Circle()
                        .fill(RadialGradient(colors: v == 1
                                             ? [Color(hex: 0x4A4A4A), Color(hex: 0x080808)]
                                             : [Color.white, Color(hex: 0xE0E0E0)],
                                             center: .init(x: 0.35, y: 0.3), startRadius: 1, endRadius: cell * 0.44))
                        .frame(width: cell * 0.78, height: cell * 0.78)
                        .shadow(color: .black.opacity(0.25), radius: 1.5, x: 0, y: 1)
                        .position(x: x, y: y)
                } else if hints.contains(i) {
                    Circle().fill(Color.white.opacity(0.22))
                        .frame(width: cell * 0.2, height: cell * 0.2)
                        .position(x: x, y: y)
                }
            }
        }
    }
}

// MARK: - 小工具

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}
