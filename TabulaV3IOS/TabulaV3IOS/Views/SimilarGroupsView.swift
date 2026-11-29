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

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 12)]

    /// 实际要删除的 id（未手动勾选时为「除第一张外全部」）
    private var idsToDelete: [String] {
        selected.isEmpty ? group.images.dropFirst().map(\.id) : Array(selected)
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(group.images) { image in
                    CompareCell(
                        image: image,
                        isSelected: selected.contains(image.id),
                        isProtected: selected.isEmpty && image.id == group.images.first?.id
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.7)) {
                            if selected.contains(image.id) {
                                selected.remove(image.id)
                            } else {
                                selected.insert(image.id)
                            }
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
                    withAnimation { selected = selected.count == all.count ? [] : all }
                }
                .foregroundStyle(AppTheme.clover)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Text(selectionHint)
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
                    .multilineTextAlignment(.center)
                HStack(spacing: 12) {
                    Button {
                        withAnimation { selected.removeAll() }
                    } label: {
                        Label("取消", systemImage: "xmark")
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.cloverDeep)
                    .disabled(selected.isEmpty)

                    Button(role: .destructive) {
                        performDelete()
                    } label: {
                        Label(deleteButtonTitle, systemImage: "trash")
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
                Task {
                    await viewModel.deleteImages(idsToDelete)
                    dismiss()
                }
            }
        } message: {
            Text("将删除 \(idsToDelete.count) 张照片，移入「最近删除」，30 天内可恢复。每组至少保留 1 张。")
        }
        .sheet(item: $viewingImage) { image in
            PhotoPreviewSheet(image: image)
        }
    }

    private var selectionHint: String {
        if selected.isEmpty {
            return "绿色描边 = 将删除 · 点按勾选 · 长按看大图（默认保留第一张）"
        }
        return "已选 \(selected.count) 张（绿色描边）· 至少保留 1 张"
    }

    private var deleteButtonTitle: String {
        selected.isEmpty ? "保留一张，删除其余" : "删除所选 \(selected.count) 张"
    }

    private func performDelete() {
        if viewModel.swipeSettings.confirmBeforeDelete {
            showingConfirm = true
        } else {
            let ids = idsToDelete
            Task {
                await viewModel.deleteImages(ids)
                dismiss()
            }
        }
    }
}

/// 单个对比格：选中态用「深色遮罩 + 粗描边 + 大勾选角标 + 缩抬起」，未选中给空心圈提示
private struct CompareCell: View {
    let image: ImageFile
    let isSelected: Bool
    let isProtected: Bool

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ThumbnailView(identifier: image.assetIdentifier)
                .aspectRatio(1, contentMode: .fill)
                .overlay(isSelected ? Color.black.opacity(0.30) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(
                            isSelected ? AppTheme.cloverDeep : Color.white.opacity(0.35),
                            lineWidth: isSelected ? 4 : 1
                        )
                )
                .scaleEffect(isSelected ? 0.90 : 1)

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.white, AppTheme.cloverDeep)
                    .shadow(color: .black.opacity(0.25), radius: 3, x: 0, y: 1)
                    .padding(6)
            } else {
                Image(systemName: "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.35), radius: 2, x: 0, y: 1)
                    .padding(8)
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isSelected)
        .overlay(alignment: .bottomLeading) {
            if isProtected {
                Text("保留")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.clover, in: Capsule())
                    .padding(6)
            }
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
                        .foregroundStyle(AppTheme.clover)
                }
            }
        }
        .tint(AppTheme.cloverDeep)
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

// MARK: - 智能清理（截图 / 连拍 / 模糊照片）

/// 智能清理入口：三类可批量删除的照片
struct SmartCleanupView: View {
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel

    var body: some View {
        content
            .appCanvas()
            .navigationTitle("智能清理")
            .navigationBarTitleDisplayMode(.large)
            .task { await viewModel.scanSmartCleanup() }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isScanning {
            VStack(spacing: 14) {
                ProgressView()
                Text("正在扫描照片…")
                    .font(.caption)
                    .foregroundStyle(AppTheme.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(spacing: 22) {
                    cleanupCard(
                        icon: "camera.viewfinder",
                        title: "截图",
                        subtitle: "\(viewModel.screenshots.count) 张",
                        detail: "屏幕截图通常无需保留，可批量清理",
                        destination: AnyView(CleanupGridView(title: "截图", images: viewModel.screenshots))
                    )
                    cleanupCard(
                        icon: "square.stack.3d.up",
                        title: "连拍",
                        subtitle: "\(viewModel.burstGroups.count) 组 / \(viewModel.allBurstImages.count) 张",
                        detail: "同一组连拍里挑一张最好的，其余删除",
                        destination: AnyView(BurstCleanupView(groups: viewModel.burstGroups))
                    )
                    cleanupCard(
                        icon: "camera.aperture",
                        title: "可能模糊",
                        subtitle: "\(viewModel.blurryImages.count) 张",
                        detail: "画面不够清晰的照片（扫描前 400 张）",
                        destination: AnyView(CleanupGridView(title: "可能模糊", images: viewModel.blurryImages))
                    )
                }
                .padding(.horizontal, AppTheme.pad)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
    }

    private func cleanupCard(icon: String, title: String, subtitle: String, detail: String,
                             destination: AnyView) -> some View {
        NavigationLink { destination } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(AppTheme.clover)
                    .frame(width: 40)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.ink)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(AppTheme.muted)
                    }
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.muted)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.muted)
            }
            .padding(16)
            .surfaceCard(corner: 16)
        }
        .buttonStyle(.plain)
    }
}

