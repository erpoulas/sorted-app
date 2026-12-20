import AppKit
import PDFKit
import UniformTypeIdentifiers
import Vision

/// Gets the start of a file's text, and a small picture if it's an image. Read-only.
enum FileReader {
    struct Content {
        var text = ""
        var image: CGImage?
    }

    private static let maxWords = 1500
    private static let textExtensions: Set<String> = [
        "txt", "md", "c", "h", "cpp", "py", "java", "r", "js", "ts", "css", "html", "htm", "csv", "json", "ics", "sql", "tex",
    ]

    static func read(_ url: URL) -> Content {
        var content = Content()
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "pdf": content.text = pdfText(url)
        case "docx", "doc", "rtf": content.text = (try? NSAttributedString(url: url, options: [:], documentAttributes: nil))?.string ?? ""
        case "ipynb": content.text = notebookText(url)
        case "pptx": content.text = officeText(url, parts: "ppt/slides/slide")
        case "xlsx": content.text = officeText(url, parts: "xl/sharedStrings")
        case "zip": content.text = "Files inside: " + (ZipReader(url)?.entries.map(\.name)
            .filter { !$0.hasPrefix("__MACOSX") && !$0.hasSuffix("/") }.prefix(80).joined(separator: ", ") ?? "")
        case _ where textExtensions.contains(ext): content.text = plainText(url)
        case _ where UTType(filenameExtension: ext)?.conforms(to: .image) == true:
            content.image = thumbnail(url)
            content.text = content.image.map(recognizeText) ?? ""
        default: break  // name, size and dates will have to do
        }
        content.text = content.text.split(whereSeparator: \.isWhitespace).prefix(maxWords).joined(separator: " ")
        return content
    }

    /// What's in a folder: its file names, then the start of the first few documents.
    static func readFolder(_ folder: URL) -> Content {
        let files = MovableFolders.visibleFiles(in: folder).sorted { $0.path < $1.path }
        let names = files.prefix(60).map { String($0.path.dropFirst(folder.path.count + 1)) }
        let documents = files.filter { ["pdf", "docx", "pptx", "ipynb", "txt", "md", "c", "py"].contains($0.pathExtension.lowercased()) }
        let samples = documents.prefix(3).map { url in
            "\(url.lastPathComponent): " + read(url).text.split(separator: " ").prefix(300).joined(separator: " ")
        }
        // Camera names like DSC_0101 say nothing, so let the AI look at the first picture too.
        let firstPicture = files.first { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }
        return Content(
            text: "Files inside: " + names.joined(separator: ", ") + "\n" + samples.joined(separator: "\n"),
            image: firstPicture.flatMap(thumbnail))
    }

    /// The text of the first 8 slides, or of a spreadsheet's cells.
    private static func officeText(_ url: URL, parts prefix: String) -> String {
        guard let zip = ZipReader(url) else { return "" }
        let parts = zip.entries.filter { $0.name.hasPrefix(prefix) && $0.name.hasSuffix(".xml") }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }.prefix(8)
        return parts.compactMap(zip.contents).map { data in
            String(decoding: data, as: UTF8.self)
                .matches(of: #/<(?:a:)?t(?: [^>]*)?>([^<]*)</#).map { String($0.1) }.joined(separator: " ")
        }.joined(separator: "\n")
            .replacing("&lt;", with: "<").replacing("&gt;", with: ">").replacing("&amp;", with: "&")
    }

    private static func plainText(_ url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        return String(decoding: (try? handle.read(upToCount: 64_000)) ?? Data(), as: UTF8.self)
    }

    /// Only the cells' source: the raw JSON is mostly output and encoded pictures.
    private static func notebookText(_ url: URL) -> String {
        guard let data = try? Data(contentsOf: url),
            let notebook = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let cells = notebook["cells"] as? [[String: Any]]
        else { return "" }
        return cells.compactMap { $0["source"] as? [String] ?? ($0["source"] as? String).map { [$0] } }
            .joined().joined()
    }

    private static func pdfText(_ url: URL) -> String {
        guard let pdf = PDFDocument(url: url), !pdf.isLocked else { return "" }
        let pages = (0..<min(3, pdf.pageCount)).compactMap(pdf.page(at:))
        let text = pages.compactMap(\.string).joined(separator: "\n")
        if text.filter(\.isLetter).count >= 20 { return text }
        // A scan: no text layer, so read the picture of each page.
        return pages.compactMap { page in
            let image = page.thumbnail(of: CGSize(width: 1600, height: 1600), for: .mediaBox)
            return image.cgImage(forProposedRect: nil, context: nil, hints: nil).map(recognizeText)
        }.joined(separator: "\n")
    }

    private static func thumbnail(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1024,
        ] as CFDictionary)
    }

    private static func recognizeText(in image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
    }
}
