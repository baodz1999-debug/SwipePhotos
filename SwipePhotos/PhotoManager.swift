import Foundation
import Photos

@MainActor
final class PhotoManager: ObservableObject {
    @Published var authorizationDenied = false
    @Published var assets: [PHAsset] = []
    @Published var albums: [PHAssetCollection] = []
    @Published var selectedAlbumLocalIdentifier: String = ""
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let selectedAlbumKey = "selectedAlbumLocalIdentifier"

    init() {
        selectedAlbumLocalIdentifier = UserDefaults.standard.string(forKey: selectedAlbumKey) ?? ""
    }

    func requestAccess() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if status == .authorized || status == .limited {
            authorizationDenied = false
            await refresh()
        } else {
            authorizationDenied = true
        }
    }

    func refresh() async {
        guard PHPhotoLibrary.authorizationStatus(for: .readWrite) == .authorized ||
              PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited else {
            return
        }

        isLoading = true
        defer { isLoading = false }

        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)

        let result = PHAsset.fetchAssets(with: options)
        var newAssets: [PHAsset] = []
        newAssets.reserveCapacity(result.count)

        result.enumerateObjects { asset, _, _ in
            newAssets.append(asset)
        }
        assets = newAssets

        loadAlbums()
    }

    private func loadAlbums() {
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .any,
            options: nil
        )
        var result: [PHAssetCollection] = []
        collections.enumerateObjects { collection, _, _ in
            result.append(collection)
        }
        albums = result.sorted {
            ($0.localizedTitle ?? "") < ($1.localizedTitle ?? "")
        }
    }

    func saveSelectedAlbum(_ id: String) {
        selectedAlbumLocalIdentifier = id
        UserDefaults.standard.set(id, forKey: selectedAlbumKey)
    }

    func selectedAlbum() -> PHAssetCollection? {
        guard !selectedAlbumLocalIdentifier.isEmpty else { return nil }
        return PHAssetCollection.fetchAssetCollections(
            withLocalIdentifiers: [selectedAlbumLocalIdentifier],
            options: nil
        ).firstObject
    }

    func delete(_ asset: PHAsset) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets([asset] as NSArray)
        }
    }

    func favorite(_ asset: PHAsset, value: Bool = true) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetChangeRequest(for: asset)
            request.isFavorite = value
        }
    }

    func addToSelectedAlbum(_ asset: PHAsset) async throws {
        guard let album = selectedAlbum() else {
            throw PhotoActionError.noAlbumSelected
        }
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCollectionChangeRequest(for: album)
            request?.addAssets([asset] as NSArray)
        }
    }
}

enum PhotoActionError: LocalizedError {
    case noAlbumSelected
    var errorDescription: String? {
        switch self {
        case .noAlbumSelected:
            return "Chưa chọn album đích trong Cài đặt."
        }
    }
}
