import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var player: SpeechPlayer
    @State private var key = KeychainStore.get(GoogleTTSClient.keyAccount) ?? ""
    @State private var voice = UserDefaults.standard.string(forKey: "ttsVoice")
        ?? ((KeychainStore.get(GoogleTTSClient.keyAccount) ?? "").isEmpty ? SpeechPlayer.systemVoice : GoogleTTSClient.defaultVoice)

    private let voices = [
        ("system", "Giọng có sẵn của iPhone (miễn phí, offline)"),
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
