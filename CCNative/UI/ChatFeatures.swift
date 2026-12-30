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
    var onDone: () -> Void

    @State private var amount = ""
    @State private var count = 1
    @State private var blessing = "恭喜发财，大吉大利"
    @State private var lucky = true
    @State private var busy = false

    var body: some View {
        VStack(spacing: 16) {
            Text(isGroup ? "发红包到群聊" : "发红包")
                .font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
            VStack(spacing: 10) {
                HStack {
                    Text("¥").font(.system(size: 24, weight: .semibold)).foregroundColor(CC.text)
                    TextField("0.00", text: $amount)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 26, weight: .semibold))
                }
                .padding(.vertical, 6)
                Divider()
                TextField("恭喜发财，大吉大利", text: $blessing)
                    .font(.system(size: 14))
            }
            .padding(14)
            .background(CC.card)
            .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))

            if isGroup {
                VStack(spacing: 10) {
                    HStack {
                        Text("红包个数").font(.system(size: 14)).foregroundColor(CC.text)
                        Spacer()
                        Stepper("\(count)", value: $count, in: 1...100)
                            .fixedSize()
                    }
                    HStack {
                        Text("红包类型").font(.system(size: 14)).foregroundColor(CC.text)
                        Spacer()
                        Picker("", selection: $lucky) {
                            Text("拼手气").tag(true)
                            Text("普通").tag(false)
                        }
                        .pickerStyle(.segmented).frame(width: 160)
                    }
                }
                .padding(14)
                .background(CC.card)
                .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
            }

            Button {
                send(isGroup: isGroup)
            } label: {
                Text("塞钱进红包")
                    .font(.system(size: 16, weight: .medium)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(CC.danger)
                    .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
            }
            .disabled(busy)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(CC.bg)
    }

    private func send(isGroup: Bool) {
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
    @State private var note = ""
    @State private var busy = false

    var body: some View {
        VStack(spacing: 16) {
            Text("转账").font(.system(size: 17, weight: .semibold)).foregroundColor(CC.text)
            VStack(spacing: 10) {
                HStack {
                    Text("¥").font(.system(size: 24, weight: .semibold)).foregroundColor(CC.text)
                    TextField("0.00", text: $amount)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 26, weight: .semibold))
                }
                .padding(.vertical, 6)
                Divider()
                TextField("转账说明（选填）", text: $note).font(.system(size: 14))
            }
            .padding(14)
            .background(CC.card)
            .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))

            Button {
                send()
            } label: {
                Text("确认转账")
                    .font(.system(size: 16, weight: .medium)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(CC.green)
                    .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
            }
            .disabled(busy)
            Text("单笔最高 50 万元，零钱由平台统一充值")
                .font(.system(size: 11)).foregroundColor(CC.text3)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(CC.bg)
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

// MARK: - 红包详情

@MainActor
struct PacketDetailSheet: View {
    @EnvironmentObject private var engine: SyncEngine
    var packetId: String
    var onDone: () -> Void

    @State private var packet: CCPacket? = nil
    @State private var openedAmount: Double? = nil
    @State private var busy = false

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 8) {
                CCAvatar(url: nil, name: packet?.senderName ?? "红包", size: 44)
                Text(packet?.senderName ?? "红包").font(.system(size: 13)).foregroundColor(.white.opacity(0.9))
                Text(packet?.blessing ?? "恭喜发财，大吉大利")
                    .font(.system(size: 17, weight: .semibold)).foregroundColor(.white)
                if let a = openedAmount {
                    Text(String(format: "¥%.2f", a / 100))
                        .font(.system(size: 28, weight: .bold)).foregroundColor(.white)
                    Text("已存入零钱").font(.system(size: 11)).foregroundColor(.white.opacity(0.8))
                } else if packet?.isSender == true {
                    Text(String(format: "¥%.2f", (packet?.total ?? 0) / 100))
                        .font(.system(size: 24, weight: .bold)).foregroundColor(.white)
                } else {
                    Text("¥\(String(format: "%.2f", (packet?.total ?? 0) / 100))")
                        .font(.system(size: 24, weight: .bold)).foregroundColor(.white)
                }
                Text("\(packet?.count ?? 1) 个 · \(packet?.kind == "normal" ? "普通红包" : "拼手气红包")")
                    .font(.system(size: 11)).foregroundColor(.white.opacity(0.75))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(CC.danger)
            .clipShape(RoundedRectangle(cornerRadius: CC.rLg, style: .continuous))

            if openedAmount == nil && packet?.isSender != true {
                Button {
                    open()
                } label: {
                    Text(packet?.expired == true ? "红包已过期" : (packet?.finished == true ? "手慢了，红包派完了" : "开红包"))
                        .font(.system(size: 16, weight: .medium)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(CC.danger)
                        .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                }
                .disabled(busy || packet?.expired == true || packet?.finished == true)
            }

            if let claims = packet?.claims, !claims.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(claims) { c in
                        HStack(spacing: 8) {
                            CCAvatar(url: c.avatarImage, name: c.nickname ?? "用户", size: 26)
                            Text(c.nickname ?? "用户").font(.system(size: 13)).foregroundColor(CC.text)
                            Spacer()
                            Text(String(format: "¥%.2f", (c.amount ?? 0) / 100))
                                .font(.system(size: 13)).foregroundColor(CC.text2)
                        }
                    }
                }
                .padding(14)
                .background(CC.card)
                .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(CC.bg)
        .task { await load() }
    }

    private func load() async {
        do { packet = try await CCAPI.shared.packet(id: packetId) }
        catch { engine.toast = error.localizedDescription }
    }

    private func open() {
        busy = true
        Task {
            do {
                let r = try await CCAPI.shared.openPacket(id: packetId)
                packet = r.packet ?? packet
                openedAmount = r.amount
                if let b = r.balance { engine.applyBalance(b) }
                engine.toast = "已放入零钱"
                onDone()
            } catch { engine.toast = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 转账详情

@MainActor
struct TransferDetailSheet: View {
    @EnvironmentObject private var engine: SyncEngine
    var transferId: String
    var onDone: () -> Void

    @State private var info: CCTransferInfo? = nil
    @State private var busy = false

    private var statusText: String {
        switch info?.status {
        case "accepted": return "已收款"
        case "returned": return "已退回"
        case "expired": return "已过期"
        default: return "待收款"
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                CCIconView("i-transfer", size: 20, color: .white)
                    .font(.system(size: 30)).foregroundColor(.white)
                Text(String(format: "¥%.2f", (info?.amount ?? 0) / 100))
                    .font(.system(size: 28, weight: .bold)).foregroundColor(.white)
                Text(info?.note ?? "转账").font(.system(size: 12)).foregroundColor(.white.opacity(0.85))
                Text(statusText).font(.system(size: 11)).foregroundColor(.white.opacity(0.8))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(CC.green)
            .clipShape(RoundedRectangle(cornerRadius: CC.rLg, style: .continuous))

            if info?.isReceiver == true && info?.status == "pending" {
                Button {
                    act(accept: true)
                } label: {
                    Text("确认收款")
                        .font(.system(size: 16, weight: .medium)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(CC.green)
                        .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                }
                .disabled(busy)
            }
            if info?.isSender == true && info?.status == "pending" {
                Button {
                    act(accept: false)
                } label: {
                    Text("退回转账")
                        .font(.system(size: 16, weight: .medium)).foregroundColor(CC.danger)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(CC.danger.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: CC.rMd, style: .continuous))
                }
                .disabled(busy)
            }
            if let at = info?.createdAt, at > 0 {
                Text("发起时间：\(CCTime.full(at))").font(.system(size: 11)).foregroundColor(CC.text3)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(CC.bg)
        .task { await load() }
    }

    private func load() async {
        do { info = try await CCAPI.shared.transfer(id: transferId) }
        catch { engine.toast = error.localizedDescription }
    }

    private func act(accept: Bool) {
        busy = true
        Task {
            do {
                let r = accept ? try await CCAPI.shared.acceptTransfer(id: transferId)
                               : try await CCAPI.shared.returnTransfer(id: transferId)
                info = r.transfer ?? info
                if let b = r.balance { engine.applyBalance(b) }
                engine.toast = accept ? "已收款" : "已退回"
                onDone()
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
                    if keyword.isEmpty {
                        Text("搜索好友昵称 / CC 号\n也可以输入关键词，查找聊天记录")
                            .font(.system(size: 13)).foregroundColor(CC.text3)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 46)
                    } else {
                        if !friendHits.isEmpty {
                            sectionHead("好友")
                            ForEach(friendHits) { f in
                                Button { nav.push(.profile(f.id)) } label: {
                                    HStack(spacing: 12) {
                                        CCAvatar(url: f.avatarImage, name: f.displayName, size: 42)
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 5) {
                                                hlText(f.displayName, keyword)
                                                    .font(.system(size: 15.5, weight: .medium))
                                                if f.official { CCOfficialTag() }
                                            }
                                            Text("CC号：" + (f.account ?? "—"))
                                                .font(.system(size: 12)).foregroundColor(CC.text3)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 14).padding(.vertical, 9)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(CCRowButtonStyle())
                                CCDivider().padding(.leading, 68)
                            }
                        }
                        sectionHead("聊天记录" + (hits.isEmpty ? "" : "（\(hits.count)）"))
                        if busy {
                            HStack(spacing: 8) {
                                ProgressView().scaleEffect(0.7)
                                Text("正在搜索聊天记录…").font(.system(size: 13)).foregroundColor(CC.text3)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 26)
                        } else if hits.isEmpty {
                            Text(friendHits.isEmpty
                                 ? "没有找到「" + keyword + "」相关的好友或聊天记录"
                                 : "聊天记录里没有匹配内容")
                                .font(.system(size: 13)).foregroundColor(CC.text3)
                                .frame(maxWidth: .infinity).padding(.top, 26)
                        } else {
                            ForEach(hits) { h in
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
                                                if let at = h.createdAt {
                                                    Text(CCTime.short(at))
                                                        .font(.system(size: 11)).foregroundColor(CC.text3)
                                                }
                                            }
                                            hlText(h.text ?? "[非文本消息]", keyword)
                                                .font(.system(size: 13)).foregroundColor(CC.text2)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                        }
                                    }
                                    .padding(.horizontal, 14).padding(.vertical, 9)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(CCRowButtonStyle())
                                CCDivider().padding(.leading, 68)
                            }
                        }
                    }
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
