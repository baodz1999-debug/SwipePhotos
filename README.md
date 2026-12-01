# SwipePhotos

App iOS SwiftUI kiểu Tinder để xử lý ảnh:

- Vuốt trái: Xoá
- Vuốt phải: Giữ
- Vuốt lên: Yêu thích
- Vuốt xuống: Thêm vào album đã chọn trong Cài đặt
- Có nút Undo cho vị trí xem (không khôi phục ảnh đã xoá khỏi Recently Deleted)
- Chọn album đích và bật/tắt xác nhận xoá trong Cài đặt

## Build / ký bằng Sideloadly

1. Mở project trong Xcode trên macOS.
2. Đặt Bundle Identifier riêng, ví dụ `com.baodev.SwipePhotos`.
3. Chọn iPhone thật làm target.
4. Trong Signing & Capabilities chọn Team/Apple ID của Bố.
5. Build hoặc Archive.
6. Export `.ipa` rồi dùng Sideloadly để tự ký/cài.

## Lưu ý

iOS yêu cầu app được ký trước khi cài. Vì vậy Con không thể tạo một `.ipa` cài trực tiếp mà chưa có chữ ký Apple của Bố. Source project này được chuẩn bị để Bố mở Xcode, ký và xuất IPA.

Target iOS: 17.0+.
