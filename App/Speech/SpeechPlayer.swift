import Foundation
import AVFoundation
import MediaPlayer

/// Phát liên tục các đoạn của một chương, tự sang chương kế, chạy nền,
/// điều khiển ở màn hình khóa, đổi tốc độ, nhớ vị trí.
@MainActor
final class SpeechPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    nonisolated static let systemVoice = "system"
    private let synthesizer = AVSpeechSynthesizer()
    private var usingSystem = false
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var chapterIndex = 0
    @Published private(set) var chunkIndex = 0
    @Published private(set) var chunkCount = 0
    @Published private(set) var currentText = ""
    @Published var errorMessage: String?
    @Published var rate: Float {
        didSet { UserDefaults.standard.set(rate, forKey: "speechRate"); player?.rate = rate; updateNowPlaying() }
    }
    @AppStorage_Voice var voice: String

    private let client = GoogleTTSClient()
    private let local = LocalTTSEngine.shared

    /// Lấy âm thanh cho một đoạn theo giọng đã chọn (Google hoặc mô hình offline).
    nonisolated private static func fetchAudio(client: GoogleTTSClient, local: LocalTTSEngine, text: String, voice: String) async throws -> Data {
        if voice == LocalModelStore.voiceId { return try await local.audio(for: text) }
        return try await client.audio(for: text, voice: voice)
    }
    private var book: Book?
    private var chapters: [Chapter] = []
    private var chunks: [String] = []
    private var player: AVAudioPlayer?
    private var nextTask: Task<Data, Error>?
    private var nextIndex = -1
    private var playTask: Task<Void, Never>?
    private var commandsReady = false
    private var suppressFinish = false

    override init() {
        let saved = UserDefaults.standard.float(forKey: "speechRate")
        rate = saved == 0 ? 1.0 : saved
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Điều khiển

    func start(book: Book, chapters: [Chapter], chapter: Int, resume: Bool) {
        stop(save: false)
        self.book = book
        self.chapters = chapters
        let saved = resume ? Self.savedPosition(for: book) : nil
        let ch = min(max(saved?.chapter ?? chapter, 0), chapters.count - 1)
        loadChapter(ch, chunk: saved?.chunk ?? 0)
        configureSession()
        setupCommands()
        playCurrent()
    }

    func togglePause() {
        if usingSystem {
            if synthesizer.isSpeaking && !synthesizer.isPaused { synthesizer.pauseSpeaking(at: .immediate); isPlaying = false }
            else if synthesizer.isPaused { synthesizer.continueSpeaking(); isPlaying = true }
            else if !chunks.isEmpty { playCurrent() }
            updateNowPlaying(); savePosition(); return
        }
        guard let p = player else { if !chunks.isEmpty { playCurrent() }; return }
        if p.isPlaying { p.pause(); isPlaying = false } else { p.play(); isPlaying = true }
        updateNowPlaying()
        savePosition()
    }

    func stop(save: Bool = true) {
        if save { savePosition() }
        playTask?.cancel(); nextTask?.cancel(); nextTask = nil; nextIndex = -1
        player?.stop(); player = nil
        suppressFinish = true
        synthesizer.stopSpeaking(at: .immediate)
        isPlaying = false; isLoading = false
    }

    func skip(by delta: Int) {
        guard !chunks.isEmpty else { return }
        let target = chunkIndex + delta
        if target < 0 { jumpChapter(-1) } else if target >= chunks.count { jumpChapter(1) } else {
            chunkIndex = target; playCurrent()
        }
    }

    func jumpChapter(_ delta: Int) {
        let ch = chapterIndex + delta
        guard chapters.indices.contains(ch) else { return }
        loadChapter(ch, chunk: 0); playCurrent()
    }

    // MARK: - Phát

    private func loadChapter(_ ch: Int, chunk: Int) {
        chapterIndex = ch
        chunks = TextChunker.chunks(from: chapters[ch].title + ".\n" + chapters[ch].text)
        chunkCount = chunks.count
        chunkIndex = min(max(chunk, 0), max(chunks.count - 1, 0))
        currentText = chunks.isEmpty ? "" : chunks[chunkIndex]
        nextTask?.cancel(); nextTask = nil; nextIndex = -1
    }

    private func playCurrent() {
        playTask?.cancel()
        player?.stop()
        suppressFinish = true
        synthesizer.stopSpeaking(at: .immediate)
        guard chunks.indices.contains(chunkIndex) else { return }
        currentText = chunks[chunkIndex]
        let voice = self.voice
        usingSystem = (voice == Self.systemVoice)
        if usingSystem {
            let u = AVSpeechUtterance(string: currentText)
            u.voice = AVSpeechSynthesisVoice(language: "vi-VN")
            u.rate = min(max(AVSpeechUtteranceDefaultSpeechRate * rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
            suppressFinish = false
            synthesizer.speak(u)
            isPlaying = true; isLoading = false
            updateNowPlaying(); savePosition()
            return
        }
        isLoading = true
        let index = chunkIndex
        playTask = Task {
            do {
                let data: Data
                if nextIndex == index, let t = nextTask { data = try await t.value }
                else {
                    if voice == LocalModelStore.voiceId, LocalModelStore.shared.state != .installed { throw LocalTTSError.notInstalled }
                    data = try await Self.fetchAudio(client: client, local: local, text: chunks[index], voice: voice)
                }
                try Task.checkCancellation()
                let p = try AVAudioPlayer(data: data)
                p.enableRate = true
                p.delegate = self
                p.rate = rate
                p.play()
                player = p
                isPlaying = true; isLoading = false
                prefetch(index + 1, voice: voice)
                updateNowPlaying()
                savePosition()
            } catch is CancellationError {
            } catch {
                isLoading = false; isPlaying = false
                errorMessage = error.localizedDescription
            }
        }
    }

    private func prefetch(_ index: Int, voice: String) {
        guard chunks.indices.contains(index) else { return }
        let text = chunks[index]
        let client = self.client, local = self.local
        nextIndex = index
        nextTask = Task { try await Self.fetchAudio(client: client, local: local, text: text, voice: voice) }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in if flag { advance() } }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if suppressFinish { return }
            advance()
        }
    }

    private func advance() {
        if chunkIndex + 1 < chunks.count {
            chunkIndex += 1; playCurrent()
        } else if chapterIndex + 1 < chapters.count {
            loadChapter(chapterIndex + 1, chunk: 0); playCurrent()
        } else {
            isPlaying = false; savePosition()
        }
    }

    // MARK: - Hệ thống

    private func configureSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func setupCommands() {
        guard !commandsReady else { return }
        commandsReady = true
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.togglePause() }; return .success }
        c.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.togglePause() }; return .success }
        c.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.skip(by: 1) }; return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.skip(by: -1) }; return .success }
    }

    private func updateNowPlaying() {
        guard let book else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: chapters.indices.contains(chapterIndex) ? chapters[chapterIndex].title : book.title,
            MPMediaItemPropertyArtist: book.title,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0.0,
        ]
    }

    // MARK: - Vị trí đã nghe

    struct Position { let chapter: Int; let chunk: Int }

    static func savedPosition(for book: Book) -> Position? {
        guard let a = UserDefaults.standard.array(forKey: "pos-\(book.id)") as? [Int], a.count == 2 else { return nil }
        return Position(chapter: a[0], chunk: a[1])
    }

    private func savePosition() {
        guard let book else { return }
        UserDefaults.standard.set([chapterIndex, chunkIndex], forKey: "pos-\(book.id)")
    }
}

/// Giọng đọc, lưu trong UserDefaults.
@propertyWrapper
struct AppStorage_Voice {
    var wrappedValue: String {
        get { UserDefaults.standard.string(forKey: "ttsVoice")
            ?? ((KeychainStore.get(GoogleTTSClient.keyAccount) ?? "").isEmpty ? SpeechPlayer.systemVoice : GoogleTTSClient.defaultVoice) }
        set { UserDefaults.standard.set(newValue, forKey: "ttsVoice") }
    }
}
