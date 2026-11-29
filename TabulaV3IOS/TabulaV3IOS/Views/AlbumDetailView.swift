import SwiftUI

/// 图集详情（留白网格 + 长按多选批量归类）
struct AlbumDetailView: View {
    let album: Album
    @EnvironmentObject private var viewModel: PhotoLibraryViewModel
    @State private var images: [ImageFile] = []
    @State private var isSelecting = false
    @State private var selectedIDs: Set<String> = []
    @State private var targetAlbumID: String?
    @State private var showingTargetPicker = false

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 8)]

    var body: some View {
        ScrollView {
            if images.isEmpty {
                ContentUnavailableView("图集为空", systemImage: "photo")
            } else {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(images) { image in
                        ZStack(alignment: .topTrailing) {
                            ThumbnailView(identifier: image.assetIdentifier)
                                .aspectRatio(1, contentMode: .fill)
                                .clipShape(RoundedRectangle(cornerRadius: 12))

                            if isSelecting {
                                if selectedIDs.contains(image.id) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 26))
                                        .foregroundStyle(.white, AppTheme.cloverDeep)
                                        .shadow(color: .black.opacity(0.3), radius: 3)
                                        .padding(6)
                                } else {
                                    Image(systemName: "circle")
                                        .font(.system(size: 22))
                                        .foregroundStyle(.white.opacity(0.9))
                                        .shadow(color: .black.opacity(0.35), radius: 2)
                                        .padding(8)
                                }
                            }
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(
                                    isSelecting && selectedIDs.contains(image.id)
                                        ? AppTheme.cloverDeep : Color.clear,
                                    lineWidth: 3
                                )
                        )
                        .scaleEffect(isSelecting && selectedIDs.contains(image.id) ? 0.92 : 1)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if isSelecting { toggle(image.id) }
                        }
                        .onLongPressGesture {
                            if !isSelecting {
                                isSelecting = true
                                selectedIDs.insert(image.id)
                            }
                        }
                        .animation(.spring(response: 0.22, dampingFraction: 0.7), value: selectedIDs)
                    }
                }
                .padding(12)
            }
        }
        .appCanvas()
        .navigationTitle(isSelecting ? "已选 \(selectedIDs.count) 张" : album.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if isSelecting {
                    Button("取消") { exitSelection() }
                        .foregroundStyle(AppTheme.clover)
                } else {
                    Button("选择") { isSelecting = true }
                        .foregroundStyle(AppTheme.clover)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                HStack(spacing: 12) {
                    Button {
                        if selectedIDs.count == images.count { selectedIDs.removeAll() }
                        else { selectedIDs = Set(images.map(\.id)) }
                    } label: {
                        Label(selectedIDs.count == images.count ? "取消全选" : "全选", systemImage: "checkmark.square")
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.cloverDeep)

                    Button {
                        showingTargetPicker = true
                    } label: {
                        Label("归类到相册", systemImage: "folder.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.cloverDeep)
                    .disabled(selectedIDs.isEmpty)
                }
                .padding()
                .background(.ultraThinMaterial)
            }
        }
        .sheet(isPresented: $showingTargetPicker) {
            AlbumPickerSheet(selectedID: $targetAlbumID)
        }
        .onChange(of: targetAlbumID) { _, newID in
            guard let newID,
                  let target = viewModel.albums.first(where: { $0.id == newID }),
                  target.id != album.id else { return }
            let ids = Array(selectedIDs)
            Task {
                await viewModel.addImages(ids, to: target)
                exitSelection()
            }
        }
        .task {
            images = await PhotoLibraryRepository().loadImages(in: album)
        }
    }

    private func toggle(_ id: String) {
        if selectedIDs.contains(id) { selectedIDs.remove(id) }
        else { selectedIDs.insert(id) }
    }

    private func exitSelection() {
        isSelecting = false
        selectedIDs.removeAll()
        targetAlbumID = nil
    }
}
