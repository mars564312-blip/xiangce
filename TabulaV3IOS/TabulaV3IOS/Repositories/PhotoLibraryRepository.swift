import Foundation
import Photos
import UIKit

/// 本地照片仓库（替代 Android 版 LocalImageRepository 的 MediaStore 查询）
///
/// Android 用 ContentResolver.query(MediaStore.Images...) 拿 Cursor；
/// iOS 用 PHAsset.fetchAssets 拿 PHFetchResult<PHAsset>，再映射为纯值模型 ImageFile。
/// 关键设计：返回的 ImageFile 不含 PHAsset 引用，Photos 交互统一走 asset(withIdentifier:)。
final class PhotoLibraryRepository {

    private let imageManager = PHImageManager.default()

    /// 一次性门闩：PHImageManager.requestImage 在 .opportunistic / 从 iCloud 取图时
    /// 会对同一个请求回调多次（先低清后高清）。若直接包在 withCheckedContinuation 里
    /// resume 多次，Swift 会触发 "SWIFT TASK CONTINUATION MISUSE" 崩溃。
    private final class OnceGate {
        private let lock = NSLock()
        private var fired = false
        func fire(_ block: () -> Void) {
            lock.lock()
            defer { lock.unlock() }
            guard !fired else { return }
            fired = true
            block()
        }
    }

    /// 异步请求缩略图：无论 Photos 回调几次，都只 resume 一次。
    /// 这是修复"进主界面后闪退"的关键——所有缩略图加载都走这里。
    func requestThumbnailAsync(for assetIdentifier: String, targetSize: CGSize) async -> UIImage? {
        await withCheckedContinuation { continuation in
            let gate = OnceGate()
            _ = requestThumbnail(for: assetIdentifier, targetSize: targetSize) { image in
                gate.fire { continuation.resume(returning: image) }
            }
        }
    }

