import SwiftUI
import AVFoundation
import UIKit

// MARK: - 语音录制

final class CCVoiceRecorder: NSObject, ObservableObject {
    @Published var recording = false
    @Published var seconds: Int = 0
    @Published var denied = false
    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var fileURL: URL?

    func requestPermission() {
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { ok in
                DispatchQueue.main.async { self.denied = !ok }
            }
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission { ok in
                DispatchQueue.main.async { self.denied = !ok }
            }
        }
    }

    func start() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
        try? session.setActive(true)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("cc-voice-\(Int(Date().timeIntervalSince1970)).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 16000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
        ]
        guard let r = try? AVAudioRecorder(url: url, settings: settings) else { return }
        recorder = r
        fileURL = url
        r.record()
        recording = true
        seconds = 0
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            DispatchQueue.main.async {
                self.seconds += 1
                if self.seconds >= 60 { _ = self.stop() }
            }
        }
    }

    /// 停止并返回 (文件, 秒数)
    @discardableResult
    func stop() -> (URL, Int)? {
        timer?.invalidate()
        timer = nil
        recording = false
        guard let r = recorder, let url = fileURL else { return nil }
        let dur = max(1, Int(r.currentTime.rounded()))
        r.stop()
        recorder = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return (url, dur)
    }

    func cancel() {
        timer?.invalidate(); timer = nil
        recording = false
        recorder?.stop()
        recorder = nil
        if let u = fileURL { try? FileManager.default.removeItem(at: u) }
    }
}

// MARK: - 发红包

@MainActor
struct PacketSendSheet: View {
    @EnvironmentObject private var engine: SyncEngine
    var convId: String
    var isGroup: Bool
    var members: Int = 1
    var onDone: () -> Void

    @State private var amount = ""
    @State private var count = 1
    @State private var blessing = "恭喜发财，大吉大利"
    @State private var lucky = true
    @State private var busy = false

    /// 网页版 openSendPacketModal()：单聊固定 1 个，群聊默认群成员数（最多 100）
    private var memberCount: Int {
        guard isGroup else { return 1 }
        return max(1, min(100, members))
    }

    private var balanceText: String {
        let fen = engine.me?.balance ?? 0
        return String(format: "%.2f", fen / 100)
    }

