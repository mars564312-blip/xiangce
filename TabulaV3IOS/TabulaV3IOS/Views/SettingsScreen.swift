import SwiftUI

/// 设置页（统一减法风格：分组卡片 + 四叶草品牌）
struct SettingsScreen: View {
    @EnvironmentObject private var permission: PhotoPermissionManager
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                // 品牌区
                VStack(spacing: 12) {
                    CloverMark(size: 64)
                    Text("Tabula 相册整理")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.ink)
                    Text("少一点杂乱，多一点回忆")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

                // 整理
                VStack(spacing: 12) {
                    SectionTitle(text: "整理")
                    VStack(spacing: 0) {
                        NavigationLink {
                            SimilarGroupsView()
                        } label: {
                            settingRow(icon: "square.on.square.fill", title: "相似照片",
                                       value: "\(viewModel.similarGroups.count) 组", chevron: true)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(14)
                    .surfaceCard()
                }

                // 照片权限
                VStack(spacing: 12) {
                    SectionTitle(text: "照片权限")
                    VStack(spacing: 0) {
                        settingRow(
                            icon: permission.state.canReadPhotos ? "checkmark.shield.fill" : "shield.slash.fill",
                            title: "访问状态",
                            value: permission.state.canReadPhotos ? "已授权" : "未授权"
                        )
                        if permission.state == .limited {
                            Button("选择更多照片") { permission.presentLimitedLibraryPicker() }
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.clover)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 36)
                                .padding(.top, 8)
                        }
                    }
                    .padding(14)
                    .surfaceCard()
                }

                // 数据
                VStack(spacing: 12) {
                    SectionTitle(text: "数据")
                    VStack(spacing: 0) {
                        Button(role: .destructive) {
                            ImageHashCache.shared.removeAll()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "trash")
                                    .font(.body)
                                    .frame(width: 24)
                                Text("清除哈希缓存")
                                    .font(.subheadline)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(14)
                    .surfaceCard()
                }

                Text("Version 3.3.3")
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
            }
            .padding(.horizontal, AppTheme.pad)
            .padding(.bottom, 32)
        }
        .appCanvas()
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.large)
    }

    private func settingRow(icon: String, title: String, value: String, chevron: Bool = false) -> some View {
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
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.muted)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .contentShape(Rectangle())
    }
}
