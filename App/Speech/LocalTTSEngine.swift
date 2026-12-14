import Foundation
import CryptoKit
import SherpaOnnx

/// TTS offline bằng sherpa-onnx (Piper VITS tiếng Việt). Sinh WAV 16-bit mono, cache trên đĩa.
final class LocalTTSEngine {
    static let shared = LocalTTSEngine()

    private let queue = DispatchQueue(label: "local-tts", qos: .userInitiated)
    private var tts: SherpaOnnxOfflineTtsWrapper?
    /// Thống kê lần sinh gần nhất, để đo realtime factor.
    private(set) var lastStats = ""

    private let cacheDir: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("tts-local", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    func unload() { queue.async { self.tts = nil } }

    func audio(for text: String) async throws -> Data {
        let file = cacheDir.appendingPathComponent(Self.hash("vais1000-v2|" + text) + ".wav")
        if let cached = try? Data(contentsOf: file) { return cached }
        let data: Data = try await withCheckedThrowingContinuation { cont in
            queue.async {
                do { cont.resume(returning: try self.generate(text)) }
                catch { cont.resume(throwing: error) }
            }
        }
        try? data.write(to: file)
        return data
    }

    private func generate(_ text: String) throws -> Data {
        let dir = LocalModelStore.directory
        if tts == nil {
            let vits = sherpaOnnxOfflineTtsVitsModelConfig(
                model: dir.appendingPathComponent("vi_VN-vais1000-medium.onnx").path,
                lexicon: dir.appendingPathComponent("lexicon-vi.txt").path,
                tokens: dir.appendingPathComponent("tokens.txt").path)
            let model = sherpaOnnxOfflineTtsModelConfig(vits: vits, numThreads: 2)
            var config = sherpaOnnxOfflineTtsConfig(model: model)
            tts = SherpaOnnxOfflineTtsWrapper(config: &config)
        }
        guard let tts, tts.tts != nil else {
            self.tts = nil
            throw LocalTTSError.modelLoad
        }
        let t0 = Date()
        let audio = tts.generate(text: Self.normalize(text), sid: 0, speed: 1.0)
        let samples = audio.samples
        let rate = Int(audio.sampleRate)
        guard !samples.isEmpty, rate > 0 else { throw LocalTTSError.empty }
        let gen = Date().timeIntervalSince(t0)
        let dur = Double(samples.count) / Double(rate)
        lastStats = String(format: "local-tts: %d samples @%dHz = %.2fs audio, gen %.2fs, RTF %.2f", samples.count, rate, dur, gen, gen / dur)
        NSLog("%@", lastStats)
        return Self.wav(samples: samples, sampleRate: rate)
    }

    static func wav(samples: [Float], sampleRate: Int) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
        func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
        let bytes = UInt32(samples.count * 2)
        d.append("RIFF".data(using: .ascii)!); u32(36 + bytes)
        d.append("WAVEfmt ".data(using: .ascii)!); u32(16); u16(1); u16(1)
        u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2)); u16(2); u16(16)
        d.append("data".data(using: .ascii)!); u32(bytes)
        var pcm = [Int16](); pcm.reserveCapacity(samples.count)
        for s in samples { pcm.append(Int16(max(-1, min(1, s)) * 32767).littleEndian) }
        pcm.withUnsafeBytes { d.append(contentsOf: $0) }
        return d
    }

    /// Lexicon tiếng Việt của sherpa-onnx chỉ có chữ thường; chữ hoa bị bỏ qua (OOV).
    /// Dấu ngoặc/ngoặc kép cũng không có trong lexicon nên đổi thành dấu phẩy để ngắt nghỉ.
    static func normalize(_ text: String) -> String {
        var t = text.lowercased()
        for q in ["\"", "“", "”", "‘", "’", "«", "»", "(", ")", "[", "]", "—", "–", "…"] {
            t = t.replacingOccurrences(of: q, with: ", ")
        }
        t = t.replacingOccurrences(of: #"[ ]{2,}"#, with: " ", options: .regularExpression)
        return t
    }

    private static func hash(_ s: String) -> String {
        SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

enum LocalTTSError: LocalizedError {
    case modelLoad, empty, notInstalled
    var errorDescription: String? {
        switch self {
        case .modelLoad: return "Không nạp được mô hình giọng offline."
        case .empty: return "Mô hình không tạo ra âm thanh."
        case .notInstalled: return "Chưa tải giọng offline. Vào Cài đặt giọng đọc > Tải giọng."
        }
    }
}