    private var quick: [String] { ["6.66", "8.88", "20", "52", "88", "200"] }
    private var blessQuick: [(String, String)] {
        [("恭喜发财", "恭喜发财，大吉大利"), ("新年快乐", "新年快乐，万事顺遂"), ("谢谢老板", "谢谢老板，一路顺风")]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                payCard(color: Color(hex: 0xA5342A),
                        icon: "i-hongbao",
                        title: "发给",
                        name: convTitle,
                        amount: $amount,
                        sub: "单个红包最多 200 元 · 24 小时未领完原路退回")

                PaySegControl(left: "拼手气红包", right: "普通红包", useRight: !lucky) { right in
                    withAnimation(.easeInOut(duration: 0.16)) { lucky = !right }
                }

                PayChipRow(labels: quick.map { "¥" + $0 },
                           isOn: { QuickAmtMatch(amount: amount, chip: $0) },
                           tap: { amount = $0.replacingOccurrences(of: "¥", with: "") })

                if isGroup {
                    HStack {
                        HStack(spacing: 6) {
                            Text("红包个数").font(.system(size: 13)).foregroundColor(Color(hex: 0x4A413A))
                            Text("最多 100 个").font(.system(size: 11)).foregroundColor(Color(hex: 0x9A9188))
                        }
                        Spacer()
                        HStack(spacing: 4) {
                            stepBtn("−") { count = max(1, count - 1) }
                            Text("\(count)").font(.system(size: 13.5, weight: .medium))
                                .foregroundColor(Color(hex: 0x4A413A)).frame(minWidth: 30)
                            stepBtn("+") { count = min(100, count + 1) }
                        }
                        .padding(3)
                        .background(Color(hex: 0x0F172A).opacity(0.045))
                        .clipShape(Capsule())
                    }
                }

                HStack(spacing: 12) {
                    Text("祝福语").font(.system(size: 13)).foregroundColor(Color(hex: 0x4A413A))
                    TextField("恭喜发财，大吉大利", text: $blessing)
                        .font(.system(size: 13.5, weight: .medium))
                        .multilineTextAlignment(.trailing)
                        .foregroundColor(Color(hex: 0x4A413A))
                        .onChange(of: blessing) { v in if v.count > 20 { blessing = String(v.prefix(20)) } }
                }
                .padding(.top, 6)
                .overlay(Rectangle().fill(Color(hex: 0x0F172A).opacity(0.06)).frame(height: 0.5), alignment: .top)

                PayChipRow(labels: blessQuick.map { $0.0 },
                           isOn: { lbl in blessQuick.contains { $0.0 == lbl && $0.1 == blessing } },
                           tap: { lbl in
                               if let hit = blessQuick.first(where: { $0.0 == lbl }) { blessing = hit.1 }
                           })

                HStack {
                    Text("零钱 ¥" + balanceText)
                    Spacer()
                    Text("由平台充值")
                }
                .font(.system(size: 11.5)).foregroundColor(Color(hex: 0x8C837A))
                .padding(.horizontal, 2)

                Button { send() } label: {
                    Text("塞钱进红包")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Color(hex: 0x5A3F12))
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(Color(hex: 0xECD09B))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .opacity(busy ? 0.55 : 1)
                }
                .buttonStyle(.plain)
                .disabled(busy)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
        }
        .background(CC.bg)
        .onAppear {
            if isGroup { count = memberCount }
            #if targetEnvironment(simulator)
            if amount.isEmpty, !CCSimSeed.sheetAmount.isEmpty { amount = CCSimSeed.sheetAmount }
            #endif
        }
    }

    private var convTitle: String {
        engine.conversations.first(where: { $0.convId == convId })?.title ?? "好友"
    }

    private func stepBtn(_ t: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(t).font(.system(size: 15)).foregroundColor(Color(hex: 0x4A413A))
                .frame(width: 26, height: 26)
                .background(Color.white)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.1), radius: 1, y: 1)
        }
        .buttonStyle(.plain)
    }

    private func send() {
        let yuan = Double(amount) ?? 0
        let fen = Int((yuan * 100).rounded())
        guard fen >= 1 else { engine.toast = "请输入正确的金额"; return }
        if fen > 20000 { engine.toast = "单个红包总额不能超过 200 元"; return }
        if isGroup && fen < count { engine.toast = "金额太少，无法拆成这么多份"; return }
        busy = true
        Task {
            do {
                let r = try await CCAPI.shared.sendPacket(convId: convId,
                                                          totalFen: fen,
                                                          count: isGroup ? count : 1,
                                                          kind: lucky ? "lucky" : "normal",
                                                          blessing: blessing)
                if let b = r.balance { engine.applyBalance(b) }
                engine.toast = "红包已发出"
                onDone()
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 发转账

@MainActor
struct TransferSendSheet: View {
    @EnvironmentObject private var engine: SyncEngine
    var convId: String
    var onDone: () -> Void

    @State private var amount = ""
    @State private var note = "转账"
    @State private var busy = false

    private var quick: [String] { ["50", "100", "200", "520", "1000", "5000"] }
    private var noteQuick: [String] { ["还款", "生活费", "请你的"] }
    private var peerName: String {
        engine.conversations.first(where: { $0.convId == convId })?.title ?? "好友"
    }
    private var balanceText: String {
        let fen = engine.me?.balance ?? 0
        return String(format: "%.2f", fen / 100)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                payCard(color: Color(hex: 0x2E2A25),
                        icon: "i-transfer",
                        title: "转账给",
                        name: peerName,
                        amount: $amount,
                        sub: "确认收款后直接到对方零钱 · 24 小时未收自动退回")

                PayChipRow(labels: quick.map { "¥" + $0 },
                           isOn: { QuickAmtMatch(amount: amount, chip: $0) },
                           tap: { amount = $0.replacingOccurrences(of: "¥", with: "") })

                HStack(spacing: 12) {
                    Text("备注").font(.system(size: 13)).foregroundColor(Color(hex: 0x4A413A))
                    TextField("转账", text: $note)
                        .font(.system(size: 13.5, weight: .medium))
                        .multilineTextAlignment(.trailing)
                        .foregroundColor(Color(hex: 0x4A413A))
                        .onChange(of: note) { v in if v.count > 20 { note = String(v.prefix(20)) } }
                }
                .padding(.top, 6)
                .overlay(Rectangle().fill(Color(hex: 0x0F172A).opacity(0.06)).frame(height: 0.5), alignment: .top)

                PayChipRow(labels: noteQuick,
                           isOn: { $0 == note },
                           tap: { note = $0 })

                HStack {
                    Text("零钱 ¥" + balanceText)
                    Spacer()
                    Text("单笔上限 50 万元")
                }
                .font(.system(size: 11.5)).foregroundColor(Color(hex: 0x8C837A))
                .padding(.horizontal, 2)

                Button { send() } label: {
                    Text("确认转账")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Color(hex: 0x5A3F12))
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(Color(hex: 0xECD09B))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .opacity(busy ? 0.55 : 1)
                }
                .buttonStyle(.plain)
                .disabled(busy)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
        }
        .background(CC.bg)
        .onAppear {
            #if targetEnvironment(simulator)
            if amount.isEmpty, !CCSimSeed.sheetAmount.isEmpty { amount = CCSimSeed.sheetAmount }
            if !CCSimSeed.sheetNote.isEmpty { note = CCSimSeed.sheetNote }
            #endif
        }
    }

    private func send() {
        let yuan = Double(amount) ?? 0
        let fen = Int((yuan * 100).rounded())
        guard fen >= 1 else { engine.toast = "金额至少 0.01 元"; return }
        guard fen <= 50_000_000 else { engine.toast = "单笔转账不能超过 50 万元"; return }
        busy = true
        Task {
            do {
                let r = try await CCAPI.shared.sendTransfer(convId: convId, amountFen: fen,
                                                            note: note.isEmpty ? "转账" : note)
                if let b = r.balance { engine.applyBalance(b) }
                engine.toast = "转账已发出，等待对方收款"
                onDone()
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 付款弹层公共件（对齐网页版 .pay-*）

private func QuickAmtMatch(amount: String, chip: String) -> Bool {
    amount == chip.replacingOccurrences(of: "¥", with: "")
}

@MainActor
private func payCard(color: Color, icon: String, title: String, name: String,
                     amount: Binding<String>, sub: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 8) {
            CCIconView(icon, size: 13, color: Color(hex: 0xFFD9A8))
                .frame(width: 26, height: 26)
                .background(Color.white.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            (Text(title + " ").foregroundColor(.white.opacity(0.72))
             + Text(name).foregroundColor(.white).fontWeight(.semibold))
                .font(.system(size: 12.5))
            Spacer(minLength: 0)
        }
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("¥").font(.system(size: 22, weight: .medium)).foregroundColor(.white.opacity(0.78))
            TextField("0.00", text: amount)
                .keyboardType(.decimalPad)
                .font(.system(size: 34, weight: .semibold))
                .foregroundColor(.white)
                .tint(.white)
        }
        .padding(.top, 16).padding(.bottom, 10)
        .overlay(Rectangle().fill(Color.white.opacity(0.14)).frame(height: 0.5), alignment: .bottom)
        Text(sub)
            .font(.system(size: 11)).foregroundColor(.white.opacity(0.56))
            .padding(.top, 15)
    }
    .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(color)
    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
}

@MainActor
private struct PaySegControl: View {
    var left: String
    var right: String
    var useRight: Bool
    var onTap: (Bool) -> Void

    var body: some View {
        GeometryReader { geo in
            let w = (geo.size.width - 6) / 2
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(hex: 0x787878).opacity(0.13))
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(CC.card)
                    .frame(width: w, height: 30)
                    .padding(.leading, 3)
                    .offset(x: useRight ? w : 0)
                HStack(spacing: 0) {
                    segBtn(left, on: !useRight) { onTap(false) }
                    segBtn(right, on: useRight) { onTap(true) }
                }
            }
        }
        .frame(height: 36)
    }

    private func segBtn(_ t: String, on: Bool, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(t).font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(on ? Color(hex: 0x241C14) : Color(hex: 0x6B625C))
                .frame(maxWidth: .infinity).frame(height: 30)
        }
        .buttonStyle(.plain)
    }
}

