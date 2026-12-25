import CoreModel
import SwiftUI
import YabaiUI

struct LibraryFilterOverviewSection: View {
    let panel: LibraryFilterPanel
    let state: LibraryFilterSheetState
    let covers: LibraryFilterSeriesCovers?
    var body: some View {
        switch panel.sectionStyle {
        case .Tiles: LibraryFilterTilesSection(panel: panel, state: state)
        case .Checks: LibraryFilterChecksSection(panel: panel, state: state)
        case .TopChips where panel == .Genre:
            LibraryGenreGrid(state: state, covers: covers)
        case .TopChips:
            AppSheetLabel(panel.label)
            LibraryFilterTopChipsSection(panel: panel, state: state)
        case .Letters: LibraryFilterLettersSection(panel: panel, state: state)
        case .Stacks:
            if let covers { LibraryFilterStacksSection(state: state, covers: covers) }
            else {
                AppSettingsRow(panel.label, supporting: state.topValues(panel), value: state.summary(panel) ?? "Any", onClick: { state.push(panel) }, sheetValue: true)
            }
        case .Places: LibraryFilterPlacesChecksSection(state: state)
        case .Timeline:
            LibraryFilterTimelineSection(state: state)
            LibraryFilterShowAllButton(label: "All periods") { state.push(.When) }
        case .Length: LibraryFilterLengthSection(state: state)
        }
    }
}
struct LibraryFilterTilesSection: View {
    let panel: LibraryFilterPanel
    let state: LibraryFilterSheetState
    var body: some View {
        let content = state.tiles(panel)
        if panel == .ReadingStatus {
            LoopCountBands(options: content.tiles.map {
                LoopCountOption(label: $0.label, count: $0.count, selected: $0.selected)
            }) { state.apply(content.tiles[$0].toggled) }.padding(.horizontal, AppLayout.inset)
        } else if panel == .Library {
            AppSheetLabel(panel.label)
            LibraryFacetButtons(options: content.tiles, state: state)
            if content.moreCount > 0 {
                LibraryFilterShowAllButton(label: state.allLabel(panel)) { state.push(panel) }
            }
        } else {
            AppSheetLabel(panel.label)
            AppTileGrid(tiles: content.tiles.map { .init(key: $0.key, label: $0.label, supporting: $0.count.map { appCount(Int32(clamping: $0)) }, selected: $0.selected, enabled: $0.available) }, onTileClick: { tile in
                if let option = content.tiles.first(where: { textEquals($0.key, tile.key) }) { state.apply(option.toggled) }
            }, more: content.moreCount > 0 ? .init(key: "more", label: "\(content.moreCount) more", supporting: content.moreNames.joined(separator: ", ") + "…") : nil,
                        onMoreClick: { state.push(panel) }).padding(.horizontal, AppLayout.inset)
        }
    }
}
struct LibraryFilterChecksSection: View {
    let panel: LibraryFilterPanel
    let state: LibraryFilterSheetState
    var body: some View {
        let options = state.options(panel, limit: panel.topChipLimit)
        AppSheetLabel(panel.label)
        if panel == .Format {
            LibraryFacetButtons(options: options, state: state)
        } else {
            VStack(spacing: .zero) {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    AppCheckRow(option.label, checked: option.selected, count: option.count.map { Int32(clamping: $0) }) { state.apply(option.toggled) }
                        .disabled(!option.available).opacity(option.available ? 1 : 0.38)
                }
            }.padding(.horizontal, AppLayout.inset)
        }
        if panel.opensAsPage && state.valueCount(panel) > options.count {
            LibraryFilterShowAllButton(label: state.allLabel(panel)) { state.push(panel) }
        }
    }
}
struct LibraryFilterLettersSection: View {
    let panel: LibraryFilterPanel
    let state: LibraryFilterSheetState
    var body: some View {
        AppCoverButton(panel.label, action: { state.push(panel) }) { AppSheetLabel(panel.label, value: state.summary(panel) ?? "Any") }
        AppLetterGrid(alphabets: [AppLetterGridDefaults.cyrillic, AppLetterGridDefaults.latin], available: state.letters(panel),
                      onLetter: { state.push(panel, letter: $0) }, letterLabel: { "\(rootUpper(String(panel.pluralLabel.prefix(1))))\(panel.pluralLabel.dropFirst()) at \($0)" })
            .padding(.horizontal, AppLayout.inset)
    }
}
struct LibraryFilterStacksSection: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterSeriesCovers
    var body: some View {
        let options = state.options(.Series, limit: 8)
        HStack(spacing: AppLayout.headingGap) {
            AppSheetLabel("Series")
            if state.valueCount(.Series) > options.count {
                AppTextButton("All \(appCount(Int32(clamping: state.valueCount(.Series))))") { state.push(.Series) }.padding(.trailing, AppLayout.headingGap)
            }
        }
        ScrollView(.horizontal) {
            HStack(spacing: AppCoverStackDefaults.rowGap) {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    let books = Array(covers.booksOf(option.label).prefix(AppCoverStackDefaults.maxCovers))
                    AppCoverStack(option.label, line: libraryFilterSeriesLine(option.count, covers.readCountOf(option.label)), coverCount: max(1, books.count), selected: option.selected,
                                  onClick: { state.apply(option.toggled) }) { index in
                        if books.indices.contains(index) { ResolvedLibraryCover(item: books[index], coverImageUrlProvider: covers.coverImageUrlProvider, showReadBadge: false) }
                    }
                }
            }.padding(.horizontal, AppLayout.inset)
        }.scrollIndicators(.hidden)
    }
}
struct LibraryFilterPlacesChecksSection: View {
    let state: LibraryFilterSheetState
    var limit: Int = PlaceRowLimit
    var showLabel = true
    var body: some View {
        let rows = state.places(limit: limit)
        if showLabel { AppSheetLabel("Set in") }
        VStack(spacing: .zero) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                AppCheckRow(row.value, checked: row.selected, count: row.count.map { Int32(clamping: $0) }, share: state.placeShare(row, rows: rows), indent: row.city, onLongClick: state.tagSortAction(.SetIn, value: row.value)) {
                    state.toggle(.SetIn, value: row.value)
                }
            }
        }.padding(.horizontal, AppLayout.inset)
        if showLabel && state.valueCount(.SetIn) > 0 { LibraryFilterShowAllButton(label: state.allLabel(.SetIn)) { state.push(.SetIn) } }
    }
}
struct LibraryFilterTimelineSection: View {
    let state: LibraryFilterSheetState
    var showLabel = true
    var body: some View {
        if showLabel { AppSheetLabel("When") }
        AppTimeline(entries: state.timeline, onLongClick: state.source == nil ? nil : { state.openTagSort(.When, value: $0.key) }, isLongClickEnabled: { state.tagSortAction(.When, value: $0.key) != nil }) { state.toggle(.When, value: $0.key) }.padding(.horizontal, AppLayout.inset)
    }
}
struct LibraryFilterLengthSection: View {
    let state: LibraryFilterSheetState
    var body: some View {
        AppSheetLabel("Length")
        AppTileGrid(tiles: state.lengthTiles, onTileClick: state.toggleLength).padding(.horizontal, AppLayout.inset)
        LibraryFilterShowAllButton(label: "Exact pages", action: state.showExactPages)
    }
}