/// 通用批量删除网格（截图 / 模糊共用）
private struct CleanupGridView: View {
    let title: String
    let images: [ImageFile]
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @State private var selected: Set<String> = []
    @State private var showingConfirm = false

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 12)]

    var body: some View {
        Group {
            if images.isEmpty {
                ContentUnavailableView {
                    Label("没有\(title)", systemImage: "checkmark.circle")
                } description: {
                    Text("这一类没有需要清理的照片")
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(images) { image in
                            CleanupCell(image: image, isSelected: selected.contains(image.id))
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    withAnimation(.spring(response: 0.22, dampingFraction: 0.7)) {
                                        if selected.contains(image.id) { selected.remove(image.id) }
                                        else { selected.insert(image.id) }
                                    }
                                }
                        }
                    }
                    .padding(AppTheme.pad)
                }
            }
        }
        .appCanvas()
        .navigationTitle("\(title) · \(images.count) 张")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !images.isEmpty {
                    Button(selected.count == images.count ? "取消全选" : "全选") {
                        withAnimation {
                            selected = selected.count == images.count ? [] : Set(images.map(\.id))
                        }
                    }
                    .foregroundStyle(AppTheme.clover)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !images.isEmpty {
                HStack(spacing: 12) {
                    Text(selected.isEmpty ? "点按勾选要删除的照片" : "已选 \(selected.count) 张")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                    Spacer()
                    Button(role: .destructive) {
                        if viewModel.swipeSettings.confirmBeforeDelete {
                            showingConfirm = true
                        } else {
                            deleteSelected()
                        }
                    } label: {
                        Label("删除所选", systemImage: "trash")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(selected.isEmpty)
                }
                .padding()
                .background(.ultraThinMaterial)
            }
        }
        .alert("确认删除", isPresented: $showingConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) { deleteSelected() }
        } message: {
            Text("将删除 \(selected.count) 张照片，移入「最近删除」，30 天内可恢复。")
        }
    }

    private func deleteSelected() {
        let ids = Array(selected)
        selected.removeAll()
        Task { await viewModel.deleteImages(ids) }
    }
}

private struct CleanupCell: View {
    let image: ImageFile
    let isSelected: Bool

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ThumbnailView(identifier: image.assetIdentifier)
                .aspectRatio(1, contentMode: .fill)
                .overlay(isSelected ? Color.black.opacity(0.30) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(
                            isSelected ? AppTheme.cloverDeep : Color.white.opacity(0.35),
                            lineWidth: isSelected ? 4 : 1
                        )
                )
                .scaleEffect(isSelected ? 0.90 : 1)

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.white, AppTheme.cloverDeep)
                    .shadow(color: .black.opacity(0.25), radius: 3, x: 0, y: 1)
                    .padding(6)
            } else {
                Image(systemName: "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.35), radius: 2, x: 0, y: 1)
                    .padding(8)
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isSelected)
    }
}

/// 连拍分组清理：每组展示，可整组选择删除（保留一张）
private struct BurstCleanupView: View {
    let groups: [[ImageFile]]
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @State private var removedGroupIDs: Set<String> = []
    @State private var showingConfirm = false
    @State private var pendingGroup: [ImageFile]?

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 12)]

    var body: some View {
        Group {
            if groups.isEmpty {
                ContentUnavailableView {
                    Label("没有连拍", systemImage: "square.stack.3d.up")
                } description: {
                    Text("未检测到连拍照片")
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 20) {
                        ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("第 \(index + 1) 组 · \(group.count) 张")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.ink)
                                    Spacer()
                                    Button("删除其余") {
                                        if viewModel.swipeSettings.confirmBeforeDelete {
                                            pendingGroup = group
                                            showingConfirm = true
                                        } else {
                                            deleteOthers(in: group)
                                        }
                                    }
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppTheme.cloverDeep)
                                }
                                LazyVGrid(columns: columns, spacing: 10) {
                                    ForEach(group) { image in
                                        ThumbnailView(identifier: image.assetIdentifier)
                                            .aspectRatio(1, contentMode: .fill)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10)
                                                    .strokeBorder(Color.white.opacity(0.4), lineWidth: 1)
                                            )
                                    }
                                }
                            }
                            .padding(14)
                            .surfaceCard(corner: 16)
                        }
                    }
                    .padding(AppTheme.pad)
                }
            }
        }
        .appCanvas()
        .navigationTitle("连拍 · \(groups.count) 组")
        .navigationBarTitleDisplayMode(.inline)
        .alert("确认删除", isPresented: $showingConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                if let group = pendingGroup { deleteOthers(in: group) }
            }
        } message: {
            Text("每组保留 1 张，删除其余，移入「最近删除」，30 天内可恢复。")
        }
    }

    private func deleteOthers(in group: [ImageFile]) {
        let ids = group.dropFirst().map(\.id)
        guard !ids.isEmpty else { return }
        Task { await viewModel.deleteImages(ids) }
    }
}
