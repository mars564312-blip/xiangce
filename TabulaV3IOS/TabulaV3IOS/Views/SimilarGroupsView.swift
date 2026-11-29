import SwiftUI

/// 相似照片分组列表（统一减法风格 + Slidebox 式取舍）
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
            ContentUnavailableView {
                Label("没有发现相似照片", systemImage: "square.on.square")
            } description: {
                Text("当检测到时间接近、画面相似的照片时，会在这里分组显示")
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(viewModel.similarGroups) { group in
                        NavigationLink {
                            SimilarGroupCompareView(group: group)
                        } label: {
                            SimilarGroupRow(group: group)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, AppTheme.pad)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
    }
}

private struct SimilarGroupRow: View {
    let group: SimilarGroup

    var body: some View {
        HStack(spacing: 14) {
            // 三张叠放的缩略图预览
            ZStack {
                AppTheme.surface
                Image(systemName: "square.on.square")
                    .font(.title2)
                    .foregroundStyle(AppTheme.clover)
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                Text("\(group.size) 张相似照片")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.ink)
                Text("时间跨度 \(durationLabel(group.durationMs))")
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.muted)
        }
        .padding(14)
        .surfaceCard(corner: 16)
    }

    private func durationLabel(_ ms: Int64) -> String {
        let minutes = ms / 60_000
        return minutes < 1 ? "1 分钟内" : "约 \(minutes) 分钟"
    }
}

// MARK: - 相似组对比取舍

private struct SimilarGroupCompareView: View {
    let group: SimilarGroup
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Set<String> = []
    @State private var showingConfirm = false
    @State private var viewingImage: ImageFile?

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 10)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(group.images) { image in
                    ZStack(alignment: .topTrailing) {
                        ThumbnailView(identifier: image.assetIdentifier)
                            .aspectRatio(1, contentMode: .fill)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(selected.contains(image.id) ? AppTheme.clover : Color.clear, lineWidth: 3)
                            )

                        if selected.contains(image.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.white, AppTheme.clover)
                                .padding(8)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if selected.contains(image.id) {
                            selected.remove(image.id)
                        } else {
                            selected.insert(image.id)
                        }
                    }
                    .onLongPressGesture {
                        viewingImage = image
                    }
                }
            }
            .padding(AppTheme.pad)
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
                Text("点按勾选要删除的照片 · 长按查看大图")
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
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
                        Label(selected.isEmpty ? "保留一张，删除其余" : "删除所选 \(selected.count) 张", systemImage: "trash")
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
        .sheet(item: $viewingImage) { image in
            PhotoPreviewSheet(image: image)
        }
    }
}

/// 点击大图预览（可缩放）
private struct PhotoPreviewSheet: View {
    let image: ImageFile
    private let repository = PhotoLibraryRepository()
    @State private var full: UIImage?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.canvas.ignoresSafeArea()
                if let full {
                    ZoomableImageView(uiImage: full)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(image.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .task {
            let px = UIScreen.main.bounds.width * UIScreen.main.scale
            full = await repository.requestHighQualityImageAsync(
                for: image.assetIdentifier,
                targetSize: CGSize(width: px, height: px)
            )
        }
    }
}

/// 支持双击缩放 / 捏合的图视图
private struct ZoomableImageView: View {
    let uiImage: UIImage
    @State private var scale: CGFloat = 1

    var body: some View {
        Image(uiImage: uiImage)
            .resizable()
            .scaledToFit()
            .scaleEffect(scale)
            .gesture(
                TapGesture(count: 2).onEnded {
                    withAnimation { scale = scale > 1 ? 1 : 2.5 }
                }
            )
            .gesture(
                MagnificationGesture()
                    .onChanged { scale = $0 }
                    .onEnded { _ in
                        withAnimation {
                            scale = min(max(scale, 1), 4)
                        }
                    }
            )
    }
}
