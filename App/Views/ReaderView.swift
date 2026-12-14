import SwiftUI

struct ReaderView: View {
    @EnvironmentObject var player: SpeechPlayer
    let book: Book
    let chapters: [Chapter]
    @State var index: Int
    @State private var showSettings = false
    @AppStorage("readerFontSize") private var fontSize: Double = 18

    private var listening: Bool { player.chunkCount > 0 && (player.isPlaying || player.isLoading || !player.currentText.isEmpty) }

    var body: some View {
        let chapter = chapters[index]
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(chapter.title).font(.title2.bold())
                Text(chapter.text).font(.system(size: fontSize)).lineSpacing(6)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .id(index)
        .navigationTitle("\(index + 1)/\(chapters.count)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: { Image(systemName: "gearshape") }
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Button { index -= 1 } label: { Image(systemName: "chevron.left") }.disabled(index == 0)
                Spacer()
                Stepper("Cỡ chữ", value: $fontSize, in: 14...32, step: 2).labelsHidden()
                Spacer()
                Button { index += 1 } label: { Image(systemName: "chevron.right") }.disabled(index == chapters.count - 1)
            }
        }
        .safeAreaInset(edge: .bottom) { playerBar }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .alert("Lỗi", isPresented: Binding(get: { player.errorMessage != nil },
                                           set: { if !$0 { player.errorMessage = nil } })) {
            Button("Đóng", role: .cancel) {}
        } message: { Text(player.errorMessage ?? "") }
    }

    @ViewBuilder private var playerBar: some View {
        VStack(spacing: 8) {
            if listening {
                Text(player.currentText).font(.footnote).lineLimit(2).foregroundStyle(.secondary)
                Text("Chương \(player.chapterIndex + 1) · đoạn \(player.chunkIndex + 1)/\(player.chunkCount)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            HStack(spacing: 24) {
                Button { player.jumpChapter(-1) } label: { Image(systemName: "backward.end.fill") }.disabled(!listening)
                Button { player.skip(by: -1) } label: { Image(systemName: "gobackward") }.disabled(!listening)
                Button { toggle() } label: {
                    if player.isLoading { ProgressView() }
                    else { Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 40)) }
                }
                Button { player.skip(by: 1) } label: { Image(systemName: "goforward") }.disabled(!listening)
                Button { player.jumpChapter(1) } label: { Image(systemName: "forward.end.fill") }.disabled(!listening)
            }
            HStack {
                Image(systemName: "speedometer")
                Slider(value: Binding(get: { Double(player.rate) }, set: { player.rate = Float($0) }), in: 0.5...2.0, step: 0.1)
                Text(String(format: "%.1fx", player.rate)).font(.caption).monospacedDigit()
            }
        }
        .padding(.horizontal).padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }

    private func toggle() {
        if listening { player.togglePause() }
        else { player.start(book: book, chapters: chapters, chapter: index, resume: false) }
    }
}
