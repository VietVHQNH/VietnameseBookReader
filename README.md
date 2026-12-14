# Đọc Truyện (VietnameseBookReader)

App iOS native (SwiftUI) để nghe truyện: mở file epub hoặc lấy chương từ web (chuẩn: sangtacviet), đọc thành tiếng bằng Google Cloud Text-to-Speech.

## Kế hoạch
1. Khung app và đọc epub (bước hiện tại)
2. Đọc thành tiếng bằng Google TTS, phát nền, màn hình khóa, tốc độ, nhớ vị trí
3. Nghe truyện từ sangtacviet theo link chương, tự sang chương sau

## Chạy thử (cần MacBook có Xcode 15+)
```
brew install xcodegen
xcodegen generate
open VietnameseBookReader.xcodeproj
```
Chọn iPhone của anh, đặt Team là Apple ID cá nhân (Signing & Capabilities), rồi Run. Với Apple ID miễn phí, app hết hạn sau 7 ngày và cần cài lại.
