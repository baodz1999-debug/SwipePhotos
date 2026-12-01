import SwiftUI
import Photos
import PhotosUI

struct ContentView: View {
    @StateObject private var manager = PhotoManager()
    @State private var index = 0
    @State private var dragOffset: CGSize = .zero
    @State private var showingSettings = false
    @State private var showingDeleteConfirmation = false
    @State private var pendingDelete: PHAsset?
    @State private var undoStack: [PHAsset] = []
    @State private var message: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if manager.authorizationDenied {
                    deniedView
                } else if manager.isLoading && manager.assets.isEmpty {
                    ProgressView("Đang tải ảnh…")
                        .tint(.white)
                        .foregroundStyle(.white)
                } else if index >= manager.assets.count {
                    finishedView
                } else {
                    swipeView
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("\(min(index + 1, manager.assets.count)) / \(manager.assets.count)")
                        .foregroundStyle(.white)
                        .font(.headline)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                    .foregroundStyle(.white)
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView(manager: manager)
            }
            .alert("Xoá ảnh?", isPresented: $showingDeleteConfirmation) {
                Button("Huỷ", role: .cancel) {
                    pendingDelete = nil
                }
                Button("Xoá", role: .destructive) {
                    if let asset = pendingDelete {
                        Task { await performDelete(asset) }
                    }
                    pendingDelete = nil
                }
            } message: {
                Text("Ảnh sẽ được chuyển vào mục Đã xoá gần đây của ứng dụng Ảnh.")
            }
            .alert("Thông báo", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("OK") { message = nil }
            } message: {
                Text(message ?? "")
            }
            .task {
                await manager.requestAccess()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var swipeView: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 8)

            ZStack {
                ForEach(Array(manager.assets.indices.dropFirst(max(index - 1, 0)).prefix(3).reversed()), id: \.self) { i in
                    if i < manager.assets.count {
                        PhotoCard(asset: manager.assets[i])
                            .scaleEffect(i == index ? 1.0 : 0.94)
                            .offset(x: i == index ? dragOffset.width : 0,
                                    y: i == index ? dragOffset.height : CGFloat(i - index) * 10)
                            .rotationEffect(.degrees(i == index ? Double(dragOffset.width / 20) : 0))
                            .opacity(i == index ? 1 : 0.75)
                            .allowsHitTesting(i == index)
                            .gesture(i == index ? dragGesture : nil)
                    }
                }
            }
            .frame(maxHeight: .infinity)

            Text(actionHint)
                .foregroundStyle(.white.opacity(0.85))
                .font(.subheadline)

            HStack(spacing: 26) {
                ActionButton(system: "trash.fill", title: "Xoá") {
                    startAction(.delete)
                }
                ActionButton(system: "arrow.uturn.backward", title: "Hoàn tác", disabled: undoStack.isEmpty) {
                    undo()
                }
                ActionButton(system: "heart.fill", title: "Yêu thích") {
                    startAction(.favorite)
                }
                ActionButton(system: "folder.fill", title: "Album") {
                    startAction(.album)
                }
            }
            .padding(.bottom, 18)
        }
        .padding(.horizontal, 12)
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                dragOffset = value.translation
            }
            .onEnded { value in
                let x = value.translation.width
                let y = value.translation.height
                let threshold: CGFloat = 120

                if abs(x) > abs(y), abs(x) > threshold {
                    if x < 0 {
                        startAction(.delete)
                    } else {
                        advance()
                    }
                } else if abs(y) > threshold {
                    if y < 0 {
                        startAction(.favorite)
                    } else {
                        startAction(.album)
                    }
                } else {
                    withAnimation(.spring()) { dragOffset = .zero }
                }
            }
    }

    private enum Action { case delete, favorite, album }

    private func startAction(_ action: Action) {
        guard index < manager.assets.count else { return }
        let asset = manager.assets[index]

        switch action {
        case .delete:
            if UserDefaults.standard.bool(forKey: "confirmDelete") {
                pendingDelete = asset
                showingDeleteConfirmation = true
            } else {
                Task { await performDelete(asset) }
            }
        case .favorite:
            Task { await performFavorite(asset) }
        case .album:
            Task { await performAlbum(asset) }
        }
    }

    private func performDelete(_ asset: PHAsset) async {
        do {
            try await manager.delete(asset)
            await MainActor.run {
                undoStack.append(asset)
                advance()
            }
        } catch {
            await MainActor.run { message = "Không thể xoá ảnh: \(error.localizedDescription)" }
        }
    }

    private func performFavorite(_ asset: PHAsset) async {
        do {
            try await manager.favorite(asset)
            await MainActor.run { advance() }
        } catch {
            await MainActor.run { message = "Không thể đánh dấu yêu thích: \(error.localizedDescription)" }
        }
    }

    private func performAlbum(_ asset: PHAsset) async {
        do {
            try await manager.addToSelectedAlbum(asset)
            await MainActor.run { advance() }
        } catch {
            await MainActor.run { message = error.localizedDescription }
        }
    }

    private func advance() {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            dragOffset = .zero
            index += 1
        }
    }

    private func undo() {
        guard !undoStack.isEmpty else { return }
        // Photos deletion is reversible only through the system's Recently Deleted
        // workflow; this button restores the app's position rather than restoring
        // a deleted asset.
        undoStack.removeLast()
        index = max(index - 1, 0)
    }

    private var actionHint: String {
        "← Xoá   •   → Giữ   •   ↑ Yêu thích   •   ↓ Album"
    }

    private var finishedView: some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
            Text("Đã xem hết ảnh")
                .font(.title2.bold())
            Text("Bố có thể mở Cài đặt để đổi album đích hoặc tải lại thư viện.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Tải lại") {
                index = 0
                Task { await manager.refresh() }
            }
            .buttonStyle(.borderedProminent)
        }
        .foregroundStyle(.white)
        .padding(30)
    }

    private var deniedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.system(size: 56))
            Text("Cần quyền truy cập Ảnh")
                .font(.title2.bold())
            Text("Vào Cài đặt iPhone → Quyền riêng tư & Bảo mật → Ảnh → SwipePhotos và cho phép truy cập.")
                .multilineTextAlignment(.center)
            Button("Thử lại") {
                Task { await manager.requestAccess() }
            }
            .buttonStyle(.borderedProminent)
        }
        .foregroundStyle(.white)
        .padding(30)
    }
}

struct PhotoCard: View {
    let asset: PHAsset
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 22)
                    .fill(Color.white.opacity(0.08))

                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: geo.size.width - 10, maxHeight: geo.size.height - 10)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                } else {
                    ProgressView()
                        .tint(.white)
                }
            }
        }
        .task(id: asset.localIdentifier) {
            image = await loadImage(for: asset)
        }
    }

    private func loadImage(for asset: PHAsset) async -> UIImage? {
        await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true

            PHImageManager.default().requestImage(
                for: asset,
                targetSize: CGSize(width: 1400, height: 1800),
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }
}

struct ActionButton: View {
    let system: String
    let title: String
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: system)
                    .font(.system(size: 22, weight: .semibold))
                Text(title)
                    .font(.caption)
            }
            .frame(width: 68, height: 58)
        }
        .buttonStyle(.bordered)
        .disabled(disabled)
    }
}
