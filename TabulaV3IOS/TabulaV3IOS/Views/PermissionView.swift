import SwiftUI

/// 权限申请 / 被拒引导页（减法风格 Onboarding）
struct PermissionView: View {
    @EnvironmentObject private var permission: PhotoPermissionManager

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            // 四叶草花标记
            ZStack {
                Circle()
                    .fill(AppTheme.clover.opacity(0.10))
                    .frame(width: 132, height: 132)
                HStack(spacing: -14) {
                    Image(systemName: "heart.fill").font(.system(size: 34))
                    Image(systemName: "heart.fill").font(.system(size: 34))
                }
                .foregroundStyle(AppTheme.clover)
            }

            VStack(spacing: 10) {
                Text("减法相册")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(AppTheme.ink)
                Text("少一点杂乱，多一点回忆")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.muted)
            }

            Text(permission.state == .denied || permission.state == .restricted
                 ? "需要在系统设置中开启照片访问权限，才能整理你的照片。"
                 : "需要访问照片库，才能帮你快速归类整理。\n所有照片都在本机处理，不会上传。")
                .font(.body)
                .foregroundStyle(AppTheme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)

            Button {
                if permission.state.needsPrompt {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    UIApplication.shared.open(url)
                } else {
                    Task { await permission.request() }
                }
            } label: {
                Text(permission.state.needsPrompt ? "前往系统设置" : "允许访问照片")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.clover)
            .controlSize(.large)
            .padding(.horizontal, 40)

            Spacer()
        }
        .appCanvas()
    }
}