@MainActor
private struct PayChipRow: View {
    var labels: [String]
    var isOn: (String) -> Bool
    var tap: (String) -> Void

    var body: some View {
        FlowRow(spacing: 7) {
            ForEach(labels, id: \.self) { t in
                let on = isOn(t)
                Button { tap(t) } label: {
                    Text(t)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(on ? Color(hex: 0x5B4213) : Color(hex: 0x4A413A))
                        .padding(.horizontal, 12).frame(height: 30)
                        .background(on ? Color(hex: 0xF6E3BD) : Color(hex: 0x0F172A).opacity(0.04))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(on ? Color(hex: 0xE3C48C) : Color(hex: 0x0F172A).opacity(0.08), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 简易流式布局：一行放不下自动换行（网页版 .pay-chips flex-wrap）
@MainActor
struct FlowRow: Layout {
    var spacing: CGFloat = 7
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? 360
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > maxW, x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
        return CGSize(width: maxW, height: y + rowH)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
    }
}

// MARK: - 红包详情

@MainActor
struct PacketDetailOverlay: View {
    @EnvironmentObject private var engine: SyncEngine
    var packetId: String
    var onClose: () -> Void
    var onChanged: () -> Void
    @State private var packet: CCPacket? = nil
    @State private var openedAmount: Double? = nil
    @State private var busy = false
    @State private var spinning = false
    @State private var armed = false

    private var kindText: String { packet?.kind == "normal" ? "普通红包" : "拼手气红包" }
    private var count: Int { packet?.count ?? 1 }
    private var claims: [CCPacketClaim] { packet?.claims ?? [] }
    private var myAmount: Double? { openedAmount ?? packet?.myAmount }

    private var metaRight: String {
        if myAmount != nil { return "已领 \(claims.count)/\(count)" }
        if packet?.expired == true { return "已过期" }
        if packet?.finished == true { return "已领完" }
        if packet?.isSender == true {
            let left = packet?.remainCount ?? 0
            return "已领 \(max(0, count - left))/\(count)"
        }
        return "24 小时内有效"
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
                .onTapGesture { dismissAll() }
            card
                .frame(maxWidth: 352)
                .transition(.scale(scale: 0.94).combined(with: .opacity))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await load() }
        .onAppear {
            armed = false
            Task {
                try? await Task.sleep(nanoseconds: 320_000_000)
                armed = true
            }
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            topRow
            blessText
            mainBlock
            metaRow
            claimsBlock
        }
        .background(Color(hex: 0xA5342A))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.28), radius: 22, y: 14)
        .overlay(alignment: .topTrailing) { closeButton }
    }

    private var closeButton: some View {
        Button { dismissAll() } label: {
            CCIconView("i-x", size: 15, color: .white)
                .frame(width: 30, height: 30)
                .background(Color.black.opacity(0.12))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(12)
    }

    private var topRow: some View {
        HStack(spacing: 10) {
            CCAvatar(url: packet?.senderAvatarImage, name: sendName, size: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text(sendName)
                    .font(.system(size: 13.5, weight: .semibold)).foregroundColor(.white)
                    .lineLimit(1)
                Text("发出的" + kindText)
                    .font(.system(size: 12)).foregroundColor(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 20).padding(.leading, 20).padding(.trailing, 54)
    }

    private var sendName: String {
        let n = packet?.senderName ?? ""
        return n.isEmpty ? "好友" : n
    }

    private var blessText: some View {
        Text(packet?.blessing ?? "恭喜发财，大吉大利")
            .font(.system(size: 19, weight: .semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14).padding(.bottom, 2)
            .padding(.leading, 20).padding(.trailing, 54)
    }

    @ViewBuilder
    private var mainBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let a = myAmount {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("¥").font(.system(size: 18, weight: .medium))
                    Text(String(format: "%.2f", a / 100)).font(.system(size: 36, weight: .semibold))
                }
                .foregroundColor(.white)
                Text("已存入零钱")
                    .font(.system(size: 11.5)).foregroundColor(.white.opacity(0.62))
                    .padding(.top, 6)
            } else if packet?.expired == true {
                emptyBlock(title: "红包已过期",
                           note: "未领取的 ¥" + money(packet?.remaining ?? 0) + " 已退回发送者")
            } else if packet?.finished == true {
                emptyBlock(title: "手慢了，红包派完了", note: "下次记得快一点")
            } else if packet?.isSender == true {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("剩余 ").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    Text("¥" + money(packet?.remaining ?? 0))
                        .font(.system(size: 21, weight: .semibold)).foregroundColor(.white)
                    Text(" 待领取").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                }
                Text("24 小时后未领取的金额自动退回你的零钱")
                    .font(.system(size: 11.5)).foregroundColor(.white.opacity(0.58))
                    .padding(.top, 6)
            } else {
                openBlock
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 10).padding(.bottom, 4)
        .padding(.horizontal, 20)
    }

    private func emptyBlock(title: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
            Text(note).font(.system(size: 11.5)).foregroundColor(.white.opacity(0.58))
        }
        .padding(.vertical, 10)
    }

    private var openBlock: some View {
        VStack(spacing: 12) {
            Button { openPacket() } label: {
                Text("開")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color(hex: 0x7A2F10))
                    .frame(width: 72, height: 72)
                    .background(Color(hex: 0xECD09B))
                    .clipShape(Circle())
                    .rotation3DEffect(.degrees(spinning ? 720 : 0),
                                      axis: (x: 0, y: 1, z: 0))
            }
            .buttonStyle(.plain)
            .opacity(armed ? 1 : 0.85)
            .disabled(!armed || busy)
            Text("领取后存入零钱")
                .font(.system(size: 11)).foregroundColor(.white.opacity(0.56))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8).padding(.bottom, 14)
    }

    private var metaRow: some View {
        HStack(spacing: 10) {
            Text(kindText + " · \(count) 个")
            Spacer(minLength: 0)
            Text(metaRight).lineLimit(1)
        }
        .font(.system(size: 11)).foregroundColor(.white.opacity(0.56))
        .padding(.horizontal, 20)
        .padding(.top, 11).padding(.bottom, 16)
        .overlay(Rectangle().fill(Color.white.opacity(0.12)).frame(height: 0.5), alignment: .top)
        .padding(.top, 10)
    }

    @ViewBuilder
    private var claimsBlock: some View {
        if !claims.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("已领 ¥" + money((packet?.total ?? 0) - (packet?.remaining ?? 0)))
                    .font(.system(size: 11)).foregroundColor(.white.opacity(0.58))
                    .padding(.horizontal, 20).padding(.top, 11).padding(.bottom, 5)
                VStack(spacing: 0) {
                    ForEach(claims) { c in
                        HStack(spacing: 9) {
                            CCAvatar(url: c.avatarImage, name: c.nickname ?? "用户", size: 24)
                            Text(c.nickname ?? "用户")
                                .font(.system(size: 12.5)).foregroundColor(.white.opacity(0.9))
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text("¥" + money(c.amount ?? 0))
                                .font(.system(size: 12.5)).foregroundColor(.white.opacity(0.88))
                        }
                        .padding(.horizontal, 20).padding(.vertical, 6)
                    }
                }
                .padding(.top, 2).padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.black.opacity(0.1))
            .overlay(Rectangle().fill(Color.white.opacity(0.12)).frame(height: 0.5), alignment: .top)
        }
    }

    private func money(_ fen: Double) -> String { String(format: "%.2f", fen / 100) }

    private func dismissAll() {
        onClose()
    }

    private func load() async {
        do {
            #if targetEnvironment(simulator)
            packet = CCSimDemo.packetDetail(packetId)
            #else
            packet = try await CCAPI.shared.packet(id: packetId)
            #endif
        } catch { engine.toast = error.localizedDescription }
    }

    private func openPacket() {
        busy = true
        withAnimation(.easeInOut(duration: 0.75)) { spinning = true }
        Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            do {
                #if targetEnvironment(simulator)
                let r = CCPacketOpenResp(packet: CCSimDemo.packetDetail(packetId, opened: true),
                                         amount: 1888, balance: engine.me?.balance)
                #else
                let r = try await CCAPI.shared.openPacket(id: packetId)
                #endif
                withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                    packet = r.packet ?? packet
                    openedAmount = r.amount
                }
                if let b = r.balance { engine.applyBalance(b) }
                engine.toast = "已存入零钱"
                onChanged()
            } catch { engine.toast = error.localizedDescription }
            spinning = false
            busy = false
        }
    }
}

