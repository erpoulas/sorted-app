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
        case .cleanUp: "Each file is marked Keep or Trash. Click one to see it, and change anything you like."
        case .sort: "Apple Intelligence reads each file, then suggests a folder and a clearer name."
        case .done: "Here is what changed. You can undo any of it."
        }
    }
}
