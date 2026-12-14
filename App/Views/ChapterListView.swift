import SwiftUI

struct ChapterListView: View {
    @EnvironmentObject var library: LibraryStore
    let book: Book
    @State private var chapters: [Chapter] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        Group {
            if loading {
                ProgressView("Đang mở sách…")
            } else if let error {
                Text(error).foregroundStyle(.red).padding()
            } else {
                List(chapters) { chapter in
                    NavigationLink(chapter.title) { ReaderView(book: book, chapters: chapters, index: chapter.id) }
                }
            }
        }
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let url = library.fileURL(for: book)
            do {
                let content = try await Task.detached { try EPUBParser.parse(url: url) }.value
                chapters = content.chapters
            } catch {
                self.error = error.localizedDescription
            }
            loading = false
        }
    }
}
