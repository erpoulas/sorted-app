import Foundation
import Observation

/// Asks the AI about each file, then holds the plan while it is reviewed and edited.
@MainActor @Observable
final class SortModel {
    private(set) var items: [SortItem] = []
    private(set) var progress: ScanProgress?
    private(set) var keptImages = false  // images were left out because linked projects may use them
    private(set) var existingFolders: [ExistingFolder] = []  // already on the Mac, and staying where they are
    private var addedFolders: Set<String> = []  // made by the person, and possibly still empty
    private var task: Task<Void, Never>?

    init(items: [SortItem] = [], existingFolders: [ExistingFolder] = []) {
        self.items = items
        self.existingFolders = existingFolders
    }

    var folders: [String] {
        addedFolders.union(existingFolders.map(\.name)).union(items.map(\.destination)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
    var included: [SortItem] { items.filter(\.isIncluded) }

    // MARK: Ask the AI

    func start(_ files: [FileItem], keepImages: Bool, existingFolders: [ExistingFolder]) {
        guard task == nil else { return }
        self.existingFolders = existingFolders
        items = []
        addedFolders = []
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
        addedFolders = []
        existingFolders = []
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
        let destinations = (try? await FolderPlanner.destinations(for: profiles, existingFolders: existingFolders)) ?? [:]
        guard !Task.isCancelled else { return }
        items = files.map { file in
            var item = SortItem(
                file: file, profile: profiles[file.id],
                destination: destinations[file.id] ?? FolderNames.unsorted)
            item.isIncluded = !(keepImages && item.isImage)
            return item
        }.sorted { $0.file.url.lastPathComponent.localizedStandardCompare($1.file.url.lastPathComponent) == .orderedAscending }
        keptImages = keepImages && items.contains(where: \.isImage)
    }

    // MARK: Edit the plan

    func move(_ ids: [FileItem.ID], to folder: String) {
        for index in items.indices where ids.contains(items[index].id) { items[index].destination = folder }
    }

    func addFolder(_ name: String) {
        let path = path(named: name)
        // A Mac sees "Recipes" and "recipes" as the same folder.
        let isTaken = folders.contains { $0.lowercased() == path.lowercased() }
        guard !FolderNames.cleanName(name).isEmpty, !isTaken else { return }
        addedFolders.insert(path)
    }

    private func path(named name: String) -> String {
        ExistingFolder.matchingCapitals(of: FolderNames.cleanPath(name.split(separator: "/").map(String.init)), in: existingFolders)
    }

    func isAlreadyThere(_ folder: String) -> Bool { ExistingFolder.find(for: folder, in: existingFolders) != nil }

    func rename(_ folder: String, to name: String) {
        let path = path(named: name)
        if addedFolders.remove(folder) != nil { addedFolders.insert(path) }
        for index in items.indices where items[index].destination == folder { items[index].destination = path }
    }

    func setIncluded(_ on: Bool, where matches: (SortItem) -> Bool) {
        for index in items.indices where matches(items[index]) { items[index].isIncluded = on }
    }

    // MARK: Names

    var suggestedNameCount: Int { items.filter { $0.suggestedName != nil }.count }

    func useSuggestedNames(_ on: Bool) {
        for index in items.indices where items[index].suggestedName != nil { items[index].usesNewName = on }
    }

    func setUsesNewName(_ on: Bool, for id: FileItem.ID) {
        if let index = items.firstIndex(where: { $0.id == id }) { items[index].usesNewName = on }
    }

    func setNewName(_ name: String, for id: FileItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].newName != name else { return }
        items[index].newName = name
        items[index].usesNewName = true  // typing a name means you want it
    }

    // MARK: Apply

    /// New folders are made inside "Sorted". Folders that were already there stay where they are.
    func moves(in root: URL) -> [(item: FileItem, to: URL)] {
        included.map { item in
            let parent = ExistingFolder.find(for: item.destination, in: existingFolders)?.url.deletingLastPathComponent()
                ?? root.appending(path: "Sorted")
            return (item.file, parent.appending(path: item.destination).appending(path: item.finalName))
        }
    }

    func remove(_ ids: Set<FileItem.ID>) { items.removeAll { ids.contains($0.id) } }
}
