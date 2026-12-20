/// What one trip through the steps has changed so far.
struct CleanupSummary: Equatable {
    var trashedCount = 0
    var trashedBytes: Int64 = 0
    var movedCount = 0

    var isEmpty: Bool { trashedCount == 0 && movedCount == 0 }
}
