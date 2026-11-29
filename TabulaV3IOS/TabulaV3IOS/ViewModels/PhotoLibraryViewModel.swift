import Foundation
import Photos
import SwiftUI

// MARK: - 手势动作配置（Slidebox 式：上滑/下滑可自定义）

/// 单个方向绑定的动作
struct SwipeActionConfig: Codable, Hashable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case delete, favorite, classify, skip, none
        var id: String { rawValue }
        var label: String {
            switch self {
            case .delete: return "删除"
            case .favorite: return "收藏"
            case .classify: return "归类到相册"
            case .skip: return "跳过"
            case .none: return "无操作"
            }
        }
        var symbol: String {
            switch self {
            case .delete: return "trash.fill"
            case .favorite: return "star.fill"
            case .classify: return "folder.badge.plus"
            case .skip: return "forward.fill"
            case .none: return "slash"
            }
        }
    }
    var kind: Kind
    /// kind == .classify 时目标相册 id
    var albumID: String?
    /// 目标相册名（缓存，供卡片滑动提示直接显示）
    var albumName: String?

    static let deleteDefault = SwipeActionConfig(kind: .delete, albumID: nil, albumName: nil)
    static let favoriteDefault = SwipeActionConfig(kind: .favorite, albumID: nil, albumName: nil)
}

/// 手势设置（持久化到 UserDefaults）
struct SwipeSettings: Codable {
    var up: SwipeActionConfig = .deleteDefault
    var down: SwipeActionConfig = .favoriteDefault
    /// 删除前是否需要二次确认（默认关闭，减少打扰）
    var confirmBeforeDelete: Bool = false
}

extension SwipeSettings {
    private static let storeKey = "tabula.swipe.settings.v1"

    static func load() -> SwipeSettings {
        guard let data = UserDefaults.standard.data(forKey: storeKey),
              let decoded = try? JSONDecoder().decode(SwipeSettings.self, from: data)
        else { return SwipeSettings() }
        return decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.storeKey)
    }
}

// MARK: - 整理任务设置（每次整理张数 + 是否随机抽取）

struct TaskSettings: Codable {
    /// 每次任务抽取的照片数
    var batchSize: Int = 20
    /// 是否随机抽取（关闭则按当前排序取前 N 张）
    var randomOrder: Bool = true

    static let batchOptions: [Int] = [10, 20, 30, 50, 100]
}

extension TaskSettings {
    private static let storeKey = "tabula.task.settings.v1"

    static func load() -> TaskSettings {
        guard let data = UserDefaults.standard.data(forKey: storeKey),
              let decoded = try? JSONDecoder().decode(TaskSettings.self, from: data)
        else { return TaskSettings() }
        return decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.storeKey)
    }
}

// MARK: - 整理统计（今日 / 累计 / 连续天数）

struct OrganizeStats: Codable {
    var totalProcessed: Int = 0
    var todayProcessed: Int = 0
    var streakDays: Int = 0
    /// 最近一次整理日期 yyyy-MM-dd
    var lastActiveDate: String = ""
}

extension OrganizeStats {
    private static let storeKey = "tabula.organize.stats.v1"
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func dateKey(_ date: Date = Date()) -> String {
        formatter.string(from: date)
    }

    static func load() -> OrganizeStats {
        guard let data = UserDefaults.standard.data(forKey: storeKey),
              let decoded = try? JSONDecoder().decode(OrganizeStats.self, from: data)
        else { return OrganizeStats() }
        return decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.storeKey)
    }
}

/// 照片整理主视图模型（对应 Android 的 DeckScreen + MainActivity 的状态整合）
@MainActor
final class PhotoLibraryViewModel: ObservableObject {
    @Published private(set) var images: [ImageFile] = []
    @Published private(set) var albums: [Album] = []
    @Published private(set) var similarGroups: [SimilarGroup] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    @Published var sortOrder: SortOrder = .dateModifiedDesc

    /// 手势自定义设置（上滑/下滑动作 + 删除确认开关），修改后自动持久化
    @Published var swipeSettings: SwipeSettings = SwipeSettings.load() {
        didSet { swipeSettings.save() }
    }

    /// 整理任务设置（每批张数 + 随机抽取），修改后自动持久化
    @Published var taskSettings: TaskSettings = TaskSettings.load() {
        didSet { taskSettings.save() }
    }

    /// 当前任务抽取的照片 id（有序）
    @Published private(set) var taskImageIDs: [String] = []

    /// 整理统计
    @Published private(set) var stats: OrganizeStats = OrganizeStats.load() {
        didSet { stats.save() }
    }

    /// 智能清理扫描结果
    @Published private(set) var screenshots: [ImageFile] = []
    @Published private(set) var burstGroups: [[ImageFile]] = []
    @Published private(set) var blurryImages: [ImageFile] = []
    @Published private(set) var isScanning = false

    /// Slidebox 式撤销栈：记录每一步操作，支持多步撤销
    @Published private(set) var lastActionLabel: String?
    private var undoStack: [UndoAction] = []

    /// 操作反馈（如"已收藏""已归类"，短暂显示）
    @Published var toastMessage: String?

