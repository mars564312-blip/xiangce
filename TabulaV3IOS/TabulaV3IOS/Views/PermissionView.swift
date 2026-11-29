import SwiftUI

/// 权限申请 / 被拒引导页（统一四叶草品牌）
struct PermissionView: View {
    @EnvironmentObject private var permission: PhotoPermissionManager

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            CloverMark(size: 110)

            VStack(spacing: 10) {
                Text("Tabula 相册整理")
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
            .tint(AppTheme.cloverDeep)
            .controlSize(.large)
            .padding(.horizontal, 40)

            Spacer()
        }
        .appCanvas()
    }
}
