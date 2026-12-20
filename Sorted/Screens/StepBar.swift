import SwiftUI

/// The numbered steps across the top, with a sentence about the current one.
struct StepBar: View {
    let current: WizardStep

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(WizardStep.allCases) { step in
                    if step != .chooseFolder { connector(isDone: step.rawValue <= current.rawValue) }
                    label(for: step)
                }
            }
            Text(current.explanation).foregroundStyle(.secondary)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Step \(current.number) of \(WizardStep.allCases.count), \(current.title). \(current.explanation)")
    }

    private func label(for step: WizardStep) -> some View {
        let isFinished = step.rawValue < current.rawValue
        return HStack(spacing: 6) {
            Image(systemName: isFinished ? "checkmark.circle.fill" : "\(step.number).circle\(step == current ? ".fill" : "")")
                .font(.title2)
                .foregroundStyle(step.rawValue <= current.rawValue ? Color.accentColor : .secondary)
            Text(step.title)
                .fontWeight(step == current ? .semibold : .regular)
                .foregroundStyle(step == current ? .primary : .secondary)
                .fixedSize()
        }
    }

    private func connector(isDone: Bool) -> some View {
        Rectangle()
            .fill(isDone ? Color.accentColor : Color.secondary.opacity(0.3))
            .frame(maxWidth: 60, maxHeight: 2)
    }
}
