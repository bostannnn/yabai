import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryTagSortSheet: View {
    let state: LibraryTagSortSheetState
    let items: [ReadableItem]
    let coverURL: LibraryCoverURLProvider
    public init(state: LibraryTagSortSheetState, items: [ReadableItem], coverImageUrlProvider: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl }) {
        self.state = state; self.items = items; coverURL = coverImageUrlProvider
    }
    public var body: some View {
        Rectangle().opacity(0).frame(width: .zero, height: .zero)
            .modifier(AppSideSheet(isPresented: Binding(get: { state.isPresented }, set: { if !$0 { state.dismiss() } }),
                                   title: state.target.name, subtitle: state.subtitle, height: .content, onDismiss: { state.dismiss() }, loop: true) {
                LibraryTagSortContent(state: state, coverImageUrlProvider: coverURL)
            } primaryAction: {
                LoopDoneButton(action: state.dismiss)
            }).task(latest: items) { try? await state.loadBooks(items) }
    }
}
public struct LibraryTagSortContent: View {
    let state: LibraryTagSortSheetState
    let coverURL: LibraryCoverURLProvider
    public init(state: LibraryTagSortSheetState, coverImageUrlProvider: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl }) { self.state = state; coverURL = coverImageUrlProvider }
    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            Text(state.explanation).appTextStyle(DesignTokens.Typography.bodyMedium).padding(.horizontal, AppLayout.inset)
            if state.target.field == .TAG {
                AppSheetLabel("Show in")
                AppSegmentedRow {
                    ForEach([LibraryTagKind.THEME, .PLACE, .ERA], id: \.self) { kind in
                        AppSegment(kind.browseRow.label, selected: state.shown.kind == kind, loop: true) { state.selectKind(kind) }
                    }
                }.padding(.horizontal, AppLayout.inset)
            }
            if state.shown.kind == .PLACE {
                AppSheetLabel("Region")
                AppFlowRow {
                    ForEach(LibraryPlaceRegion.allCases, id: \.self) { region in
                        AppChip(region.label, selected: (state.shown.region ?? .ELSEWHERE) == region) { state.selectRegion(region) }
                    }
                }.padding(.horizontal, AppLayout.inset)
            }
            if !state.books.isEmpty {
                AppSheetDivider().padding(.top, AppLayout.headingGap)
                Text(state.target.field == .LOCATION ? "Books set there" : "Tagged books")
                    .loopText(LoopType.section).accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, AppLayout.inset).padding(.vertical, AppLayout.headingGap)
                ForEach(Array(state.shownBooks.enumerated()), id: \.offset) { _, book in
                    AppBookRow(book.libraryPrimaryText()) {
                        ResolvedLibraryCover(item: book, coverImageUrlProvider: coverURL, showReadBadge: false)
                    } supporting: { AppBookRowLine(libraryTagBookLine(book, state.target)) }.padding(.horizontal, AppLayout.inset)
                }
                if state.onFilterByTag != nil {
                    AppTextButton("Filter by it · \(appCount(Int32(clamping: state.books.count)))", action: state.filterByIt).padding(.horizontal, AppLayout.headingGap)
                }
            }
            AppSheetSectionEnd()
        }
    }
}
