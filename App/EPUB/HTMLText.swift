import Foundation

/// Chuyển XHTML của epub thành văn bản thuần, giữ ngắt đoạn.
enum HTMLText {
    static func plainText(from html: String) -> String {
        var s = html
        s = replace(s, #"(?is)<(script|style|head)[^>]*>.*?</\1>"#, "")
        s = replace(s, #"(?i)<br\s*/?>"#, "\n")
        s = replace(s, #"(?i)</(p|div|h[1-6]|li|tr|blockquote)>"#, "\n\n")
        s = replace(s, #"<[^>]+>"#, "")
        s = decodeEntities(s)
        s = replace(s, #"[ \t\u{00A0}]+"#, " ")
        s = replace(s, #" ?\n ?"#, "\n")
        s = replace(s, #"\n{3,}"#, "\n\n")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Tiêu đề chương: thẻ h1/h2/h3 đầu tiên, nếu có.
    static func heading(from html: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: #"(?is)<h[1-3][^>]*>(.*?)</h[1-3]>"#),
              let m = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              let r = Range(m.range(at: 1), in: html) else { return nil }
        let t = plainText(from: String(html[r])).replacingOccurrences(of: "\n", with: " ")
        return t.isEmpty ? nil : t
    }

    private static func replace(_ s: String, _ pattern: String, _ with: String) -> String {
        s.replacingOccurrences(of: pattern, with: with, options: .regularExpression)
    }

    private static func decodeEntities(_ s: String) -> String {
        var out = s
        let named = ["&nbsp;": " ", "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&apos;": "'", "&#39;": "'"]
        for (k, v) in named { out = out.replacingOccurrences(of: k, with: v) }
        guard let regex = try? NSRegularExpression(pattern: #"&#(x?)([0-9a-fA-F]+);"#) else { return out }
        let ns = out as NSString
        var result = ""
        var last = 0
        for m in regex.matches(in: out, range: NSRange(location: 0, length: ns.length)) {
            result += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let isHex = ns.substring(with: m.range(at: 1)) == "x"
            let num = ns.substring(with: m.range(at: 2))
            if let code = UInt32(num, radix: isHex ? 16 : 10), let scalar = Unicode.Scalar(code) {
                result += String(Character(scalar))
            }
            last = m.range.location + m.range.length
        }
        result += ns.substring(from: last)
        return result
    }
}
