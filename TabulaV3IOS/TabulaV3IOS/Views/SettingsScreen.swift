import SwiftUI

/// 设置页（减法风格：分组卡片 + 充足留白）
struct SettingsScreen: View {
    @EnvironmentObject private var permission: PhotoPermissionManager
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // 顶部品牌区
                VStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22)
                            .fill(AppTheme.clover.opacity(0.12))
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 34, weight: .light))
                            .foregroundStyle(AppTheme.clover)
                    }
                    .frame(width: 72, height: 72)

                    Text("减法相册")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.ink)
                    Text("Tabula · 让整理变简单")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 12)

                // 权限
                settingsGroup("照片权限") {
                    settingRow(
                        icon: permission.state.canReadPhotos ? "checkmark.shield.fill" : "shield.slash.fill",
                        title: "访问状态",
                        value: permission.state.canReadPhotos ? "已授权" : "未授权"
                    )
                    if permission.state == .limited {
                        Button("选择更多照片") { permission.presentLimitedLibraryPicker() }
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.clover)
                            .padding(.leading, 44)
                    }
                }

                // 整理
                settingsGroup("整理") {
                    NavigationLink {
                        SimilarGroupsView()
                    } label: {
                        HStack {
                            settingRowContent(icon: "square.on.square.fill", title: "相似照片", value: "\(viewModel.similarGroups.count) 组")
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.muted)
                        }
                    }
                    .buttonStyle(.plain)
                }

                // 数据
                settingsGroup("数据") {
                    Button(role: .destructive) {
                        ImageHashCache.shared.removeAll()
                    } label: {
                        settingRowContent(icon: "trash", title: "清除哈希缓存", value: "")
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                }

                Text("Tabula V3 · version 3.3.3")
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .appCanvas()
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.large)
    }

    @ViewBuilder
    private func settingsGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.muted)
                .textCase(.uppercase)
                .padding(.leading, 4)
            VStack(spacing: 0) { content() }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private func settingRow(icon: String, title: String, value: String) -> some View {
        settingRowContent(icon: icon, title: title, value: value)
    }

    private func settingRowContent(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(AppTheme.clover)
                .frame(width: 24)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppTheme.ink)
            Spacer()
            if !value.isEmpty {
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
