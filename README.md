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

## Giọng offline (tải về)
Tùy chọn "Giọng offline tải về" chạy hoàn toàn trên máy bằng [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache-2.0, qua Swift Package). Mô hình Piper VITS `vi_VN-vais1000-medium` (dữ liệu VAIS1000, giấy phép CC BY 4.0) không đóng gói trong app mà được tải ở lần dùng đầu (~64 MB) từ Hugging Face `csukuangfj/vits-piper-vi_VN-vais1000-medium` và GitHub release `k2-fsa/sherpa-onnx` (`lexicon-vi.txt`), lưu vào Application Support/Models. Chưa dùng bộ chuẩn hóa số (`vietnamese_tn.fst`).

Lưu ý khi build: không đặt `-derivedDataPath` trong `/tmp` (SwiftPM giải nén onnxruntime xcframework bị lỗi do symlink `/tmp`).