    private let repository = PhotoLibraryRepository()
    private let albumManager = AlbumManager.shared
    private let permissionManager = PhotoPermissionManager.shared
    private let detector = SimilarGroupDetector()

    // MARK: - 统计展示

    /// 今日整理数（跨天自动显示 0）
    var todayCount: Int {
        stats.lastActiveDate == OrganizeStats.dateKey() ? stats.todayProcessed : 0
    }

    /// 连续整理天数（昨天或今天有整理才算连续）
    var streak: Int {
        let today = OrganizeStats.dateKey()
        let yesterday = OrganizeStats.dateKey(Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date())
        return (stats.lastActiveDate == today || stats.lastActiveDate == yesterday) ? stats.streakDays : 0
    }

    private func recordOrganize() {
        let today = OrganizeStats.dateKey()
        if stats.lastActiveDate != today {
            let yesterday = OrganizeStats.dateKey(Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date())
            stats.todayProcessed = 0
            stats.streakDays = (stats.lastActiveDate == yesterday) ? stats.streakDays + 1 : 1
            stats.lastActiveDate = today
        }
        stats.totalProcessed += 1
        stats.todayProcessed += 1
    }

    // MARK: - 撤销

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
    var undoCount: Int { undoStack.count }
    /// 最近一步在最前
    var undoHistory: [String] { undoStack.reversed().map(\.label) }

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
            case .classify(let assetIDs, let albumID):
                if let album = albums.first(where: { $0.id == albumID }) {
                    try await albumManager.remove(assetIdentifiers: assetIDs, from: album)
                }
            }
            await load()
            if case .delete = action {} else {
                toastMessage = "已撤销：\(action.label)"
            }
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
        // 有界并发：每批 6 张，算完再下一批。覆盖全部缺失照片，
        // 避免旧版只算前 150 张导致后面的照片无哈希、相似判定失真。
        for batch in missing.chunked(into: 6) {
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

    // MARK: - 整理任务（随机抽取指定张数）

    /// 生成一批新任务
    func startNewTask() {
        guard !images.isEmpty else {
            taskImageIDs = []
            return
        }
        let pool = taskSettings.randomOrder ? images.shuffled() : images
        let count = max(1, min(taskSettings.batchSize, pool.count))
        taskImageIDs = Array(pool.prefix(count)).map(\.id)
    }

    /// 某张照片是否属于当前任务
    func isInCurrentTask(_ id: String) -> Bool {
        taskImageIDs.contains(id)
    }

    // MARK: - 操作（Slidebox 式：上滑删除 / 下滑收藏 / 点相册归类，均可撤销）

    /// 归类：把选中的照片加入相册（入撤销栈）
    @MainActor
    func addImages(_ ids: [String], to album: Album) async {
        guard !ids.isEmpty else { return }
        do {
            try await albumManager.add(assetIdentifiers: ids, to: album)
            albums = albumManager.albums
            undoStack.append(.classify(assetIDs: ids, albumID: album.id))
            lastActionLabel = "归类"
            recordOrganize()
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
            recordOrganize()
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
            recordOrganize()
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

    /// 应用某个自定义滑动动作到指定照片（供上滑/下滑统一调用）
    /// - Returns: 该动作是否会推进到下一张（删除/归类/跳过会前进，收藏/无操作停在原地）
    @discardableResult
    func applySwipeAction(_ config: SwipeActionConfig, to image: ImageFile) async -> Bool {
        switch config.kind {
        case .delete:
            await deleteImages([image.id])
            return true
        case .favorite:
            await toggleFavorite(image: image)
            return false
        case .classify:
            guard let albumID = config.albumID,
                  let album = albums.first(where: { $0.id == albumID })
            else {
                toastMessage = "请先到设置里选择要归类的相册"
                return false
            }
            await addImages([image.id], to: album)
            return true
        case .skip, .none:
            return false
        }
    }

    /// 配置对应的简短展示名（用于滑动提示）
    func swipeLabel(_ config: SwipeActionConfig) -> String {
        switch config.kind {
        case .classify:
            if let albumID = config.albumID,
               let album = albums.first(where: { $0.id == albumID }) {
                return album.name
            }
            return "归类"
        default:
            return config.kind.label
        }
    }

    func createAlbum(name: String, color: Int64? = nil) async {
        do {
            _ = try await albumManager.createAlbum(name: name, color: color)
            albums = albumManager.albums
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - 相册排序 / 置顶

    /// 按给定 id 顺序保存相册排序（供图集页拖拽排序使用）
    func reorderAlbums(ids: [String]) async {
        await albumManager.setAlbumOrder(ids: ids)
        albums = albumManager.albums
    }

    // MARK: - 智能清理扫描

    var allBurstImages: [ImageFile] { burstGroups.flatMap { $0 } }

    func scanSmartCleanup() async {
        guard permissionManager.state.canReadPhotos else { return }
        isScanning = true
        defer { isScanning = false }
        let shots = await repository.loadScreenshots()
        let bursts = await repository.loadBurstGroups()
        let blurry = await repository.loadBlurryImages()
        screenshots = shots
        burstGroups = bursts
        blurryImages = blurry
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { index in
            Array(self[index..<Swift.min(index + size, count)])
        }
    }
}
