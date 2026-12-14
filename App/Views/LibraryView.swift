import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject var library: LibraryStore
    @State private var showImporter = false

    var body: some View {
        NavigationStack {
            Group {
                if library.books.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "books.vertical").font(.system(size: 48)).foregroundStyle(.secondary)
                        Text("Chưa có sách nào").font(.headline)
                        Text("Bấm + để thêm file epub từ ứng dụng Tệp.").foregroundStyle(.secondary)
                    }
                } else {
                    List {
                        ForEach(library.books) { book in
                            NavigationLink(value: book) {
                                VStack(alignment: .leading) {
                                    Text(book.title).font(.headline)
                                    if !book.author.isEmpty {
                                        Text(book.author).font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .onDelete(perform: library.delete)
                    }
                }
            }
            .navigationTitle("Thư viện")
            .toolbar {
                Button { showImporter = true } label: { Image(systemName: "plus") }
            }
            .navigationDestination(for: Book.self) { ChapterListView(book: $0) }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [UTType(filenameExtension: "epub") ?? .data]) { result in
                if case .success(let url) = result { library.importBook(from: url) }
            }
            .alert("Lỗi", isPresented: Binding(get: { library.errorMessage != nil },
                                               set: { if !$0 { library.errorMessage = nil } })) {
                Button("Đóng", role: .cancel) {}
            } message: { Text(library.errorMessage ?? "") }
        }
    }
}

extension Book: Hashable {}
