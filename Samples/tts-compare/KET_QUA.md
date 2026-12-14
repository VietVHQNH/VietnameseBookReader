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


## Giọng preset thêm (thư mục `voices-more/`, câu 1, chỉ trên máy, không push WAV)
Bản Nano có 11 giọng, Turbo có 25 giọng; bảng dưới bỏ các giọng đã có ở mục trên (Nano Minh Quân, Nano Mỹ Duyên, Turbo giọng mặc định, Turbo Thiện Minh). Thư viện không cung cấp thông tin tuổi giọng, nên cột F0 là cao độ trung vị đo bằng librosa pyin (Hz) làm tham khảo: nữ càng thấp càng "trầm/chín", nam càng thấp càng trầm. Nano Mỹ Duyên ("em bé") là giọng cao nhất nhóm Nano nữ, nên nên thử các giọng nữ F0 ~200 Hz bên dưới. RTF là của lần sinh câu 1 trên CPU Mac.

| Bản | Giọng | Giới | Vùng | Phong cách | F0 trung vị | RTF | File |
|---|---|---|---|---|---|---|---|
| nano | Adam | Nam | Nam | Giọng đọc tự nhiên | 116 Hz | 0.163 | `v3nano-Adam.wav` |
| nano | Ái Hân | Nữ | Nam | Phong cách tin tức | 196 Hz | 0.126 | `v3nano-ÁiHân.wav` |
| nano | Đức Trí | Nam | Bắc | Phong cách đọc truyện | 94 Hz | 0.122 | `v3nano-ĐứcTrí.wav` |
| nano | Hữu Quân | Nam | Bắc | Phong cách tin tức | 158 Hz | 0.135 | `v3nano-HữuQuân.wav` |
| nano | Xuân Tiên | Nữ | Bắc | Phong cách tin tức | 224 Hz | 0.129 | `v3nano-XuânTiên.wav` |
| nano | Mai Anh | Nữ | Bắc | Phong cách tin tức | 203 Hz | 0.125 | `v3nano-MaiAnh.wav` |
| nano | Trúc Ly | Nữ | Bắc | Phong cách tự nhiên | 248 Hz | 0.125 | `v3nano-TrúcLy.wav` |
| nano | Anh Khôi | Nam | Bắc | Phong cách kể chuyện | 105 Hz | 0.133 | `v3nano-AnhKhôi.wav` |
| nano | Mạnh Dũng | Nam | Bắc | Phong cách tự nhiên | 164 Hz | 0.134 | `v3nano-MạnhDũng.wav` |
| turbo | Adam bựa | Nam | Bắc | Phong cách tự nhiên | 162 Hz | 0.239 | `v3turbo-Adambựa.wav` |
| turbo | Trúc Ly | Nữ | Bắc | Phong cách tự nhiên | 258 Hz | 0.219 | `v3turbo-TrúcLy.wav` |
| turbo | Mai Anh | Nữ | Bắc | Phong cách tin tức | 205 Hz | 0.223 | `v3turbo-MaiAnh.wav` |
| turbo | Hải Đăng | Nam | Bắc | Phong cách tự nhiên | 149 Hz | 0.221 | `v3turbo-HảiĐăng.wav` |
| turbo | Thùy Dung | Nữ | Nam | Phong cách tin tức | 214 Hz | 0.22 | `v3turbo-ThùyDung.wav` |
| turbo | Thiền Tâm Đức | Nam | Bắc | Phong cách kể chuyện | 102 Hz | 0.221 | `v3turbo-ThiềnTâmĐức.wav` |
| turbo | Ngọc Huyền | Nữ | Bắc | Giọng đọc tự nhiên | 209 Hz | 0.217 | `v3turbo-NgọcHuyền.wav` |
| turbo | Quang Sơn | Nam | Trung | Phong cách tự nhiên | 145 Hz | 0.211 | `v3turbo-QuangSơn.wav` |
| turbo | Ngọc Trân | Nữ | Trung | Phong cách tự nhiên | 198 Hz | 0.215 | `v3turbo-NgọcTrân.wav` |
| turbo | Minh Đức | Nam | Bắc | Phong cách tin tức | 166 Hz | 0.219 | `v3turbo-MinhĐức.wav` |
| turbo | Phạm Tuyên | Nam | Bắc | Phong cách tự nhiên | 97 Hz | 0.223 | `v3turbo-PhạmTuyên.wav` |
| turbo | Thái Sơn | Nam | Nam | Phong cách kể chuyện | 126 Hz | 0.219 | `v3turbo-TháiSơn.wav` |
| turbo | Xuân Vĩnh | Nam | Bắc | Phong cách tự nhiên | 106 Hz | 0.215 | `v3turbo-XuânVĩnh.wav` |
| turbo | Thanh Bình | Nam | Bắc | Phong cách kể chuyện | 142 Hz | 0.221 | `v3turbo-ThanhBình.wav` |
| turbo | Ngọc Linh | Nữ | Bắc | Phong cách kể chuyện | 208 Hz | 0.218 | `v3turbo-NgọcLinh.wav` |
| turbo | Đoan Trang | Nữ | Bắc | Phong cách tự nhiên | 233 Hz | 0.218 | `v3turbo-ĐoanTrang.wav` |
| turbo | Thục Đoan | Nữ | Nam | Phong cách kể chuyện | 257 Hz | 0.224 | `v3turbo-ThụcĐoan.wav` |
| turbo | Minh Triết | Nam | Nam | Phong cách tin tức | 148 Hz | 0.223 | `v3turbo-MinhTriết.wav` |
| turbo | Mỹ Duyên | Nữ | Nam | Phong cách đọc truyện | 230 Hz | 0.226 | `v3turbo-MỹDuyên.wav` |
| turbo | Quỳnh Anh | Nữ | Bắc | Phong cách đọc truyện | 213 Hz | 0.224 | `v3turbo-QuỳnhAnh.wav` |
| turbo | Đức Trí | Nam | Nam | Phong cách đọc truyện | 103 Hz | 0.228 | `v3turbo-ĐứcTrí.wav` |
| turbo | Kim Thanh | Nữ | Nam | Phong cách đọc truyện | 230 Hz | 0.221 | `v3turbo-KimThanh.wav` |
| turbo | Adam | Nam | Nam | Giọng đọc tự nhiên | 95 Hz | 0.223 | `v3turbo-Adam.wav` |
| turbo | Quốc Tuấn | Nam | Bắc | Phong cách tự nhiên | 150 Hz | 0.229 | `v3turbo-QuốcTuấn.wav` |

