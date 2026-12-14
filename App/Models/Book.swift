import Foundation

/// Một cuốn sách đã nhập vào thư viện (lưu trong Documents/Books).
struct Book: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var author: String
    /// Tên file epub trong thư mục Books.
    var fileName: String
}

struct Chapter: Identifiable, Equatable {
    let id: Int
    let title: String
    let text: String
}
