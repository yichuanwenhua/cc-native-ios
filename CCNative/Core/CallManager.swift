import Foundation
import AVFoundation
import AudioToolbox
import Combine
import WebRTC

/// 语音通话（对应网页版 vcall）：
/// 信令走既有服务端 `/calls/start` 与 `/calls/signal`，媒体是 WebRTC 点对点音频。
@MainActor
final class CallManager: NSObject, ObservableObject {
    static let shared = CallManager()

    enum Phase: Equatable {
        case idle
        case outgoing          // 呼叫中
        case incoming          // 来电
        case active            // 通话中
        case ended             // 已结束（短暂提示后回 idle）
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var peer: CCUser?
    @Published private(set) var callId: String = ""
    @Published private(set) var startedAt: Date?
    @Published var muted = false
    @Published var minimized = false
    @Published private(set) var endReason: String = ""
    @Published private(set) var connecting = false

    private var factory: RTCPeerConnectionFactory?
    private var pc: RTCPeerConnection?
    private var audioTrack: RTCAudioTrack?
    private var pendingOffer: String?
    private var pendingIce: [RTCIceCandidate] = []
    private var localIce: [(sdp: String, mid: String?, idx: Int32)] = []
    private var remoteSet = false
    private var ringTimer: Timer?
    private var endTimer: Timer?

    // MARK: 发起

    func start(with user: CCUser) {
        guard phase == .idle || phase == .ended else { return }
        peer = user
        callId = ""
        endReason = ""
        startedAt = nil
        minimized = false
        muted = false
        connecting = true
        phase = .outgoing
        prepareAudio()
        makePeer()
        guard let pc else { connecting = false; return }
        let constraints = RTCMediaConstraints(mandatoryConstraints: ["OfferToReceiveAudio": "true"],
                                              optionalConstraints: nil)
        pc.offer(for: constraints) { [weak self] sdp, err in
            guard let self, let sdp, err == nil else { return }
            Task { @MainActor in
                guard let pc = self.pc else { return }
                pc.setLocalDescription(sdp) { _ in }
                do {
                    let r = try await CCAPI.shared.callStart(to: user.id, offer: sdp.sdp)
                    self.callId = r.callId
                    self.connecting = false
                    self.applyIceCC(r.ice)
                } catch {
                    self.finish("呼叫失败：" + error.localizedDescription)
                }
            }
        }
    }

    // MARK: 来电

    func onIncoming(callId: String, from: CCUser?, offer: String?, ice: CCAny?) {
        guard phase == .idle || phase == .ended else {
            // 忙线：自动回 busy
            if callId != self.callId { Task { try? await CCAPI.shared.callSignal(callId: callId, kind: "busy") } }
            return
        }
        self.callId = callId
        peer = from
        pendingOffer = offer
        pendingIce = []
        endReason = ""
        startedAt = nil
        minimized = false
        muted = false
        phase = .incoming
        applyIceCC(ice)
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }

    func accept() {
        guard phase == .incoming, !callId.isEmpty else { return }
        connecting = true
        prepareAudio()
        makePeer()
        Task {
            try? await CCAPI.shared.callSignal(callId: callId, kind: "accept")
            guard let pc = self.pc else { return }
            if let offer = pendingOffer {
                let desc = RTCSessionDescription(type: .offer, sdp: offer)
                pc.setRemoteDescription(desc) { [weak self] err in
                    guard let self, err == nil else { return }
                    self.remoteSet = true
                    self.flushIce()
                    let c = RTCMediaConstraints(mandatoryConstraints: ["OfferToReceiveAudio": "true"],
                                                optionalConstraints: nil)
                    pc.answer(for: c) { sdp, _ in
                        guard let sdp else { return }
                        pc.setLocalDescription(sdp) { _ in
                            Task { try? await CCAPI.shared.callSignal(callId: self.callId, kind: "answer",
                                                                     payload: ["type": "answer", "sdp": sdp.sdp]) }
                        }
                    }
                }
            } else {
                // 对端没带 offer：我这边补一个
                let c = RTCMediaConstraints(mandatoryConstraints: ["OfferToReceiveAudio": "true"],
                                            optionalConstraints: nil)
                pc.offer(for: c) { sdp, _ in
                    guard let sdp else { return }
                    pc.setLocalDescription(sdp) { _ in
                        Task { try? await CCAPI.shared.callSignal(callId: self.callId, kind: "offer",
                                                                 payload: ["type": "offer", "sdp": sdp.sdp]) }
                    }
                }
            }
            await MainActor.run {
                self.connecting = false
                self.phase = .active
                self.startedAt = Date()
            }
        }
    }