// MARK: - 转账详情

@MainActor
struct TransferDetailOverlay: View {
    @EnvironmentObject private var engine: SyncEngine
    var transferId: String
    var onClose: () -> Void
    var onChanged: () -> Void
    @State private var info: CCTransferInfo? = nil
    @State private var busy = false

    private var tone: UInt32 {
        switch info?.status {
        case "accepted": return 0x3FAE78
        case "pending": return 0xC99A52
        default: return 0xA9A29A
        }
    }

    private var statusText: String {
        let pending = info?.status == "pending" || info?.status == nil
        if pending {
            return info?.isReceiver == true ? "待你收款 · 24 小时内有效" : "已转账，等待对方收款"
        }
        if info?.status == "accepted" {
            return info?.isReceiver == true ? "已收款，钱已存入零钱" : "对方已收款"
        }
        if info?.status == "returned" {
            return info?.isSender == true ? "对方已退还，钱已退回你的零钱" : "你已退还这笔转账"
        }
        return "超过 24 小时未收款，钱已退回"
    }

    private var headline: String {
        let who = info?.isSender == true ? (info?.toName ?? "好友") : (info?.fromName ?? "好友")
        return info?.isSender == true ? "转账给 " + who : who + " 的转账"
    }

    private var otherAvatar: (Int?, String?) {
        if info?.isSender == true { return (info?.toAvatar, info?.toAvatarImage) }
        return (info?.fromAvatar, info?.fromAvatarImage)
    }