    /// 高质量异步加载（用于 UI 展示）：
    /// Photos 的 requestImage 在 .opportunistic 下会先回调一张 degraded 低清图，
    /// 再回调最终高清图。这里跳过 degraded 中间图，只取最终清晰版本；
    /// 门闩兜底确保 continuation 只 resume 一次，避免二次 resume 崩溃。
    func requestHighQualityImageAsync(for assetIdentifier: String, targetSize: CGSize) async -> UIImage? {
        await withCheckedContinuation { continuation in
            let gate = OnceGate()
            guard let asset = asset(withIdentifier: assetIdentifier) else {
                continuation.resume(returning: nil)
                return
            }
            let options = PHImageRequestOptions()
            options.deliveryMode = .opportunistic
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true

            _ = imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                guard !isDegraded else { return }
                gate.fire { continuation.resume(returning: image) }
            }
        }
    }

    /// 加载全部照片（对应 loadAllData）
    /// - Tabula 图集内的照片无需像 Android 那样靠路径前缀排除，
    ///   因为 iOS 的照片加入 Album 不产生副本、不新增 asset。
    func loadAllImages(sortOrder: SortOrder = .dateModifiedDesc) async -> [ImageFile] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.includeHiddenAssets = false
        options.includeAllBurstAssets = false

        let assets = PHAsset.fetchAssets(with: .image, options: options)
        var result: [ImageFile] = []
        result.reserveCapacity(assets.count)

        assets.enumerateObjects { asset, _, _ in
            // PHAsset 没有公开的 isTrashed 属性；fetchAssets 默认已排除"最近删除"的照片
            let collectionNames = Self.albumNames(for: asset)
            result.append(Self.map(asset: asset, bucketDisplayName: collectionNames.first))
        }

        return sortOrder.sort(result)
    }

    /// 按相册加载照片（对应 getImagesByBucket）
    func loadImages(in album: Album) async -> [ImageFile] {
        guard let id = album.isSystemAlbum ? album.id : nil,
              let collection = PHAssetCollection.fetchAssetCollections(
                  withLocalIdentifiers: [id], options: nil
              ).firstObject else { return [] }

        let assets = PHAsset.fetchAssets(in: collection, options: nil)
        var result: [ImageFile] = []
        assets.enumerateObjects { asset, _, _ in
            result.append(Self.map(asset: asset, bucketDisplayName: collection.localizedTitle))
        }
        return result.sorted { $0.dateModified > $1.dateModified }
    }

    /// 加载全部系统相册及封面（对应 getAllBucketsWithInfo）
    func loadAllAlbums() async -> [Album] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "localizedTitle", ascending: true)]

        let collections = PHAssetCollection.fetchAssetCollections(
            with: .album, subtype: .any, options: options
        )
        var albums: [Album] = []
        collections.enumerateObjects { collection, _, _ in
            let assets = PHAsset.fetchAssets(in: collection, options: nil)
            guard assets.count > 0 else { return }
            albums.append(Album(
                id: collection.localIdentifier,
                name: collection.localizedTitle ?? "未命名",
                coverAssetIdentifier: assets.firstObject?.localIdentifier,
                imageCount: assets.count,
                isSystemAlbum: true
            ))
        }
        return albums
    }

    /// 懒加载缩略图（Android 用 Coil，iOS 用 PHImageManager + NSCache）
    func requestThumbnail(
        for assetIdentifier: String,
        targetSize: CGSize,
        completion: @escaping (UIImage?) -> Void
    ) -> PHImageRequestID {
        guard let asset = asset(withIdentifier: assetIdentifier) else {
            completion(nil)
            return 0
        }
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true

        return imageManager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        ) { image, _ in completion(image) }
    }

    func cancelThumbnail(requestID: PHImageRequestID) {
        imageManager.cancelImageRequest(requestID)
    }

    func asset(withIdentifier id: String) -> PHAsset? {
        PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    }

    // MARK: - 收藏（对应 Slidebox 下滑标记收藏）

    /// 读取收藏状态（PHAsset.isFavorite，与系统"照片"App 的收藏互通）
    func isFavorite(assetIdentifier: String) -> Bool {
        asset(withIdentifier: assetIdentifier)?.isFavorite ?? false
    }

    /// 设置收藏：写入系统照片库，"照片"App 里也能看到
    func setFavorite(assetIdentifier: String, favorite: Bool) async throws {
        guard let asset = asset(withIdentifier: assetIdentifier) else { return }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest(for: asset).isFavorite = favorite
            } completionHandler: { success, error in
                if success { continuation.resume() }
                else { continuation.resume(throwing: error ?? AlbumError.operationFailed) }
            }
        }
    }

    /// 批量删除（进入"最近删除"，30 天内可恢复）—— Slidebox 上滑删除用
    func deleteAssets(identifiers: [String]) async throws {
        let assets = identifiers.compactMap { asset(withIdentifier: $0) }
        guard !assets.isEmpty else { return }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(NSArray(array: assets))
            } completionHandler: { success, error in
                if success { continuation.resume() }
                else { continuation.resume(throwing: error ?? AlbumError.operationFailed) }
            }
        }
    }

    /// 从"最近删除"恢复（供撤销删除用，iOS 16+）
    func restoreAssets(identifiers: [String]) async throws {
        let idSet = Set(identifiers)
        let deletedCollections = PHAssetCollection.fetchAssetCollections(
            with: .smartAlbum, subtype: .smartAlbumRecentlyDeleted, options: nil
        )
        guard let recentlyDeleted = deletedCollections.firstObject else { return }
        let fetch = PHAsset.fetchAssets(in: recentlyDeleted, options: nil)
        var toRestore: [PHAsset] = []
        fetch.enumerateObjects { asset, _, _ in
            if idSet.contains(asset.localIdentifier) { toRestore.append(asset) }
        }
        guard !toRestore.isEmpty else { return }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.restoreAssets(toRestore)
            } completionHandler: { success, error in
                if success { continuation.resume() }
                else { continuation.resume(throwing: error ?? AlbumError.operationFailed) }
            }
        }
    }

    // MARK: - 映射

    private static func map(asset: PHAsset, bucketDisplayName: String?) -> ImageFile {
        let creationDate = asset.creationDate ?? asset.modificationDate ?? Date()
        // PHAsset 不提供文件名/方向属性；通过 KVC 取 filename（兼容），方向统一记 0（缩略图已自动纠正）
        let filename = asset.value(forKey: "filename") as? String
        return ImageFile(
            id: asset.localIdentifier,
            assetIdentifier: asset.localIdentifier,
            displayName: filename ?? "IMG_\(Int64(creationDate.milliseconds)).jpg",
            dateModified: Int64((asset.modificationDate ?? creationDate).milliseconds),
            size: 0, // PHAsset 不直接暴露文件大小；按需用 requestImageDataAndOrientation 取
            width: asset.pixelWidth,
            height: asset.pixelHeight,
            bucketDisplayName: bucketDisplayName,
            orientation: 0 // Photos 框架返回的 UIImage 已按 EXIF 纠正，无需额外旋转
        )
    }

    private static func albumNames(for asset: PHAsset) -> [String] {
        let collections = PHAssetCollection.fetchAssetCollectionsContaining(
            asset, with: .album, options: nil
        )
        var names: [String] = []
        collections.enumerateObjects { collection, _, _ in
            if let title = collection.localizedTitle { names.append(title) }
        }
        return names
    }
}
