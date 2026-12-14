# So sánh TTS tiếng Việt chạy offline (thử trên MacBook, Apple silicon, CPU)

Câu thử: `sentences.txt` (bản gốc) và `sentences_norm.txt` (số/ngày đã viết thành chữ; dùng chung cho mọi mô hình, nên chưa đo khả năng tự chuẩn hóa số của từng mô hình). Riêng Piper/sherpa phải đổi sang chữ thường vì lexicon chỉ có chữ thường. RTF = thời gian sinh / thời lượng âm thanh (càng nhỏ càng nhanh), đo từ lần chạy thứ 2 trở đi trên CPU Mac (không GPU), Python 3.10, 1 luồng sinh. File WAV nằm ở `Samples/tts-compare/<tên>/cau1..3.wav` (không commit lên GitHub).

| Thư mục | Mô hình | Giấy phép | Dung lượng tải | Tần số | RTF (Mac) | Chạy được? | Đường lên iPhone |
|---|---|---|---|---|---|---|---|
| `piper-vais1000` | Piper VITS vais1000-medium (đối chứng, sherpa-onnx) | CC BY 4.0 (dữ liệu VAIS1000) | 64 MB | 22,05 kHz | 0,05 | Có | Đã tích hợp (sherpa-onnx SPM) |
| `piper-25hours-single-low` | Piper VITS 25hours_single-low (sherpa-onnx, dùng lexicon-vi của vais1000) | theo model card | 67 MB (bản int8 21 MB) | 16 kHz | 0,04 | Có (lexicon không khớp hẳn, xem lưu ý) | Cùng đường sherpa-onnx |
| `vieneu-v3-nano` (Minh Quân), `vieneu-v3-nano-MyDuyen` (Mỹ Duyên, nữ Bắc đọc truyện) | VieNeu-TTS v3 Nano (48M tham số, ONNX, flow-matching) | Apache-2.0 | ~270 MB (+ ~110 MB nếu dùng clone giọng) | 24 kHz | 0,13–0,24 | Có | Có ONNX; cần tự viết pipeline (tokenizer + g2p `sea-g2p` + vòng Euler) bằng onnxruntime iOS, chưa có SDK iOS |
| `vieneu-v3-turbo-fp32` (giọng mặc định), `vieneu-v3-turbo-ThienMinh` (nam kể chuyện) | VieNeu-TTS v3 Turbo (ONNX fp32, qua SDK `vieneu`) | Apache-2.0 (code); xem thẻ model | ~494 MB + 86 MB codec | 48 kHz | 0,22–0,27 | Có | Có ONNX nhưng nặng (~580 MB, int8 nhỏ ~4x nhưng cần CPU có VNNI, chưa thử trên Apple); cần viết lại pipeline, rủi ro cao |
| `mms-tts-vie` | Meta MMS-TTS tiếng Việt (VITS, PyTorch) | CC BY-NC 4.0 (không dùng thương mại; chỉ để so sánh) | ~70 MB | 16 kHz | 0,14–0,17 | Có | Chỉ PyTorch (cần xuất ONNX); giấy phép không phù hợp phát hành |
| — | Kokoro-Vietnamese `phan-kim-tu` (có kokoro_vi.onnx) | Apache-2.0 | — | 24 kHz | — | BỎ QUA: repo bị gate (cần đăng nhập HF + được duyệt truy cập) | — |
| — | Kokoro-Vietnamese `anphunl` (chỉ .pth, không ONNX) | Apache-2.0 | — | 24 kHz | — | CHƯA CHẠY: cần `pip install git+https://github.com/iamdinhthuan/Kokoro-Vietnamese` (gói + `vig2p` + torch); lệnh cài từ GitHub bị công cụ tự động chặn nên chưa thử. Có thể thử lại sau khi Việt đồng ý cài | Cần xuất ONNX (không có sẵn) |

## Lỗi/phát hiện quan trọng cho bản Piper hiện tại (đây có thể là lý do "giọng chán")
1. **sherpa-onnx v2 không tự đổi chữ hoa thành chữ thường**; `lexicon-vi.txt` chỉ có từ viết thường. Từ viết hoa ("Bà", "Cậu"...) bị **bỏ qua hoàn toàn** (log `OOV word skipped`). App hiện chưa chuyển chữ thường trước khi sinh, nên mất chữ đầu câu và tên riêng. Cần `text.lowercased()` trong `LocalTTSEngine`.
2. Một số từ rất thông dụng như "bà", "nhà" vẫn bị `OOV` dù có trong lexicon (có thể do phoneme không có trong `tokens.txt`), dấu ngoặc kép `"` cũng bị bỏ. Cần tách dấu câu, và kiểm tra thêm các từ bị bỏ (log `OOV`) hoặc bổ sung lexicon.
3. Chưa dùng bộ chuẩn hóa số/ngày (`vietnamese_tn.fst`).

## Nhận xét nhanh
- Về tốc độ: tất cả đều nhanh hơn thời gian thực trên Mac (RTF < 0,3). Trên iPhone dự kiến chậm hơn 2–5 lần so với Mac; VieNeu Nano/Turbo sẽ sát ngưỡng realtime, cần thử thực tế.
- Về chất lượng: cần Việt nghe và chọn. Gợi ý nghe theo thứ tự: `vieneu-v3-turbo-*` (48 kHz, thường tự nhiên nhất theo tác giả), `vieneu-v3-nano-*`, `piper-vais1000`, `mms-tts-vie`, `piper-25hours-single-low`.
- Về triển khai iPhone: Piper (sherpa-onnx) dễ nhất, đã chạy. VieNeu có ONNX và Apache-2.0 nhưng chưa có thư viện Swift/iOS, phải tự nối tokenizer, g2p (`sea-g2p` là Python) và vòng suy luận; nên chỉ làm nếu chất giọng đáng kể so với Piper.
