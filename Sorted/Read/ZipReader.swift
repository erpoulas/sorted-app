import Foundation

/// Just enough of the zip format to list a .zip and read the text in PowerPoint and Excel files, which are zips inside.
struct ZipReader {
    struct Entry {
        let name: String
        fileprivate let method, compressedSize, size, offset: Int
    }

    let entries: [Entry]
    private let data: Data

    init?(_ url: URL) {
        guard let data = try? Data(contentsOf: url, options: .alwaysMapped), data.count > 22 else { return nil }
        self.data = data
        // The table of contents is found through a record at the very end of the file.
        let start = max(0, data.count - 65_557)
        guard let end = data.range(of: Data([0x50, 0x4b, 5, 6]), options: .backwards, in: start..<data.count)?.lowerBound,
            let count = Self.number(data, end + 10, 2), var position = Self.number(data, end + 16, 4)
        else { return nil }

        var entries: [Entry] = []
        for _ in 0..<count {
            guard Self.number(data, position, 4) == 0x0201_4b50,
                let method = Self.number(data, position + 10, 2),
                let compressedSize = Self.number(data, position + 20, 4),
                let size = Self.number(data, position + 24, 4),
                let nameLength = Self.number(data, position + 28, 2),
                let extraLength = Self.number(data, position + 30, 2),
                let commentLength = Self.number(data, position + 32, 2),
                let offset = Self.number(data, position + 42, 4),
                position + 46 + nameLength <= data.count
            else { break }
            let name = String(decoding: data[(position + 46)..<(position + 46 + nameLength)], as: UTF8.self)
            entries.append(Entry(name: name, method: method, compressedSize: compressedSize, size: size, offset: offset))
            position += 46 + nameLength + extraLength + commentLength
        }
        self.entries = entries
    }

    func contents(of entry: Entry) -> Data? {
        guard entry.size < 20_000_000,
            let nameLength = Self.number(data, entry.offset + 26, 2),
            let extraLength = Self.number(data, entry.offset + 28, 2)
        else { return nil }
        let start = entry.offset + 30 + nameLength + extraLength
        guard start + entry.compressedSize <= data.count else { return nil }
        let bytes = data.subdata(in: start..<(start + entry.compressedSize))
        return entry.method == 0 ? bytes : try? (bytes as NSData).decompressed(using: .zlib) as Data
    }

    private static func number(_ data: Data, _ position: Int, _ length: Int) -> Int? {
        guard position >= 0, position + length <= data.count else { return nil }
        return (0..<length).reduce(0) { $0 | Int(data[position + $1]) << (8 * $1) }
    }
}
