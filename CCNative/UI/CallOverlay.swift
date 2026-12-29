import SwiftUI

// MARK: - 语音通话全屏层（对齐网页版 .call-layer / .call-card）

struct CallLayerView: View {
    @ObservedObject var call: CallManager

    var body: some View {
        ZStack {
            // 背景：墨绿顶光 + 近黑渐变
            LinearGradient(colors: [Color(hexInt: 0x091410), Color(hexInt: 0x050B09)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            RadialGradient(colors: [Color(hexInt: 0x2E8060).opacity(0.42), .clear],
                           center: UnitPoint(x: 0.5, y: -0.06),
                           startRadius: 0, endRadius: 420)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Text(kicker)
                    .font(.system(size: 11.5, weight: .medium))
                    .kerning(2.4)
                    .foregroundColor(.white.opacity(0.46))
                    .padding(.top, 12)

                Spacer(minLength: 0)

                face
                Text(call.peer?.displayName ?? "好友")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.top, 22)
                    .lineLimit(1)

                subLine
                    .padding(.top, 9)

                Spacer(minLength: 0)

                actions
                    .padding(.bottom, 6)
            }
            .frame(maxWidth: 380)
            .padding(.horizontal, 22)
        }
    }

    private var kicker: String {
        switch call.phase {
        case .incoming: return "语音通话邀请"
        case .outgoing: return "语音通话"
        case .active: return "语音通话中"
        case .ended: return "语音通话"
        default: return ""
        }
    }

    private var face: some View {
        ZStack {
            if call.phase == .incoming || call.phase == .outgoing {
                CallWaveRing(delay: 0)
                CallWaveRing(delay: 1.3)
            }
            CCAvatar(url: call.peer?.avatarImage, name: call.peer?.displayName ?? "好友", size: 118, radius: 59)
                .overlay(Circle().stroke(Color.white.opacity(0.08), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.7), radius: 26, y: 22)
        }
        .frame(width: 132, height: 132)
    }

    @ViewBuilder private var subLine: some View {
        switch call.phase {
        case .incoming:
            Text("邀请你语音通话")
                .font(.system(size: 13.5)).foregroundColor(.white.opacity(0.62))
        case .outgoing:
            HStack(spacing: 5) {
                Text("正在呼叫").font(.system(size: 13.5)).foregroundColor(.white.opacity(0.62))
                CallDots()
            }
        case .active:
            Text(call.clock)
                .font(.system(size: 31, weight: .semibold))
                .monospacedDigit()
                .kerning(1.2)
                .foregroundColor(.white)
                .padding(.top, 5)
        case .ended:
            Text(call.endReason.isEmpty ? "通话已结束" : call.endReason)
                .font(.system(size: 13.5)).foregroundColor(.white.opacity(0.62))
        default:
            EmptyView()
        }
    }

    @ViewBuilder private var actions: some View {
        switch call.phase {
        case .incoming:
            HStack(spacing: 30) {
                callButton(icon: "i-phone", label: "拒绝", kind: .end, rotate: 135) { call.reject() }
                callButton(icon: "i-phone", label: "接听", kind: .ok) { call.accept() }
            }
        case .outgoing:
            callButton(icon: "i-phone", label: "取消", kind: .end, rotate: 135) { call.hangup() }
        case .active:
            HStack(spacing: 20) {
                callButton(icon: "i-mic", label: call.muted ? "已静音" : "静音",
                           kind: call.muted ? .ghostOn : .ghost) { call.toggleMute() }
                callButton(icon: "i-phone", label: "挂断", kind: .end, rotate: 135) { call.hangup() }
                callButton(icon: "i-chevron-down", label: "收起", kind: .ghost) { call.minimized = true }
            }
        default:
            EmptyView()
        }
    }

    enum BtnKind { case end, ok, ghost, ghostOn }