    func reject() {
        let id = callId
        Task { if !id.isEmpty { try? await CCAPI.shared.callSignal(callId: id, kind: "reject") } }
        finish("已拒绝")
    }

    func hangup() {
        let id = callId
        Task { if !id.isEmpty { try? await CCAPI.shared.callSignal(callId: id, kind: "hangup") } }
        finish("通话已结束")
    }

    func toggleMute() {
        muted.toggle()
        audioTrack?.isEnabled = !muted
    }

    // MARK: 信令回调（由 SyncEngine 的 SSE 'call' 事件转进来）

    func onSignal(_ obj: [String: Any]) {
        let kind = (obj["kind"] as? String) ?? ""
        let id = (obj["callId"] as? String) ?? ""
        switch kind {
        case "ring":
            let from = decodeUser(obj["from"])
            let iceAny: CCAny? = (obj["ice"].flatMap { v -> CCAny? in
                guard JSONSerialization.isValidJSONObject(v),
                      let d = try? JSONSerialization.data(withJSONObject: v) else { return nil }
                return try? JSONDecoder().decode(CCAny.self, from: d)
            })
            onIncoming(callId: id, from: from, offer: obj["offer"] as? String, ice: iceAny)
        case "accept":
            phase = .active
            startedAt = Date()
            connecting = false
        case "answer":
            guard let payload = obj["payload"] as? [String: Any],
                  let sdp = payload["sdp"] as? String, let pc else { return }
            pc.setRemoteDescription(RTCSessionDescription(type: .answer, sdp: sdp)) { [weak self] _ in
                Task { @MainActor in
                    self?.remoteSet = true
                    self?.flushIce()
                }
            }
        case "offer":
            guard let payload = obj["payload"] as? [String: Any],
                  let sdp = payload["sdp"] as? String, let pc else { return }
            pc.setRemoteDescription(RTCSessionDescription(type: .offer, sdp: sdp)) { [weak self] err in
                guard let self, err == nil else { return }
                Task { @MainActor in
                    self.remoteSet = true
                    self.flushIce()
                    let c = RTCMediaConstraints(mandatoryConstraints: ["OfferToReceiveAudio": "true"],
                                                optionalConstraints: nil)
                    pc.answer(for: c) { ans, _ in
                        guard let ans else { return }
                        pc.setLocalDescription(ans) { _ in
                            Task { try? await CCAPI.shared.callSignal(callId: self.callId, kind: "answer",
                                                                     payload: ["type": "answer", "sdp": ans.sdp]) }
                        }
                    }
                }
            }
        case "ice":
            guard let payload = obj["payload"] as? [String: Any],
                  let sdp = payload["candidate"] as? String else { return }
            let mid = payload["sdpMid"] as? String
            let idx = Int32((payload["sdpMLineIndex"] as? Int) ?? 0)
            let cand = RTCIceCandidate(sdp: sdp, sdpMLineIndex: idx, sdpMid: mid)
            if remoteSet { pc?.add(cand) } else { pendingIce.append(cand) }
        case "reject":
            finish(peer?.displayName == nil ? "对方已拒绝" : "对方已拒绝")
        case "busy":
            finish("对方正在通话中")
        case "hangup":
            finish("对方已挂断")
        case "timeout":
            finish("对方无应答")
        default:
            break
        }
    }

    // MARK: 内部

    private func makePeer() {
        if factory == nil {
            RTCInitializeSSL()
            factory = RTCPeerConnectionFactory()
        }
        guard let factory else { return }
        let cfg = RTCConfiguration()
        cfg.sdpSemantics = .unifiedPlan
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        pc = factory.peerConnection(with: cfg, constraints: constraints, delegate: self)
        guard let pc else { return }
        let audioConstraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        let source = factory.audioSource(with: audioConstraints)
        let track = factory.audioTrack(with: source, trackId: "cc-audio0")
        audioTrack = track
        pc.add(track, streamIds: ["cc-stream"])
    }

