import Foundation
import ZIPFoundation

enum EPUBError: LocalizedError {
    case invalidArchive, missingContainer, missingPackage, noChapters

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "Không mở được file epub."
        case .missingContainer: return "File epub thiếu META-INF/container.xml."
        case .missingPackage: return "File epub thiếu file OPF."
        case .noChapters: return "Không tìm thấy chương nào trong sách."
        }
    }
}

struct EPUBContent {
    let title: String
    let author: String
    let chapters: [Chapter]
}

/// Đọc epub: giải nén, đọc OPF (metadata, manifest, spine), rồi chuyển từng
/// file XHTML trong spine thành văn bản thuần.
enum EPUBParser {
    static func parse(url: URL) throws -> EPUBContent {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        do { try fm.unzipItem(at: url, to: tmp) } catch { throw EPUBError.invalidArchive }

        let containerURL = tmp.appendingPathComponent("META-INF/container.xml")
        guard let containerData = try? Data(contentsOf: containerURL) else { throw EPUBError.missingContainer }
        guard let opfPath = SimpleXML.firstAttribute("full-path", inElement: "rootfile", data: containerData) else {
            throw EPUBError.missingContainer
        }
        let opfURL = tmp.appendingPathComponent(opfPath)
        guard let opfData = try? Data(contentsOf: opfURL) else { throw EPUBError.missingPackage }

        let opf = OPFParser(data: opfData)
        let baseDir = opfURL.deletingLastPathComponent()

        var chapters: [Chapter] = []
        for idref in opf.spine {
            guard let href = opf.manifest[idref] else { continue }
            let decoded = href.removingPercentEncoding ?? href
            let fileURL = baseDir.appendingPathComponent(decoded)
            guard let data = try? Data(contentsOf: fileURL),
                  let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
            else { continue }
            let text = HTMLText.plainText(from: html)
            if text.trimmingCharacters(in: .whitespacesAndNewlines).count < 20 { continue }
            let index = chapters.count
            let title = HTMLText.heading(from: html) ?? "Chương \(index + 1)"
            chapters.append(Chapter(id: index, title: title, text: text))
        }
        guard !chapters.isEmpty else { throw EPUBError.noChapters }

        return EPUBContent(
            title: opf.title ?? url.deletingPathExtension().lastPathComponent,
            author: opf.author ?? "",
            chapters: chapters
        )
    }
}

/// Đọc OPF: tiêu đề, tác giả, manifest (id -> href) và spine (thứ tự id).
final class OPFParser: NSObject, XMLParserDelegate {
    private(set) var title: String?
    private(set) var author: String?
    private(set) var manifest: [String: String] = [:]
    private(set) var spine: [String] = []

    private var currentElement = ""
    private var buffer = ""

    init(data: Data) {
        super.init()
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = elementName.components(separatedBy: ":").last ?? elementName
        currentElement = name
        buffer = ""
        if name == "item", let id = attributeDict["id"], let href = attributeDict["href"] {
            manifest[id] = href
        } else if name == "itemref", let idref = attributeDict["idref"] {
            spine.append(idref)
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { buffer += string }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        let name = elementName.components(separatedBy: ":").last ?? elementName
        let value = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if name == "title", title == nil, !value.isEmpty { title = value }
        if name == "creator", author == nil, !value.isEmpty { author = value }
        buffer = ""
    }
}

/// Lấy giá trị một thuộc tính của phần tử đầu tiên có tên cho trước.
enum SimpleXML {
    static func firstAttribute(_ attr: String, inElement element: String, data: Data) -> String? {
        final class Delegate: NSObject, XMLParserDelegate {
            let attr: String, element: String
            var result: String?
            init(attr: String, element: String) { self.attr = attr; self.element = element }
            func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                        qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
                if result == nil, elementName == element, let v = attributeDict[attr] {
                    result = v
                    parser.abortParsing()
                }
            }
        }
        let delegate = Delegate(attr: attr, element: element)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.result
    }
}