    private func callButton(icon: String, label: String, kind: BtnKind,
                            rotate: Double = 0, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 9) {
                ZStack {
                    switch kind {
                    case .end:
                        LinearGradient(colors: [Color(hexInt: 0xFF6257), Color(hexInt: 0xE2372C)],
                                       startPoint: .top, endPoint: .bottom)
                            .clipShape(Circle())
                            .shadow(color: Color(hexInt: 0xE2372C).opacity(0.62), radius: 16, y: 14)
                    case .ok:
                        LinearGradient(colors: [Color(hexInt: 0x34E084), Color(hexInt: 0x06B357)],
                                       startPoint: .top, endPoint: .bottom)
                            .clipShape(Circle())
                            .shadow(color: Color(hexInt: 0x06B357).opacity(0.6), radius: 16, y: 14)
                    case .ghost:
                        Color.white.opacity(0.12).clipShape(Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.14), lineWidth: 1))
                    case .ghostOn:
                        Color.white.clipShape(Circle())
                            .overlay(
                                Rectangle().fill(Color(hexInt: 0x15181A))
                                    .frame(width: 30, height: 2).rotationEffect(.degrees(-42))
                            )
                    }
                    CCIconView(icon, size: 26,
                               color: (kind == .ghostOn) ? Color(hexInt: 0x15181A) : .white)
                        .rotationEffect(.degrees(rotate))
                }
                .frame(width: kind == .ghost || kind == .ghostOn ? 56 : 64,
                       height: kind == .ghost || kind == .ghostOn ? 56 : 64)

                Text(label).font(.system(size: 11.5)).foregroundColor(.white.opacity(0.66))
            }
        }
        .buttonStyle(CallButtonStyle())
    }
}

private struct CallButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

/// 扩散波纹（网页版 .call-wave 动画）
private struct CallWaveRing: View {
    var delay: Double
    @State private var animate = false

    var body: some View {
        Circle()
            .stroke(Color(hexInt: 0x48E69C).opacity(animate ? 0 : 0.46), lineWidth: 1.5)
            .background(Circle().fill(Color(hexInt: 0x40E294).opacity(animate ? 0 : 0.14)))
            .frame(width: 132, height: 132)
            .scaleEffect(animate ? 1.75 : 1)
            .opacity(animate ? 0 : 0.7)
            .animation(.easeOut(duration: 1.9).repeatForever(autoreverses: false).delay(delay),
                       value: animate)
            .onAppear { animate = true }
    }
}

/// 「正在呼叫」的三点跳动
private struct CallDots: View {
    @State private var on = false

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { i in
                Circle().fill(Color.white.opacity(on ? 1 : 0.3))
                    .frame(width: 4, height: 4)
                    .offset(y: on ? -2 : 0)
                    .animation(.easeInOut(duration: 0.4)
                        .repeatForever(autoreverses: true)
                        .delay(Double(i) * 0.16), value: on)
            }
        }
        .onAppear { on = true }
    }
}

// MARK: - 收起后的悬浮窗（网页版 .call-mini，可拖动）

struct CallMiniBar: View {
    @ObservedObject var call: CallManager
    @State private var pos: CGSize = .zero
    @State private var dragStart: CGSize = .zero

    var body: some View {
        HStack(spacing: 8) {
            CCAvatar(url: call.peer?.avatarImage, name: call.peer?.displayName ?? "好友", size: 28, radius: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(call.peer?.displayName ?? "通话中")
                    .font(.system(size: 11.5, weight: .semibold)).foregroundColor(.white)
                    .lineLimit(1)
                Text(call.clock).font(.system(size: 10.5)).monospacedDigit()
                    .foregroundColor(.white.opacity(0.66))
            }
            Button { call.hangup() } label: {
                CCIconView("i-phone", size: 13, color: .white)
                    .rotationEffect(.degrees(135))
                    .frame(width: 26, height: 26)
                    .background(Color(hexInt: 0xE2372C))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 5).padding(.trailing, 6).padding(.vertical, 5)
        .background(Color(hexInt: 0x101412).opacity(0.84))
        .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
        .clipShape(Capsule())
        .shadow(color: Color.black.opacity(0.6), radius: 17, y: 14)
        .offset(pos)
        .gesture(
            DragGesture()
                .onChanged { v in pos = CGSize(width: dragStart.width + v.translation.width,
                                               height: dragStart.height + v.translation.height) }
                .onEnded { _ in dragStart = pos }
        )
        .onTapGesture { call.minimized = false }
    }
}

// MARK: - 全局叠层

struct CallOverlayHost: View {
    @StateObject private var call = CallManager.shared

    var body: some View {
        ZStack {
            if call.phase != .idle && call.phase != .ended && !call.minimized {
                CallLayerView(call: call)
                    .transition(.opacity)
                    .zIndex(260)
            }
            if call.phase == .active && call.minimized {
                VStack {
                    HStack {
                        Spacer()
                        CallMiniBar(call: call)
                    }
                    .padding(.top, 64)
                    .padding(.trailing, 12)
                    Spacer()
                }
                .transition(.opacity)
                .zIndex(259)
            }
        }
        .animation(.easeInOut(duration: 0.24), value: call.minimized)
        .animation(.easeInOut(duration: 0.2), value: call.phase)
    }
}
