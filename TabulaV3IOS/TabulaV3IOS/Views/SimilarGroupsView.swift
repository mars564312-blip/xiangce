import SwiftUI

/// 相似照片分组列表（减法风格 + Slidebox 式取舍）
struct SimilarGroupsView: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    var body: some View {
        content
            .appCanvas()
            .navigationTitle("相似照片")
            .navigationBarTitleDisplayMode(.large)
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.similarGroups.isEmpty {
            ContentUnavailableView("没有发现相似照片", systemImage: "square.on.square")
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(viewModel.similarGroups) { group in
                        NavigationLink(value: group.id) {
                            SimilarGroupRow(group: group)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .navigationDestination(for: String.self) { groupID in
                if let group = viewModel.similarGroups.first(where: { $0.id == groupID }) {
                    SimilarGroupCompareView(group: group)
                }
            }
        }
    }

    private func durationLabel(_ ms: Int64) -> String {
        let minutes = ms / 60_000
        return minutes < 1 ? "1分钟内" : "\(minutes)分钟内"
    }
}

private struct SimilarGroupRow: View {
    let group: SimilarGroup

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppTheme.clover.opacity(0.10))
                Image(systemName: "square.on.square")
                    .font(.title3)
                    .foregroundStyle(AppTheme.clover)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text("\(group.size) 张相似照片")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.ink)
                Text("拍摄于\(durationLabel(group.durationMs))")
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.muted)
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func durationLabel(_ ms: Int64) -> String {
        let minutes = ms / 60_000
        return minutes < 1 ? "1分钟内" : "\(minutes)分钟内"
    }
}

// MARK: - 相似组对比取舍

private struct SimilarGroupCompareView: View {
    let group: SimilarGroup
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Set<String> = []
    @State private var showingConfirm = false

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 8)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(group.images) { image in
                    ZStack(alignment: .topTrailing) {
                        ThumbnailView(identifier: image.assetIdentifier)
                            .aspectRatio(1, contentMode: .fill)
                            .clipShape(RoundedRectangle(cornerRadius: 12))

                        if selected.contains(image.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.white, AppTheme.clover)
                                .padding(8)
                        }
                    }
                    .onTapGesture {
                        if selected.contains(image.id) {
                            selected.remove(image.id)
                        } else {
                            selected.insert(image.id)
                        }
                    }
                }
            }
            .padding(12)
        }
        .appCanvas()
        .navigationTitle("\(group.size) 张对比")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("全选") {
                    let all = Set(group.images.dropLast().map(\.id))
                    selected = selected.count == all.count ? [] : all
                }
                .foregroundStyle(AppTheme.clover)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if !selected.isEmpty {
                    Text("已选 \(selected.count) 张 · 至少保留 1 张")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                }
                HStack(spacing: 12) {
                    Button {
                        selected.removeAll()
                    } label: {
                        Label("取消", systemImage: "xmark")
                    }
                    .buttonStyle(.bordered)
                    .disabled(selected.isEmpty)

                    Button(role: .destructive) {
                        showingConfirm = true
                    } label: {
                        Label(selected.isEmpty ? "保留这张，删除其余" : "删除所选 \(selected.count) 张", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .background(.ultraThinMaterial)
        }
        .alert("确认删除", isPresented: $showingConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                let ids = selected.isEmpty
                    ? group.images.dropFirst().map(\.id)
                    : Array(selected)
                Task {
                    await viewModel.deleteImages(ids)
                    dismiss()
                }
            }
        } message: {
            Text("照片将移入「最近删除」，30 天内可恢复。每组至少保留 1 张。")
        }
    }
}
