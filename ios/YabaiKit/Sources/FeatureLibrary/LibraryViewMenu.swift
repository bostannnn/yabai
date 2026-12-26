import CoreModel
import SwiftUI
import YabaiUI

private extension LibraryView {
    var identifier: String {
        switch self {
        case .All: "library-view-all"
        case .InProgress: "library-view-in-progress"
        case .NotStarted: "library-view-not-started"
        case .OnThisDevice: "library-view-on-this-device"
        case .Library(let id): "library-view-library-" + id
        }
    }
}

struct LibraryViewHeading: View {
    let heading: LibraryGridHeading
    let onFilterStateChanged: (LibraryFilterState) -> Void
    @State private var open = false

    var choices: [LoopMenuChoice] {
        var previous: LibraryFilterPanel?
        return heading.choices.map { choice in
            defer { previous = choice.view.filterPanel }
            return LoopMenuChoice(choice.title, count: choice.count, selected: choice.selected,
                                  enabled: choice.enabled,
                                  divider: choice.view.filterPanel == .Library && previous != .Library,
                                  identifier: choice.view.identifier) {
                if !choice.selected { onFilterStateChanged(choice.filters) }
            }
        }
    }

    var body: some View {
        if heading.choices.isEmpty {
            AppSectionHeading(heading.title, count: heading.count, wraps: true, titleStyle: LoopReadingLayout.catalogHeading)
        } else {
            LoopMenu(isPresented: $open, choices: choices) {
                AppSectionHeading(heading.title, count: heading.count, titleStyle: LoopReadingLayout.catalogHeading,
                                  onChoose: { open = true })
                    .accessibilityIdentifier("library-view-heading")
            }
        }
    }
}

@MainActor @ViewBuilder func libraryHeadingContent(
    _ heading: LibraryGridHeading?, actions: AnyView?,
    onFilterStateChanged: @escaping (LibraryFilterState) -> Void = { _ in }
) -> some View {
    if let heading, let actions {
        LoopCommandPair(spread: true) {
            LibraryViewHeading(heading: heading, onFilterStateChanged: onFilterStateChanged)
            actions
        }
    } else if let heading {
        LibraryViewHeading(heading: heading, onFilterStateChanged: onFilterStateChanged)
    } else {
        actions
    }
}
