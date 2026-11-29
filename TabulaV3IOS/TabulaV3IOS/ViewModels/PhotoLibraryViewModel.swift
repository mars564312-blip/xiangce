import Foundation
import Photos
import SwiftUI

/// 照片整理主视图模型（对应 Android 的 DeckScreen + MainActivity 的状态整合）
@MainActor
final class PhotoLibraryViewModel: ObservableObject {
    @Published private(set) var images: [ImageFile] = []
    @Published private(set) var albums: [Album] = []
    @Published private(set) var similarGroups: [SimilarGroup] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    @Published var sortOrder: SortOrder = .dateModifiedDesc

    /// Slidebox 式撤销栈：记录最近一步操作，支持"撤销上一步"
    @Published private(set) var lastActionLabel: String?
    private var undoStack: [UndoAction] = []

    /// 操作反馈（如"已收藏""已归类"，短暂显示）
    @Published var toastMessage: String?

    private let repository = PhotoLibraryRepository()
    private let albumManager = AlbumManager.shared
    private let permissionManager = PhotoPermissionManager.shared
    private let detector = SimilarGroupDetector()

    // MARK: - 撤销（对应 Slidebox "Undo any change"）

    private enum UndoAction {
        case favorite(assetID: String, to: Bool)
        case delete(assetIDs: [String])
        case classify(assetIDs: [String], albumID: String)

        var label: String {
            switch self {
            case .favorite: return "收藏"
            case .delete: return "删除"
            case .classify: return "归类"
            }
        }
    }

    var canUndo: Bool { !undoStack.isEmpty }

    /// 撤销最近一步操作
    func undo() async {
        guard let action = undoStack.popLast() else { return }
        do {
            switch action {
            case .favorite(let assetID, let to):
                try await repository.setFavorite(assetIdentifier: assetID, favorite: !to)
            case .delete:
                // 系统未提供第三方恢复 API：提示用户到"照片 → 最近删除"手动恢复
                toastMessage = "请到系统「照片 → 最近删除」恢复"
                undoStack.append(action)
                lastActionLabel = undoStack.last?.label
                return
            case .classify(let assetIDs, let albumID):
                if let album = albums.first(where: { $0.id == albumID }) {
                    try await albumManager.remove(assetIdentifiers: assetIDs, from: album)
                }
            }
            await load()
            toastMessage = "已撤销：\(action.label)"
        } catch {
            undoStack.append(action)
            errorMessage = "撤销失败：\(error.localizedDescription)"
        }
        lastActionLabel = undoStack.last?.label
    }

    // MARK: - 加载

    func load() async {
        guard permissionManager.state.canReadPhotos else {
            errorMessage = "需要照片库权限才能整理照片"
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let loaded = await repository.loadAllImages(sortOrder: sortOrder)
        images = loaded

        await albumManager.loadAlbums()
        albums = albumManager.albums

        // dHash 计算较轻，这里同步补齐缓存；照片量大时可改为后台分批
        let hashes = await ensureHashes(for: loaded)
        similarGroups = detector.detect(images: loaded, hashes: hashes)
    }

    /// 对应 SimilarGroupDetector.ensureHashesComputed
    private func ensureHashes(for images: [ImageFile]) async -> [String: Int64] {
        let cached = ImageHashCache.shared.hashes(for: images.map(\.id))
        let missing = images.filter { cached[$0.id] == nil }
        guard !missing.isEmpty else { return cached }

        var result = cached
        // 有界并发：最多 4 张同时算，算完一批再下一批，避免照片量大时
        // 瞬间发出几百个 PHImageManager 请求导致内存暴涨 / 被系统杀掉。
        // 同时限制单次会话最多算 150 张，骨架阶段够用且不拖慢启动。
        let capped = Array(missing.prefix(150))
        for batch in capped.chunked(into: 4) {
            let computed = await withTaskGroup(of: (String, Int64?).self) { group in
                for image in batch {
                    group.addTask {
                        let hash = await PerceptualHash.computeDHash(
                            assetIdentifier: image.assetIdentifier,
                            repository: self.repository
                        )
                        return (image.id, hash)
                    }
                }
                var acc: [String: Int64] = [:]
                for await (id, hash) in group {
                    if let hash { acc[id] = hash }
                }
                return acc
            }
            ImageHashCache.shared.saveHashes(computed)
            result.merge(computed) { _, new in new }
        }
        return result
    }

    // MARK: - 操作（Slidebox 式：上滑删除 / 下滑收藏 / 点相册归类，均可撤销）

    /// 归类：把选中的照片加入相册（入撤销栈）
    @MainActor
    func addImages(_ ids: [String], to album: Album) async {
        do {
            try await albumManager.add(assetIdentifiers: ids, to: album)
            albums = albumManager.albums
            undoStack.append(.classify(assetIDs: ids, albumID: album.id))
            lastActionLabel = "归类"
            toastMessage = "已归入「\(album.name)」"
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// 删除照片 → iOS 移入"最近删除"（对应 Android moveToTrash / Slidebox 上滑删除）
    func deleteImages(_ ids: [String]) async {
        guard !ids.isEmpty else { return }
        do {
            try await repository.deleteAssets(identifiers: ids)
            undoStack.append(.delete(assetIDs: ids))
            lastActionLabel = "删除"
            toastMessage = "已删除，可在「最近删除」恢复"
            await load()
        } catch {
            errorMessage = "删除失败：\(error.localizedDescription)"
        }
    }

    /// 切换收藏（Slidebox 下滑），入撤销栈
    func toggleFavorite(image: ImageFile) async {
        let assetID = image.assetIdentifier
        let to = !repository.isFavorite(assetIdentifier: assetID)
        do {
            try await repository.setFavorite(assetIdentifier: assetID, favorite: to)
            undoStack.append(.favorite(assetID: assetID, to: to))
            lastActionLabel = "收藏"
            toastMessage = to ? "已收藏 ★" : "已取消收藏"
            await load()
        } catch {
            errorMessage = "收藏失败：\(error.localizedDescription)"
        }
    }

    /// 当前照片是否收藏
    func isFavorite(_ image: ImageFile) -> Bool {
        repository.isFavorite(assetIdentifier: image.assetIdentifier)
    }

    func createAlbum(name: String, color: Int64? = nil) async {
        do {
            _ = try await albumManager.createAlbum(name: name, color: color)
            albums = albumManager.albums
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { index in
            Array(self[index..<Swift.min(index + size, count)])
        }
    }
}
