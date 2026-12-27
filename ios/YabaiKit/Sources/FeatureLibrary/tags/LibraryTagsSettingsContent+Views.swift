import CoreModel
import SwiftUI
import YabaiUI

/// Settings hosts this content and supplies its page navigation bar.
public struct LibraryTagsSettingsContent: View {
    let state: LibraryTagsSettingsState
    let coverURL: LibraryCoverURLProvider
    public init(state: LibraryTagsSettingsState, coverImageUrlProvider: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl }) {
        self.state = state; coverURL = coverImageUrlProvider
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: AppLayout.gridGap) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppLayout.inset) {
                    ForEach(state.sources, id: \.self) { source in
                        LoopViewTab(source.displayName(), selected: source == state.source) { state.selectSource(source) }
                    }
                }
            }
            if let error = state.errorMessage { Text(error).appTextStyle(DesignTokens.Typography.bodyMedium) }
            if let model = state.model {
                if model.entries.isEmpty { Text(state.emptyLabel).appTextStyle(DesignTokens.Typography.bodyMedium) }
                else {
                    if !state.newEntries.isEmpty {
                        if state.reviewsGuesses { guessReview }
                        else { newRows.appSettingsRowsOnGround() }
                    }
                    if !state.sortedEntries.isEmpty { sorted }
                }
            }
        }.overlay {
            if let sheet = state.tagSheet { LibraryTagSortSheet(state: sheet, items: state.items, coverImageUrlProvider: coverURL) }
        }.task(latest: state.taskRevision) { try? await state.recompute() }
            .task { try? await state.observeStore() }
            .task { try? await state.persistChoices() }
    }
    private var suggestionsHeading: some View {
        Text("Suggestions").loopText(LoopType.section).accessibilityAddTraits(.isHeader)
    }
    private var acceptAll: some View { AppTextButton("Accept all", action: state.acceptAll) }
    private var newRows: some View {
        VStack(alignment: .leading, spacing: .zero) {
            // Larger text puts the button under the heading instead of breaking the word.
            ViewThatFits(in: .horizontal) {
                HStack { suggestionsHeading; Spacer(); acceptAll }
                VStack(alignment: .leading, spacing: .zero) { suggestionsHeading; acceptAll }
            }
            ForEach(Array(state.newEntries.enumerated()), id: \.offset) { _, entry in
                AppDivider()
                let line = entry.field == .TAG
                    ? "Suggested · \(entry.proposed.kind.browseRow.label) · \(bookCountLabel(count: entry.count))"
                    : libraryTagNewRowLine(entry: entry)
                AppSettingsRow(entry.name, supporting: line, onClick: { state.open(entry) }, showChevron: false, trailing: {
                    AppTextButton(libraryTagNewRowAction(entry: entry)) { state.accept(entry) }
                })
            }
        }
    }
    @ViewBuilder private var guessReview: some View {
        Text("\(state.source.displayName()) sends tags as one list. Filters shows places under Set in and times under When, so the app has guessed which of your tags are which. Check the guesses and tap any it got wrong. Until you accept them, every tag stays in About.")
            .appTextStyle(DesignTokens.Typography.bodyMedium)
        AppButton("Accept all \(appCount(Int32(clamping: state.newEntries.count))) tags", action: state.acceptAll)
        Text("You can move any tag again later.").appTextStyle(DesignTokens.Typography.bodyMedium)
        let places = state.guessPlaces
        if !places.isEmpty {
            tagSection("Looks like a place", count: places.reduce(0) { $0 + $1.1.count }) {
                ForEach(Array(places.enumerated()), id: \.offset) { _, group in
                    labelled(group.0.label, entries: group.1, group: "guess-region-\(group.0.rawValue)", limit: 8)
                }
            }
        }
        let times = state.guessTimes
        if !times.0.isEmpty || !times.1.isEmpty {
            tagSection("Looks like a time", count: times.0.count + times.1.count) {
                timeGroups(times, prefix: "guess")
            }
        }
        let about = state.guessAbout
        if !about.isEmpty {
            tagSection("No guess: stays in About", count: about.count) { chips(about, group: "guess-about", limit: 24) }
        }
    }
    @ViewBuilder private var sorted: some View {
        ScrollView(.horizontal) {
            HStack(spacing: AppLayout.smallGap) {
                ForEach(LibraryTagKind.allCases, id: \.self) { kind in
                    AppTabPill(kind.browseRow.label, selected: state.tab == kind, count: Int32(clamping: state.sortedCount(kind))) { state.selectTab(kind) }
                }
            }
        }.scrollIndicators(.hidden)
        AppSearchField(query: Binding(get: { state.saved.query }, set: state.setQuery), placeholder: "Find a tag")
        switch state.tab {
        case .PLACE:
            let regions = state.sortedPlaces
            ForEach(Array(regions.enumerated()), id: \.offset) { _, region in
                AppPanel {
                    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                        AppGroupLabel(region.0.label, count: region.1.count == 1 ? "1 place" : "\(appCount(Int32(clamping: region.1.count))) places")
                        chips(region.1, group: "region-\(region.0.rawValue)", limit: 12)
                    }.padding(AppLayout.inset)
                }
            }
        case .ERA:
            let times = state.sortedTimes
            if !times.0.isEmpty || !times.1.isEmpty {
                AppPanel { VStack(alignment: .leading, spacing: AppLayout.gridGap) { timeGroups(times, prefix: "sorted") }.padding(AppLayout.inset) }
            }
        case .THEME: chips(state.shownSorted, group: "about", limit: 24)
        }
    }
    private func tagSection<Content: View>(_ label: String, count: Int, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            AppGroupLabel(label, count: count == 1 ? "1 tag" : "\(appCount(Int32(clamping: count))) tags")
            AppPanel { VStack(alignment: .leading, spacing: AppLayout.gridGap) { content() }.padding(AppLayout.inset) }
        }
    }
    private func labelled(_ label: String, entries: [LibraryTagEntry], group: String, limit: Int = Int.max) -> some View {
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            AppSheetLabel(label, value: appCount(Int32(clamping: entries.count)), horizontalInset: .zero)
            chips(entries, group: group, limit: limit)
        }
    }
    @ViewBuilder private func timeGroups(_ groups: ([LibraryTagEntry], [LibraryTagEntry]), prefix: String) -> some View {
        if !groups.0.isEmpty { labelled("On the timeline", entries: groups.0, group: "\(prefix)-timeline") }
        if !groups.1.isEmpty { labelled("Periods", entries: groups.1, group: "\(prefix)-periods") }
    }
    private func chips(_ entries: [LibraryTagEntry], group: String, limit: Int) -> some View {
        let shown = state.shownChips(entries, group: group, limit: limit)
        return AppFlowRow {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, entry in
                AppChip(entry.name, selected: false, count: Int32(clamping: entry.count)) { state.open(entry) }
            }
            if entries.count > shown.count {
                AppTextButton("\(appCount(Int32(clamping: entries.count - shown.count))) more") { state.unfold(group: group, count: entries.count) }
            }
        }
    }
}
