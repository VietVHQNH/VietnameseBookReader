import Foundation
import CryptoKit

enum TTSError: LocalizedError {
    case missingKey, http(Int, String), badResponse

    var errorDescription: String? {
        switch self {
        case .missingKey: return "Chưa nhập Google API key. Vào Cài đặt giọng đọc để nhập."
        case .http(let code, let msg): return "Google TTS lỗi \(code): \(msg)"
        case .badResponse: return "Phản hồi từ Google TTS không hợp lệ."
        }
    }
}

/// Gọi Google Cloud Text-to-Speech (REST) và cache MP3 trên đĩa để đỡ tốn phí.
final class GoogleTTSClient {
    static let keyAccount = "googleTTSKey"
    static let defaultVoice = "vi-VN-Neural2-A"

    private let cacheDir: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("tts", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    func audio(for text: String, voice: String) async throws -> Data {
        let file = cacheDir.appendingPathComponent(Self.hash(voice + "|" + text) + ".mp3")
        if let cached = try? Data(contentsOf: file) { return cached }

        guard let key = KeychainStore.get(Self.keyAccount), !key.isEmpty else { throw TTSError.missingKey }
        var comps = URLComponents(string: "https://texttospeech.googleapis.com/v1/text:synthesize")!
        comps.queryItems = [URLQueryItem(name: "key", value: key)]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "input": ["text": text],
            "voice": ["languageCode": "vi-VN", "name": voice],
            "audioConfig": ["audioEncoding": "MP3"],
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
                .flatMap { ($0["error"] as? [String: Any])?["message"] as? String } ?? ""
            throw TTSError.http(status, msg)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let b64 = json["audioContent"] as? String,
              let audio = Data(base64Encoded: b64) else { throw TTSError.badResponse }
        try? audio.write(to: file)
        return audio
    }

    private static func hash(_ s: String) -> String {
        SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
