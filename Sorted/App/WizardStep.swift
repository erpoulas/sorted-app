/// The steps of a cleanup, in order. The bar at the top of the window shows them all.
enum WizardStep: Int, CaseIterable, Identifiable {
    case chooseFolder, cleanUp, sort, done

    var id: Int { rawValue }
    var number: Int { rawValue + 1 }

    var title: String {
        switch self {
        case .chooseFolder: "Choose a folder"
        case .cleanUp: "Clean up"
        case .sort: "Sort"
        case .done: "Done"
        }
    }

    /// What the step is for, in one or two short sentences.
    var explanation: String {
        switch self {
        case .chooseFolder: "Pick a messy folder. Sorted only looks at it for now."
        case .cleanUp: "Extra copies and junk are already ticked. Untick anything you want to keep."
        case .sort: "Apple Intelligence suggests a folder for each file. You decide what actually moves."
        case .done: "Here is what changed. You can undo any of it."
        }
    }
}
