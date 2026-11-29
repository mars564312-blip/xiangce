import SwiftUI

/// 相似照片分组列表（对应 Android 推荐/相似检测界面）
/// Slidebox 式取舍：进入分组可勾选要删的照片，或"保留这张、删除其余"。
struct SimilarGroupsView: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    var body: some View {
        Group {
            if viewModel.similarGroups.isEmpty {
                ContentUnavailableView("没有发现相似照片", systemImage: "square.on.square")
            } else {
                List(viewModel.similarGroups) { group in
                    NavigationLink {
                        SimilarGroupCompareView(group: group)
                    } label: {
                        HStack {
                            Image(systemName: "square.on.square")
                                .foregroundStyle(.accentColor)
                            Text("\(group.size) 张相似照片")
                            Spacer()
                            Text(durationLabel(group.durationMs)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("相似照片")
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

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 6)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(group.images) { image in
                    ZStack(alignment: .topTrailing) {
                        ThumbnailView(identifier: image.assetIdentifier)
                            .aspectRatio(1, contentMode: .fill)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                        if selected.contains(image.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.white, .blue)
                                .padding(6)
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
            .padding(6)
        }
        .navigationTitle("\(group.size) 张对比")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("全选") {
                    // 至少保留一张，全选时留最后一张不勾
                    let all = Set(group.images.dropLast().map(\.id))
                    selected = selected.count == all.count ? [] : all
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if !selected.isEmpty {
                    Text("已选 \(selected.count) 张 · 至少保留 1 张")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Button {
                        // 保留每张照片本身不删：清空勾选即可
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
            .background(.bar)
        }
        .alert("确认删除", isPresented: $showingConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                let ids = selected.isEmpty
                    ? group.images.dropFirst().map(\.id)   // 默认保留第一张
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