    private var noteText: String {
        let n = (info?.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return (n.isEmpty || n == "转账") ? "" : n
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
                .onTapGesture { dismissAll() }
            card
                .frame(maxWidth: 352)
                .transition(.scale(scale: 0.94).combined(with: .opacity))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await load() }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            topRow
            amountText
            HStack(spacing: 6) {
                Circle().fill(Color(hex: tone)).frame(width: 6, height: 6)
                Text(statusText).font(.system(size: 12)).foregroundColor(CC.text2)
            }
            .padding(.top, 8)
            if !noteText.isEmpty {
                Text(noteText).font(.system(size: 13)).foregroundColor(CC.text2)
                    .lineLimit(3).padding(.top, 10)
            }
            metaRow
            actionRow
            Text(hintText)
                .font(.system(size: 10.5)).foregroundColor(CC.text3)
                .multilineTextAlignment(.center).lineSpacing(1)
                .frame(maxWidth: .infinity).padding(.top, 10)
        }
        .padding(.top, 18).padding(.horizontal, 18).padding(.bottom, 14)
        .background(CC.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(CC.line, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.16), radius: 18, y: 10)
        .overlay(alignment: .topTrailing) { closeButton }
    }

    private var closeButton: some View {
        Button { dismissAll() } label: {
            CCIconView("i-x", size: 14, color: CC.text3)
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(10)
    }

    private var topRow: some View {
        HStack(spacing: 10) {
            CCAvatar(url: otherAvatar.1, name: headline, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(.system(size: 13.5, weight: .semibold)).foregroundColor(CC.text)
                    .lineLimit(1)
                Text(info?.isSender == true ? "转账" : "收到转账")
                    .font(.system(size: 11.5)).foregroundColor(CC.text3)
            }
            Spacer(minLength: 0)
        }
        .padding(.trailing, 40)
    }

    private var amountText: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text("¥").font(.system(size: 18, weight: .medium)).foregroundColor(CC.text2)
            Text(String(format: "%.2f", (info?.amount ?? 0) / 100))
                .font(.system(size: 34, weight: .semibold)).foregroundColor(CC.text)
        }
        .padding(.top, 16)
    }

    private var metaRow: some View {
        HStack(spacing: 12) {
            Text(CCTime.chat(info?.createdAt ?? 0)).lineLimit(1)
            Spacer(minLength: 0)
            Text("零钱")
        }
        .font(.system(size: 11.5)).foregroundColor(CC.text3)
        .padding(.top, 10)
        .overlay(Rectangle().fill(CC.line).frame(height: 0.5), alignment: .top)
        .padding(.top, 14)
    }

    private var isPending: Bool { info?.status == nil || info?.status == "pending" }

    @ViewBuilder
    private var actionRow: some View {
        HStack(spacing: 9) {
            if isPending && info?.isReceiver == true {
                tfxBtn("确认收款", primary: true) { act(accept: true) }
                tfxBtn("立即退还", primary: false) { act(accept: false) }
            } else if isPending {
                tfxBtn("完成，等待对方收款", primary: false) { dismissAll() }
            } else {
                tfxBtn("知道了", primary: true) { dismissAll() }
            }
        }
        .padding(.top, 15)
    }

    private func tfxBtn(_ title: String, primary: Bool, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(title)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(primary ? Color(hex: 0x5A3F12) : CC.text2)
                .frame(maxWidth: .infinity).frame(height: 42)
                .background(primary ? Color(hex: 0xECD09B) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    if !primary {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(CC.line, lineWidth: 1)
                    }
                }
                .opacity(busy ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .disabled(busy)
    }

    private var hintText: String {
        isPending ? "单笔上限 50 万元 · 24 小时内无人收款自动退回"
                  : "零钱由平台统一管理，如需充值请联系管理员"
    }

    private func dismissAll() {
        onClose()
    }

    private func load() async {
        do {
            #if targetEnvironment(simulator)
            info = CCSimDemo.transferDetail(transferId)
            #else
            info = try await CCAPI.shared.transfer(id: transferId)
            #endif
        } catch { engine.toast = error.localizedDescription }
    }

    private func act(accept: Bool) {
        busy = true
        Task {
            do {
                #if targetEnvironment(simulator)
                info = CCSimDemo.transferDetail(transferId, status: accept ? "accepted" : "returned")
                #else
                let r = accept ? try await CCAPI.shared.acceptTransfer(id: transferId)
                               : try await CCAPI.shared.returnTransfer(id: transferId)
                info = r.transfer ?? info
                if let b = r.balance { engine.applyBalance(b) }
                #endif
                engine.toast = accept ? "已收款，钱已存入零钱" : "已退还，钱已退回对方零钱"
                onChanged()
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 群设置

@MainActor
struct GroupSettingsPage: View {
    @EnvironmentObject private var engine: SyncEngine
    var convId: String
    var groupId: String
    var onBack: () -> Void

    @State private var info: CCGroupInfo? = nil
    @State private var editingName = false
    @State private var editingNotice = false
    @State private var temp = ""
    @State private var showInvite = false
    @State private var showLeave = false

    private var members: [CCGroupMember] { info?.members ?? [] }
    private var isOwner: Bool { info?.owner == engine.myId }

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "群设置", onBack: onBack)
            ScrollView {
                VStack(spacing: 14) {
                    CCGroup {
                        CCRow(icon: "person.3", title: "群名称", detail: info?.name ?? "群聊") {
                            temp = info?.name ?? ""
                            editingName = true
                        }
                        CCDivider()
                        CCRow(icon: "megaphone", title: "群公告",
                              detail: (info?.notice?.isEmpty == false) ? "已设置" : "未设置") {
                            temp = info?.notice ?? ""
                            editingNotice = true
                        }
                        CCDivider()
                        CCRow(icon: "person.badge.plus", title: "邀请成员") { showInvite = true }
                    }

                    CCGroup(title: "群成员（\(members.count)）") {
                        ForEach(members) { m in
                            HStack(spacing: 10) {
                                CCAvatar(url: m.avatarImage, name: m.nickname ?? "成员", size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.nickname ?? "成员").font(.system(size: 15)).foregroundColor(CC.text)
                                    if m.role == "owner" || m.role == "admin" {
                                        Text(m.role == "owner" ? "群主" : "管理员")
                                            .font(.system(size: 10)).foregroundColor(CC.gold2)
                                    }
                                }
                                Spacer()
                                if isOwner && m.id != engine.myId {
                                    Menu {
                                        Button("设为管理员") { admin(m.id, add: m.role != "admin") }
                                        Button("移出群聊", role: .destructive) { kick(m.id) }
                                    } label: {
                                        CCIconView("i-more-horizontal", size: 19, color: CC.text3)
                                    }
                                }
                            }
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            CCDivider()
                        }
                    }

                    CCGroup {
                        CCRow(icon: "rectangle.portrait.and.arrow.right", title: "退出群聊",
                              chevron: false, danger: true) { showLeave = true }
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .background(CC.bg)
        .task { await load() }
        .sheet(isPresented: $showInvite) {
            InvitePicker(friends: engine.friends) { ids in
                Task {
                    do {
                        try await CCAPI.shared.groupInvite(id: groupId, userIds: ids)
                        engine.toast = "邀请已发送"
                        await load()
                    } catch { engine.toast = error.localizedDescription }
                }
            }
        }
        .alert("修改群名称", isPresented: $editingName) {
            TextField("群名称", text: $temp)
            Button("保存") { patch(["name": temp]) }
            Button("取消", role: .cancel) {}
        }
        .alert("修改群公告", isPresented: $editingNotice) {
            TextField("群公告", text: $temp)
            Button("保存") { patch(["notice": temp]) }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog("退出后不再接收该群消息", isPresented: $showLeave, titleVisibility: .visible) {
            Button("退出群聊", role: .destructive) { leave() }
            Button("取消", role: .cancel) {}
        }
    }

    private func load() async {
        do { info = try await CCAPI.shared.groupInfo(id: groupId) }
        catch { engine.toast = error.localizedDescription }
    }

    private func patch(_ fields: [String: Any]) {
        Task {
            do {
                try await CCAPI.shared.groupPatch(id: groupId, fields: fields)
                await load()
                engine.toast = "已保存"
            } catch { engine.toast = error.localizedDescription }
        }
    }

    private func admin(_ userId: String, add: Bool) {
        Task {
            do {
                try await CCAPI.shared.groupAdmin(id: groupId, userId: userId, add: add)
                await load()
            } catch { engine.toast = error.localizedDescription }
        }
    }

    private func kick(_ userId: String) {
        Task {
            do {
                try await CCAPI.shared.groupKick(id: groupId, userId: userId)
                await load()
            } catch { engine.toast = error.localizedDescription }
        }
    }

    private func leave() {
        Task {
            do {
                try await CCAPI.shared.groupLeave(id: groupId)
                onBack()
            } catch { engine.toast = error.localizedDescription }
        }
    }
}

@MainActor
private struct InvitePicker: View {
    var friends: [CCUser]
    var onDone: ([String]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Set<String> = []

    var body: some View {
        NavigationStack {
            List {
                ForEach(friends) { f in
                    Button {
                        if picked.contains(f.id) { picked.remove(f.id) } else { picked.insert(f.id) }
                    } label: {
                        HStack(spacing: 10) {
                            CCAvatar(url: f.avatarImage, name: f.displayName, size: 32)
                            Text(f.displayName).font(.system(size: 15)).foregroundColor(CC.text)
                            Spacer()
                            if picked.contains(f.id) {
                                CCIconView("i-check", size: 18, color: CC.green)
                            }
                        }
                    }
                }
            }
            .navigationTitle("邀请成员")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("邀请(\(picked.count))") {
                        onDone(Array(picked))
                        dismiss()
                    }
                    .disabled(picked.isEmpty)
                }
            }
        }
    }
}

// MARK: - 发起群聊

@MainActor
struct NewGroupSheet: View {
    @EnvironmentObject private var engine: SyncEngine
    var friends: [CCUser]
    var onCreated: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var picked: Set<String> = []
    @State private var busy = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Text("群名称").font(.system(size: 14)).foregroundColor(CC.text2)
                    TextField("给群聊起个名字", text: $name)
                        .textFieldStyle(.plain).font(.system(size: 15))
                }
                .padding(.horizontal, 14).frame(height: 50)
                List {
                    ForEach(friends) { f in
                        Button {
                            if picked.contains(f.id) { picked.remove(f.id) } else { picked.insert(f.id) }
                        } label: {
                            HStack(spacing: 10) {
                                CCAvatar(url: f.avatarImage, name: f.displayName, size: 32)
                                Text(f.displayName).font(.system(size: 15)).foregroundColor(CC.text)
                                Spacer()
                                if picked.contains(f.id) {
                                    CCIconView("i-check", size: 18, color: CC.green)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("发起群聊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") { create() }
                        .disabled(picked.isEmpty || busy)
                }
            }
        }
    }

    private func create() {
        busy = true
        Task {
            do {
                let r = try await CCAPI.shared.createGroup(name: name.isEmpty ? "群聊" : name,
                                                           memberIds: Array(picked))
                if let cid = r.convId { onCreated(cid) }
                else if let gid = r.group?.id { onCreated("g:" + gid) }
                dismiss()
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - @ 选择

@MainActor
struct AtPicker: View {
    var members: [(id: String, name: String)]
    var onPick: (String, String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(members.enumerated()), id: \.offset) { _, m in
                    Button {
                        onPick(m.id, m.name)
                        dismiss()
                    } label: {
                        Text(m.name).font(.system(size: 15)).foregroundColor(CC.text)
                    }
                }
            }
            .navigationTitle("选择要提醒的人")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - 聊天记录搜索

@MainActor
struct SearchMessagesPage: View {
    @EnvironmentObject private var engine: SyncEngine
    @EnvironmentObject private var nav: CCNav
    var onBack: () -> Void
    @State private var q = ""
    @State private var hits: [CCSearchMsgHit] = []
    @State private var busy = false
    @State private var task: Task<Void, Never>? = nil

    private var keyword: String { q.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 与网页版 renderSearchResults 一致：先列好友，再列聊天记录（带条数）
    private var friendHits: [CCUser] {
        guard !keyword.isEmpty else { return [] }
        let k = keyword.lowercased()
        return engine.friends.filter {
            $0.displayName.lowercased().contains(k) || ($0.account ?? "").lowercased().contains(k)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            CCPageHeader(title: "搜索聊天记录", onBack: onBack)
            searchBar
            ScrollView {
                LazyVStack(spacing: 0) {
                    content
                }
            }
        }
        .background(CC.bg)
        .onAppear {
            #if targetEnvironment(simulator)
            if q.isEmpty, !CCSimSeed.searchQuery.isEmpty {
                q = CCSimSeed.searchQuery
                run(immediate: true)
            }
            #endif
        }
        .onChange(of: q) { _ in run(immediate: false) }
    }

    @ViewBuilder
    private var content: some View {
        if keyword.isEmpty {
            Text("搜索好友昵称 / CC 号\n也可以输入关键词，查找聊天记录")
                .font(.system(size: 13))
                .foregroundColor(CC.text3)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 46)
        } else {
            if !friendHits.isEmpty {
                friendsSection
            }
            recordsSection
        }
    }

    private var friendsSection: some View {
        VStack(spacing: 0) {
            sectionHead("好友")
            ForEach(friendHits) { f in friendRow(f) }
        }
    }

    private func friendRow(_ f: CCUser) -> some View {
        Button { nav.push(.profile(f.id)) } label: {
            HStack(spacing: 12) {
                CCAvatar(url: f.avatarImage, name: f.displayName, size: 42)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        hlText(f.displayName, keyword)
                            .font(.system(size: 15.5, weight: .medium))
                        if f.official == true { CCOfficialTag() }
                    }
                    Text("CC号：" + (f.account ?? "—"))
                        .font(.system(size: 12))
                        .foregroundColor(CC.text3)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(CCRowButtonStyle())
    }

    private var recordsHeadTitle: String {
        hits.isEmpty ? "聊天记录" : "聊天记录（\(hits.count)）"
    }

    private var emptyResultText: String {
        if friendHits.isEmpty {
            return "没有找到「\(keyword)」相关的好友或聊天记录"
        }
        return "聊天记录里没有匹配内容"
    }

    private var recordsSection: some View {
        VStack(spacing: 0) {
            sectionHead(recordsHeadTitle)
            if busy {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.7)
                    Text("正在搜索聊天记录…")
                        .font(.system(size: 13))
                        .foregroundColor(CC.text3)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
            } else if hits.isEmpty {
                Text(emptyResultText)
                    .font(.system(size: 13))
                    .foregroundColor(CC.text3)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 26)
            } else {
                ForEach(hits) { h in hitRow(h) }
            }
        }
    }

    private func hitRow(_ h: CCSearchMsgHit) -> some View {
        Button {
            if let c = h.convId { nav.select(c) }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                CCAvatar(url: nil, name: h.title ?? h.fromName ?? "会话", size: 40)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(h.title ?? h.fromName ?? "会话")
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundColor(CC.text)
                        Spacer()
                        timeText(h.createdAt)
                    }
                    hlText(h.text ?? "[非文本消息]", keyword)
                        .font(.system(size: 13))
                        .foregroundColor(CC.text2)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(CCRowButtonStyle())
    }

    @ViewBuilder
    private func timeText(_ at: Int?) -> some View {
        if let at {
            Text(CCTime.short(at))
                .font(.system(size: 11))
                .foregroundColor(CC.text3)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            CCIconView("i-search", size: 16, color: CC.text3)
            TextField("输入关键词", text: $q)
                .textFieldStyle(.plain).font(.system(size: 15))
                .onSubmit { run(immediate: true) }
            if !q.isEmpty {
                Button { q = "" } label: {
                    CCIconView("i-x", size: 15, color: CC.text3)
                }
            }
        }
        .padding(.horizontal, 12).frame(height: 42)
        .background(CC.inputBg)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(12)
    }

    private func sectionHead(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 12, weight: .medium)).foregroundColor(CC.text3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 6)
    }

    /// 关键词高亮：与网页版 hlText 一致的绿色标亮
    private func hlText(_ text: String, _ q: String) -> Text {
        guard !q.isEmpty else { return Text(text) }
        var parts: [Text] = []
        var rest = text[...]
        while let r = rest.range(of: q, options: .caseInsensitive) {
            parts.append(Text(String(rest[rest.startIndex..<r.lowerBound])))
            parts.append(Text(String(rest[r])).foregroundColor(CC.green))
            rest = rest[r.upperBound...]
        }
        parts.append(Text(String(rest)))
        return parts.reduce(Text(""), +)
    }

    private func run(immediate: Bool) {
        task?.cancel()
        let k = keyword
        guard !k.isEmpty else { hits = []; busy = false; return }
        busy = true
        task = Task {
            if !immediate { try? await Task.sleep(nanoseconds: 240_000_000) }
            if Task.isCancelled { return }
            #if targetEnvironment(simulator)
            if CCSimSeed.enabled {
                let demo = CCSimDemo.searchHits(k)
                if !Task.isCancelled { hits = demo; busy = false }
                return
            }
            #endif
            do {
                let r = try await CCAPI.shared.searchMessages(q: k)
                if !Task.isCancelled { hits = r }
            } catch {
                if !Task.isCancelled { hits = []; engine.toast = error.localizedDescription }
            }
            busy = false
        }
    }
}

// MARK: - 图片查看器

struct ImageViewer: View {
    var image: UIImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image(uiImage: image).resizable().scaledToFit()
            VStack {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        CCIconView("i-x", size: 16, color: CC.text3)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white).padding(12)
                    }
                }
                Spacer()
            }
        }
    }
}
