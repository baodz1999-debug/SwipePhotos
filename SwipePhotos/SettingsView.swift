import SwiftUI
import Photos

struct SettingsView: View {
    @ObservedObject var manager: PhotoManager
    @Environment(\.dismiss) private var dismiss
    @AppStorage("confirmDelete") private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Vuốt xuống ↓") {
                    if manager.albums.isEmpty {
                        Text("Không tìm thấy album tùy chỉnh.")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("Album đích", selection: Binding(
                            get: { manager.selectedAlbumLocalIdentifier },
                            set: { manager.saveSelectedAlbum($0) }
                        )) {
                            Text("Chưa chọn").tag("")
                            ForEach(manager.albums, id: \.localIdentifier) { album in
                                Text(album.localizedTitle ?? "Album")
                                    .tag(album.localIdentifier)
                            }
                        }
                    }
                }

                Section("Xoá") {
                    Toggle("Hỏi xác nhận trước khi xoá", isOn: $confirmDelete)
                }

                Section("Quyền Ảnh") {
                    Text("App dùng PhotoKit để đọc ảnh, đánh dấu yêu thích, xoá và thêm ảnh vào album.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Cài đặt")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") { dismiss() }
                }
            }
            .task {
                await manager.refresh()
            }
        }
    }
}
