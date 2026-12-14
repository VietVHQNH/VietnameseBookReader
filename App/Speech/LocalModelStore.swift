import Foundation

/// Quản lý mô hình TTS tiếng Việt chạy offline (Piper VITS vais1000, CC BY 4.0).
/// Mô hình không nằm trong app: tải ở lần dùng đầu vào Application Support/Models.
@MainActor
final class LocalModelStore: ObservableObject {
    static let shared = LocalModelStore()
    nonisolated static let voiceId = "local-vais1000"

    enum State: Equatable { case notInstalled, downloading(Double), installed, failed(String) }

    struct Item { let name: String; let url: String; let approxBytes: Int64 }
    static let items: [Item] = [
        .init(name: "vi_VN-vais1000-medium.onnx",
              url: "https://huggingface.co/csukuangfj/vits-piper-vi_VN-vais1000-medium/resolve/main/vi_VN-vais1000-medium.onnx",
              approxBytes: 63_000_000),
        .init(name: "tokens.txt",
              url: "https://huggingface.co/csukuangfj/vits-piper-vi_VN-vais1000-medium/resolve/main/tokens.txt",
              approxBytes: 2_000),
        .init(name: "lexicon-vi.txt",
              url: "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/lexicon-vi.txt",
              approxBytes: 403_469),
    ]

    @Published private(set) var state: State = .notInstalled

    nonisolated static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Models/vais1000", isDirectory: true)
    }

    private var task: Task<Void, Never>?

    init() { refresh() }

    func refresh() {
        let fm = FileManager.default
        let ok = Self.items.allSatisfy { fm.fileExists(atPath: Self.directory.appendingPathComponent($0.name).path) }
        if case .downloading = state { return }
        state = ok ? .installed : .notInstalled
    }

    var installedSizeText: String {
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.directory, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let total = files.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }

    func download() {
        if case .downloading = state { return }
        state = .downloading(0)
        task = Task {
            do {
                let fm = FileManager.default
                try fm.createDirectory(at: Self.directory, withIntermediateDirectories: true)
                let total = Double(Self.items.reduce(0) { $0 + $1.approxBytes })
                var done: Double = 0
                for item in Self.items {
                    let dest = Self.directory.appendingPathComponent(item.name)
                    if fm.fileExists(atPath: dest.path) { done += Double(item.approxBytes); continue }
                    let base = done
                    let tmp = try await Downloader.download(URL(string: item.url)!) { frac in
                        Task { @MainActor in self.state = .downloading(min((base + frac * Double(item.approxBytes)) / total, 0.99)) }
                    }
                    try? fm.removeItem(at: dest)
                    try fm.moveItem(at: tmp, to: dest)
                    done += Double(item.approxBytes)
                }
                state = .installed
            } catch is CancellationError {
                state = .notInstalled
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }

    func cancel() { task?.cancel() }

    func delete() {
        try? FileManager.default.removeItem(at: Self.directory)
        LocalTTSEngine.shared.unload()
        state = .notInstalled
    }
}

/// Tải một file kèm báo tiến độ.
private final class Downloader: NSObject, URLSessionDownloadDelegate {
    private var cont: CheckedContinuation<URL, Error>?
    private let progress: (Double) -> Void
    private var session: URLSession?

    init(progress: @escaping (Double) -> Void) { self.progress = progress }

    static func download(_ url: URL, progress: @escaping (Double) -> Void) async throws -> URL {
        let d = Downloader(progress: progress)
        let session = URLSession(configuration: .default, delegate: d, delegateQueue: nil)
        d.session = session
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<URL, Error>) in
                d.cont = c
                session.downloadTask(with: url).resume()
            }
        } onCancel: { session.invalidateAndCancel() }
    }

    func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didWriteData _: Int64,
                    totalBytesWritten w: Int64, totalBytesExpectedToWrite e: Int64) {
        if e > 0 { progress(Double(w) / Double(e)) }
    }

    func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let status = (t.response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            cont?.resume(throwing: TTSError.http(status, "Tải mô hình thất bại")); cont = nil; s.finishTasksAndInvalidate(); return
        }
        let keep = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do { try FileManager.default.moveItem(at: location, to: keep); cont?.resume(returning: keep) }
        catch { cont?.resume(throwing: error) }
        cont = nil
        s.finishTasksAndInvalidate()
    }

    func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error, let c = cont { c.resume(throwing: error); cont = nil }
        s.finishTasksAndInvalidate()
    }
}