    private func prepareAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .voiceChat,
                                 options: [.allowBluetooth, .allowBluetoothA2DP, .defaultToSpeaker])
        try? session.setActive(true)
    }

    private func releaseAudio() {
        pc?.close()
        pc = nil
        audioTrack = nil
        remoteSet = false
        pendingIce = []
        localIce = []
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// 服务端 /calls/start 返回的 ice 是 [{urls:[...],username,credential}]，这里转成 RTCIceServer
    private func applyIceCC(_ ice: CCAny?) {
        guard let list = ice?.arrayValue, let pc else { return }
        var servers: [RTCIceServer] = []
        for item in list {
            guard let obj = item.objectValue else { continue }
            var urls: [String] = []
            if let arr = obj["urls"]?.arrayValue { urls = arr.compactMap { $0.stringValue } }
            else if let one = obj["urls"]?.stringValue { urls = [one] }
            guard !urls.isEmpty else { continue }
            servers.append(RTCIceServer(urlStrings: urls,
                                        username: obj["username"]?.stringValue,
                                        credential: obj["credential"]?.stringValue))
        }
        guard !servers.isEmpty else { return }
        let cfg = RTCConfiguration()
        cfg.sdpSemantics = .unifiedPlan
        cfg.iceServers = servers
        pc.setConfiguration(cfg)
    }

    private func flushIce() {
        guard let pc else { return }
        for c in pendingIce { pc.add(c) }
        pendingIce = []
    }

    private func sendLocalIce(_ c: RTCIceCandidate) {
        let payload: [String: Any] = ["candidate": c.sdp,
                                      "sdpMid": c.sdpMid ?? "",
                                      "sdpMLineIndex": Int(c.sdpMLineIndex)]
        let id = callId
        guard !id.isEmpty else {
            localIce.append((c.sdp, c.sdpMid, c.sdpMLineIndex))
            return
        }
        Task { try? await CCAPI.shared.callSignal(callId: id, kind: "ice", payload: payload) }
    }

    func finish(_ reason: String) {
        endReason = reason
        ringTimer?.invalidate()
        ringTimer = nil
        releaseAudio()
        if phase != .idle {
            phase = .ended
            endTimer?.invalidate()
            endTimer = Timer.scheduledTimer(withTimeInterval: 1.6, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    self?.phase = .idle
                    self?.startedAt = nil
                    self?.callId = ""
                    self?.peer = nil
                }
            }
        }
    }

    var clock: String {
        guard let startedAt else { return "00:00" }
        let s = max(0, Int(Date().timeIntervalSince(startedAt)))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func decodeUser(_ any: Any?) -> CCUser? {
        guard let obj = any, JSONSerialization.isValidJSONObject(obj),
              let d = try? JSONSerialization.data(withJSONObject: obj) else { return nil }
        return try? JSONDecoder().decode(CCUser.self, from: d)
    }
}

// MARK: - WebRTC 委托

extension CallManager: RTCPeerConnectionDelegate {
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}
    nonisolated func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        guard newState == .connected || newState == .completed else { return }
        Task { @MainActor in
            if CallManager.shared.phase == .outgoing {
                CallManager.shared.startedAt = Date()
                CallManager.shared.phaseIsActive()
            }
        }
    }
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
        Task { @MainActor in CallManager.shared.handleLocalCandidate(candidate) }
    }
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {}
    nonisolated func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {}
}

extension CallManager {
    fileprivate func phaseIsActive() {
        phase = .active
        connecting = false
    }

    fileprivate func handleLocalCandidate(_ c: RTCIceCandidate) {
        sendLocalIce(c)
    }
}

// MARK: - 接口

struct CCCallStartResp: Decodable {
    var callId: String
    var ringMs: Int?
    var ice: CCAny?
}

extension CCAPI {
    func callStart(to: String, offer: String?) async throws -> CCCallStartResp {
        var body: [String: Any] = ["to": to]
        if let offer { body["offer"] = offer }
        return try await call("/calls/start", method: "POST", body: body, as: CCCallStartResp.self)
    }

    func callSignal(callId: String, kind: String, payload: [String: Any]? = nil) async throws {
        var body: [String: Any] = ["callId": callId, "kind": kind]
        if let payload { body["payload"] = payload }
        let _: CCEmpty = try await call("/calls/signal", method: "POST", body: body, as: CCEmpty.self)
    }
}
