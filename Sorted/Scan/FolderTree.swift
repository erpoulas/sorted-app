import Foundation

/// Turns a list of paths into the rows of an indented folder drawing.
enum FolderTree {
    struct Row: Identifiable, Equatable {
        let id: String
        let name: String
        let depth: Int
        let file: String?  // the full path, or nil for a folder that is only there to show the way
    }

    static func rows(for paths: [String]) -> [Row] {
        rows(for: paths.map { $0.split(separator: "/").map(String.init) }, inside: [], depth: 0)
    }

    /// `paths` are the parts that are left after the folders in `parents`.
    private static func rows(for paths: [[String]], inside parents: [String], depth: Int) -> [Row] {
        let files = paths.filter { $0.count == 1 }.map { $0[0] }.sorted(by: inFinderOrder)
        let folders = Dictionary(grouping: paths.filter { $0.count > 1 }) { $0[0] }
        return files.map { name in
            let path = (parents + [name]).joined(separator: "/")
            return Row(id: path, name: name, depth: depth, file: path)
        } + folders.keys.sorted(by: inFinderOrder).flatMap { folder in
            var trail = [folder]
            var contents = folders[folder, default: []].map { Array($0.dropFirst()) }
            // A folder that only holds one other folder shares its line: "School › Fall".
            while contents.allSatisfy({ $0.count > 1 }), Set(contents.map { $0[0] }).count == 1 {
                trail.append(contents[0][0])
                contents = contents.map { Array($0.dropFirst()) }
            }
            let inside = parents + trail
            return [Row(id: inside.joined(separator: "/") + "/", name: trail.joined(separator: " › "), depth: depth, file: nil)]
                + rows(for: contents, inside: inside, depth: depth + 1)
        }
    }

    private static func inFinderOrder(_ first: String, _ second: String) -> Bool {
        first.localizedStandardCompare(second) == .orderedAscending
    }
}
