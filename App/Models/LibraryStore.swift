import Foundation

/// Quản lý thư viện: sao chép epub vào Documents/Books và lưu danh sách bằng JSON.
@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var books: [Book] = []
    @Published var errorMessage: String?

    private let fm = FileManager.default
    private var documents: URL { fm.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    private var booksDir: URL { documents.appendingPathComponent("Books", isDirectory: true) }
    private var indexURL: URL { documents.appendingPathComponent("library.json") }

    init() {
        try? fm.createDirectory(at: booksDir, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: indexURL),
           let list = try? JSONDecoder().decode([Book].self, from: data) {
            books = list
        }
    }

    func fileURL(for book: Book) -> URL { booksDir.appendingPathComponent(book.fileName) }

    func importBook(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let id = UUID()
            let fileName = "\(id.uuidString).epub"
            let dest = booksDir.appendingPathComponent(fileName)
            try fm.copyItem(at: url, to: dest)
            let content: EPUBContent
            do { content = try EPUBParser.parse(url: dest) } catch {
                try? fm.removeItem(at: dest)
                throw error
            }
            books.append(Book(id: id, title: content.title, author: content.author, fileName: fileName))
            save()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(at offsets: IndexSet) {
        for i in offsets { try? fm.removeItem(at: fileURL(for: books[i])) }
        books.remove(atOffsets: offsets)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(books) { try? data.write(to: indexURL) }
    }
}