**Nhân bản giọng (chỉ thử nghiệm):** cả Nano và Turbo hỗ trợ `infer(text, ref_audio=clip.wav)` (clip 3–8 s, tự khử nhiễu). Đã thử Nano với clip tham chiếu tự tạo bằng `say -v Linh` (giọng Linh của macOS, 4,7 s, 24 kHz) chỉ để kiểm tra khả năng, không dùng để phát hành: `voices-more/v3nano-CLONE-macOS-Linh.wav` (F0 229 Hz). Lần chạy đầu RTF 3,1 vì phải tải thêm 3 graph nhân bản (~110 MB); các lần sau nhanh hơn. Nếu dùng nhân bản thật, cần clip giọng có quyền sử dụng hợp pháp.

**Đề xuất nghe trước (giọng trưởng thành hơn Mỹ Duyên):** `nano-ÁiHân` (nữ, F0 196), `nano-MaiAnh` (nữ, F0 203, kiểu tin tức), `nano-ĐứcTrí` (nam trầm, F0 94, đọc truyện). Bản Turbo (nghe tốt hơn nhưng nặng): `turbo-NgọcTrân`, `turbo-NgọcLinh` (nữ kể chuyện), `turbo-ThiềnTâmĐức`/`turbo-ĐứcTrí` (nam trầm).
