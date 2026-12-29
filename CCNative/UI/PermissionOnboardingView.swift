import SwiftUI
import UIKit

/// 首启权限引导：先用一句话说清「为什么要」，再弹系统授权框。
/// Apple 审查和用户接受度都靠这一步——直接弹系统框很容易被拒。
@MainActor
struct PermissionOnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var requesting = false
    @State private var denied = false

    var body: some View {
        VStack(spacing: 0) {
            header

            VStack(spacing: 14) {
                item(icon: "bell.badge.fill",
                     title: "新消息提醒",
                     desc: "有人给你发消息时，锁屏也能收到提醒；点通知直接进入对应聊天。",
                     highlight: true)
                item(icon: "photo.on.rectangle.angled",
                     title: "相册与相机",
                     desc: "只在你要发图片时向系统申请，平时不会读取你的相册。",
                     highlight: false)
                item(icon: "internaldrive.fill",
                     title: "聊天记录存本地",
                     desc: "消息、图片、头像都缓存在这台手机上，下次打开秒进，不用重新加载。",
                     highlight: false)
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 12)

            if denied {
                Text("系统里已关闭通知，可以到「设置 → CC → 通知」手动打开")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            VStack(spacing: 10) {
                Button {
                    Task { @MainActor in await ask() }
                } label: {
                    HStack(spacing: 8) {
                        if requesting { ProgressView().tint(.white).scaleEffect(0.85) }
                        Text(denied ? "去系统设置开启" : "开启消息通知")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(CCTheme.brand)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(requesting)

                Button("以后再说") {
                    CCConfig.onboardingDone = true
                    dismiss()
                }
                .font(.system(size: 13))
                .foregroundColor(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear { PushManager.shared.refreshStatus() }
    }

    private var header: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(CCTheme.brand.opacity(0.12)).frame(width: 66, height: 66)
                CCIconView("bell.and.waves.left.and.right.fill", size: 20)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundColor(CCTheme.brand)
            }
            Text("把提醒打开，消息不再错过")
                .font(.system(size: 19, weight: .semibold))
            Text("CC 需要两项系统权限，其它都可以稍后再开")
                .font(.system(size: 12.5))
                .foregroundColor(.secondary)
        }
        .padding(.top, 26)
        .padding(.bottom, 18)
    }

    private func item(icon: String, title: String, desc: String, highlight: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            CCIconView(icon, size: 22, color: CC.green)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(highlight ? CCTheme.brand : .secondary)
                .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14.5, weight: .medium))
                Text(desc).font(.system(size: 12.5)).foregroundColor(.secondary).lineSpacing(2)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground).opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func ask() async {
        if denied {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
            CCConfig.onboardingDone = true
            dismiss()
            return
        }
        requesting = true
        let ok = await PushManager.shared.requestPermission()
        requesting = false
        if ok {
            CCConfig.onboardingDone = true
            dismiss()
        } else {
            denied = true
        }
    }
}
