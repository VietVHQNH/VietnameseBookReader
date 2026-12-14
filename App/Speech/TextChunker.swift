import Foundation

/// Cắt văn bản thành các đoạn ngắn (theo câu) để gửi Google TTS.
/// Giới hạn của Google là 5000 byte mỗi lần; tiếng Việt có dấu ~2-3 byte/ký tự
/// nên dùng ngưỡng 700 ký tự.
enum TextChunker {
    static func chunks(from text: String, maxLength: Int = 700) -> [String] {
        var result: [String] = []
        for paragraph in text.components(separatedBy: "\n") {
            let p = paragraph.trimmingCharacters(in: .whitespaces)
            if p.isEmpty { continue }
            var current = ""
            p.enumerateSubstrings(in: p.startIndex..., options: .bySentences) { sentence, _, _, _ in
                guard let s = sentence else { return }
                if current.count + s.count > maxLength, !current.isEmpty {
                    result.append(current.trimmingCharacters(in: .whitespaces))
                    current = ""
                }
                if s.count > maxLength {
                    result.append(contentsOf: split(s, maxLength))
                } else {
                    current += s
                }
            }
            if !current.trimmingCharacters(in: .whitespaces).isEmpty {
                result.append(current.trimmingCharacters(in: .whitespaces))
            }
        }
        return result
    }

    private static func split(_ s: String, _ maxLength: Int) -> [String] {
        var out: [String] = [], current = ""
        for word in s.split(separator: " ") {
            if current.count + word.count + 1 > maxLength, !current.isEmpty {
                out.append(current); current = ""
            }
            current += (current.isEmpty ? "" : " ") + word
        }
        if !current.isEmpty { out.append(current) }
        return out
    }
}
