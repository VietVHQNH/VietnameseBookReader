import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var player: SpeechPlayer
    @StateObject private var models = LocalModelStore.shared
    @State private var key = KeychainStore.get(GoogleTTSClient.keyAccount) ?? ""
    @State private var voice = UserDefaults.standard.string(forKey: "ttsVoice")
        ?? ((KeychainStore.get(GoogleTTSClient.keyAccount) ?? "").isEmpty ? SpeechPlayer.systemVoice : GoogleTTSClient.defaultVoice)

    private let voices = [
        ("system", "Giọng có sẵn của iPhone (miễn phí, offline)"),
        (LocalModelStore.voiceId, "Giọng offline tải về (VAIS1000, miễn phí)"),
        ("vi-VN-Neural2-A", "Nữ (Neural2-A)"),
        ("vi-VN-Neural2-D", "Nam (Neural2-D)"),
        ("vi-VN-Wavenet-A", "Nữ (Wavenet-A)"),
        ("vi-VN-Wavenet-B", "Nam (Wavenet-B)"),
        ("vi-VN-Wavenet-C", "Nữ (Wavenet-C)"),
        ("vi-VN-Wavenet-D", "Nam (Wavenet-D)"),
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Google Cloud Text-to-Speech") {
                    SecureField("API key", text: $key)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Text("Key được lưu trong Keychain trên máy này.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Giọng offline (VAIS1000)") {
                    switch models.state {
                    case .notInstalled:
                        Button("Tải giọng (~64 MB)") { models.download() }
                    case .downloading(let p):
                        ProgressView(value: p) { Text("Đang tải… \(Int(p * 100))%") }
                        Button("Hủy", role: .cancel) { models.cancel() }
                    case .installed:
                        Text("Đã cài, dung lượng \(models.installedSizeText)")
                        Button("Xóa giọng", role: .destructive) { models.delete() }
                    case .failed(let m):
                        Text(m).foregroundStyle(.red).font(.footnote)
                        Button("Thử tải lại") { models.download() }
                    }
                    Text("Chạy hoàn toàn trên máy bằng sherpa-onnx (Apache-2.0). Mô hình Piper VITS vi_VN-vais1000-medium, dữ liệu VAIS1000, giấy phép CC BY 4.0.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Giọng đọc") {
                    Picker("Giọng", selection: $voice) {
                        ForEach(voices, id: \.0) { Text($0.1).tag($0.0) }
                    }
                }
            }
            .navigationTitle("Cài đặt giọng đọc")
            .toolbar {
                Button("Xong") {
                    KeychainStore.set(key.trimmingCharacters(in: .whitespacesAndNewlines), for: GoogleTTSClient.keyAccount)
                    player.voice = voice
                    dismiss()
                }
            }
        }
    }
}
