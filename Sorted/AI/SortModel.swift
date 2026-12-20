import Foundation
import Observation
import UniformTypeIdentifiers

struct SortItem: Identifiable {
    let file: FileItem
    let profile: FileProfile?  // nil if the AI couldn't read it
    var destination: String  // "School/BIOL 1100 Intro to Biology"
    var isIncluded: Bool
    var usesSuggestedName = false

    var id: FileItem.ID { file.id }
    var isImage: Bool { file.isFolder ? file.isMostlyImages : UTType(filenameExtension: file.url.pathExtension)?.conforms(to: .image) == true }

    /// The AI's name with the original extension. Nil if there's nothing better to offer.
    var suggestedName: String? {
        guard !file.isFolder, let name = profile.map({ FolderNames.cleanName($0.suggestedName) }), !name.isEmpty else { return nil }
        let ext = file.url.pathExtension
        let full = ext.isEmpty || name.lowercased().hasSuffix("." + ext.lowercased()) ? name : "\(name).\(ext)"
        return full == file.url.lastPathComponent ? nil : full
    }

    var finalName: String { usesSuggestedName ? suggestedName ?? file.url.lastPathComponent : file.url.lastPathComponent }
}

@MainActor @Observable
final class SortModel {
    private(set) var items: [SortItem] = []
    private(set) var progress: ScanProgress?
    private(set) var keptImages = false  // images were left out because linked projects may use them
    private var task: Task<Void, Never>?

    var folders: [String] { Set(items.map(\.destination)).sorted { $0.localizedStandardCompare($1) == .orderedAscending } }
    var included: [SortItem] { items.filter(\.isIncluded) }

    // MARK: Ask the AI

    func start(_ files: [FileItem], keepImages: Bool) {
        guard task == nil else { return }
        items = []
        progress = ScanProgress(label: "Starting…", fraction: 0)
        task = Task {
            await run(files, keepImages: keepImages)
            if !Task.isCancelled {
                progress = nil
                task = nil
            }
        }
    }

    func reset() {
        task?.cancel()
        task = nil
        progress = nil
        items = []
    }

    private func run(_ files: [FileItem], keepImages: Bool) async {
        let courses = Courses.all
        var cache = ProfileCache()
        var profiles: [FileItem.ID: FileProfile] = [:]
        var waiting: [FileItem] = []
        for file in files {
            if let known = cache[file] { profiles[file.id] = known } else { waiting.append(file) }
        }

        let started = Date.now
        let total = waiting.count
        var done = 0
        await withTaskGroup(of: (FileItem, FileProfile?).self) { group in
            var next = waiting.makeIterator()
            func addNext() {
                guard let file = next.next() else { return }
                group.addTask { (file, try? await Classifier.profile(file, courses: courses)) }
            }
            for _ in 0..<2 { addNext() }  // two at a time
            for await (file, profile) in group {
                if Task.isCancelled { break }
                done += 1
                if let profile {
                    profiles[file.id] = profile
                    cache[file] = profile
                }
                if done % 20 == 0 { cache.save() }
                let left = Date.now.timeIntervalSince(started) / Double(done) * Double(total - done)
                let time = Duration.seconds(left).formatted(.units(allowed: [.hours, .minutes], width: .wide))
                progress = ScanProgress(
                    label: "Read \(done) of \(total) items, about \(left < 60 ? "a minute" : time) left",
                    fraction: Double(done) / Double(total))
                addNext()
            }
            group.cancelAll()
        }
        cache.save()
        guard !Task.isCancelled else { return }

        progress = ScanProgress(label: "Planning folders…")
        let destinations = (try? await FolderPlanner.destinations(for: profiles)) ?? [:]
        guard !Task.isCancelled else { return }
        items = files.map { file in
            var item = SortItem(
                file: file, profile: profiles[file.id],
                destination: destinations[file.id] ?? FolderNames.unsorted, isIncluded: true)
            item.isIncluded = !(keepImages && item.isImage)
            return item
        }.sorted { $0.file.url.lastPathComponent.localizedStandardCompare($1.file.url.lastPathComponent) == .orderedAscending }
        keptImages = keepImages && items.contains(where: \.isImage)
    }

    // MARK: Edit the plan

    func move(_ ids: [FileItem.ID], to folder: String) {
        for index in items.indices where ids.contains(items[index].id) { items[index].destination = folder }
    }

    func rename(_ folder: String, to name: String) {
        let path = FolderNames.cleanPath(name.split(separator: "/").map(String.init))
        for index in items.indices where items[index].destination == folder { items[index].destination = path }
    }

    func setIncluded(_ on: Bool, where matches: (SortItem) -> Bool) {
        for index in items.indices where matches(items[index]) { items[index].isIncluded = on }
    }

    func setSuggestedName(_ on: Bool, for id: FileItem.ID) {
        if let index = items.firstIndex(where: { $0.id == id }) { items[index].usesSuggestedName = on }
    }

    // MARK: Apply

    func moves(into base: URL) -> [(item: FileItem, to: URL)] {
        included.map { ($0.file, base.appending(path: $0.destination).appending(path: $0.finalName)) }
    }

    func remove(_ ids: Set<FileItem.ID>) { items.removeAll { ids.contains($0.id) } }
}
