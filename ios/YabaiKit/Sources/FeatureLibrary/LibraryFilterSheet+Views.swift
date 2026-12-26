import CoreModel
import SwiftUI
import YabaiUI

/// Can also be hosted directly with a host-retained owner and its Codable saved form.
public struct LibraryFilterSheet: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.libraryTagSorting) private var tagContext
    let state: LibraryFilterSheetState
    let covers: LibraryFilterSeriesCovers?
    public init(state: LibraryFilterSheetState, seriesCovers: LibraryFilterSeriesCovers? = nil) { self.state = state; covers = seriesCovers }
    private var dialog: AnyView?
    init(state: LibraryFilterSheetState, seriesCovers: LibraryFilterSeriesCovers?, dialog: AnyView?, docked: Bool = false, headingView: LibraryView = .All) {
        self.headingView = headingView
        self.docked = docked
        self.state = state
        covers = seriesCovers
        self.dialog = dialog
    }
    var docked = false
    private var headingView: LibraryView = .All
    @State private var editedName: String?
    @State private var editingRules = false
    private var savedList: LibraryFilterListMode? {
        guard let mode = state.listMode, mode.onSaveNamed != nil, !docked else { return nil }
        return mode
    }
    private var showsSummary: Bool { savedList != nil && state.page == nil && !editingRules }
    private var backAction: (() -> Void)? {
        if state.page != nil { return { state.back() } }
        if savedList != nil && editingRules { return { editingRules = false } }
        return nil
    }
    // The sheet itself supplies scrolling for short facet lists. Larger lists
    // retain the searchable, lazy letter index and its own scroll position.
    private var compactFacet: Bool {
        guard !docked, let page = state.page, page == .SetIn || page == .When else { return false }
        return state.valueCount(page) <= 10
    }
    private var fitsContent: Bool { compactFacet || (!docked && state.page == .Pages) }
    private var sheetHeight: AppSheetHeight { fitsContent || showsSummary ? .content : .full }
    public var body: some View {
        Group {
            if docked {
                VStack(spacing: AppLayout.headingGap) {
                    HStack {
                        if state.page != nil {
                            AppIconButton(.ArrowBack, label: "Back to filters", action: state.back)
                        }
                        VStack(alignment: .leading) {
                            Text(state.title).loopText(LoopType.section)
                            if let subtitle = state.subtitle { Text(subtitle).loopText(LoopType.caption).foregroundStyle(colors.muted) }
                        }
                        Spacer()
                        headerActions
                        AppIconButton(.Close, label: "Close filters", action: state.dismiss)
                    }.padding(.horizontal, AppLayout.gridGap)
                    panel
                    footer.padding(.horizontal, AppLayout.gridGap)
                }
                .padding(.vertical, AppLayout.gridGap)
                .loopDockedPanel()
            } else {
                Rectangle().opacity(0).frame(width: .zero, height: .zero)
                    .modifier(AppSideSheet(isPresented: Binding(get: { state.isPresented }, set: { if !$0 { state.dismiss() } }),
                                           title: showsSummary ? "Smart list" : state.title,
                                           subtitle: showsSummary ? nil : state.subtitle,
                                           height: sheetHeight, scrollsContent: false,
                                           onBack: backAction, headerActions: AnyView(headerActions),
                                           onDismiss: state.dismiss, loop: true) { panel } primaryAction: { footer })
            }
        }.onChange(of: ObjectIdentifier(tagContext), initial: true) { _, _ in state.updateTagContext(tagContext) }
            .onChange(of: savedList?.title) { _, _ in editedName = nil; editingRules = false }
    }
    private var panel: some View {
        Group {
            if showsSummary, let mode = savedList {
                LibrarySavedListSummary(
                    state: state, name: Binding(get: { editedName ?? mode.title }, set: { editedName = $0 }),
                    edit: { editingRules = true }, discard: mode.onCancel)
            } else if fitsContent {
                LibraryFilterFacetPage(state: state, covers: covers, fitsContent: true)
            } else if docked && state.page == nil {
                LibraryFilterOverview(state: state, covers: covers, dockedView: headingView)
            } else {
                LibraryFilterContent(state: state, seriesCovers: covers)
            }
        }
            .background { dialog }
            .overlay {
                if let sheet = state.tagSheet {
                    LibraryTagSortSheet(state: sheet, items: tagContext.items, coverImageUrlProvider: tagContext.coverImageUrlProvider)
                }
            }
    }
    @ViewBuilder var headerActions: some View {
        if state.page != nil {
            if let page = state.page, page.selectedCount(filterState: state.filters) > 0 { AppTextButton("Clear", action: state.clearPage) }
        } else if !showsSummary && state.anyApplied { AppTextButton("Clear all", action: state.clearAll) }
    }
    @ViewBuilder var footer: some View {
        if let page = state.page {
            AppButton(containerColor: colors.action, contentColor: colors.onAction, action: {
                if page == .Pages {
                    state.pagesState.focus(false, upper: false)
                    state.pagesState.focus(false, upper: true)
                }
                state.back()
            }) {
                HStack(spacing: AppLayout.headingGap) {
                    Text(page == .Pages ? "Apply range" : "Done").loopText(LoopType.action)
                    LoopGlyph(page == .Pages ? "next" : "check", size: AppLayout.fieldIcon)
                }
            }.environment(\.appButtonFullWidth, true)
        } else if let mode = savedList, let save = mode.onSaveNamed {
            if editingRules {
                LoopPrimaryAction("Done", icon: .Check) { editingRules = false }
            } else {
                let name = trimmed(editedName ?? mode.title)
                LoopPrimaryAction(mode.primaryLabel, icon: .Check, enabled: mode.primaryEnabled && !name.isEmpty) {
                    save(name)
                }
            }
        } else if let mode = state.listMode {
            VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                AppTextButton(mode.cancelLabel, contentColor: colors.action, action: mode.onCancel)
                AppButton(enabled: mode.primaryEnabled, containerColor: colors.action,
                          contentColor: colors.onAction, action: mode.onPrimary) {
                    HStack(spacing: AppLayout.headingGap) {
                        Text(mode.primaryLabel).loopText(LoopType.action)
                        LoopGlyph("check", size: AppLayout.fieldIcon)
                    }
                }.environment(\.appButtonFullWidth, true)
            }
        } else {
            VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                // The arrow gives its room to the count when two buttons share the row, as on Android.
                let savesList = state.onSaveAsList != nil && !state.filters.isEmpty
                if savesList {
                    Text("Save as list keeps these filters, so the list changes as your library does.").appTextStyle(DesignTokens.Typography.bodySmall)
                }
                HStack(spacing: AppLayout.headingGap) {
                    if savesList { AppTonalButton("Save as list", action: state.saveAsList) }
                    LoopFooterButton(state.showLabel, icon: savesList ? nil : "next", action: state.showBooks)
                }
            }
        }
    }
}
public struct LibraryFilterContent: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterSeriesCovers?
    public init(state: LibraryFilterSheetState, seriesCovers: LibraryFilterSeriesCovers? = nil) { self.state = state; covers = seriesCovers }
    public var body: some View {
        if state.page != nil { LibraryFilterFacetPage(state: state, covers: covers) }
        else { LibraryFilterOverview(state: state, covers: covers) }
    }
}
struct LibraryFilterOverview: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterSeriesCovers?
    var dockedView: LibraryView?
    @ViewBuilder private var dockedChoices: some View {
        if let dockedView {
            let choices = appliedLibraryFilters(state: state.filters, panels: state.panels,
                                                libraryTitlesById: state.libraryTitlesById)
                .filter { $0.panel != dockedView.filterPanel }
            if !choices.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: AppLayout.headingGap) {
                        ForEach(Array(choices.enumerated()), id: \.offset) { _, choice in
                            AppRemovableChip(choice.label, onClick: { state.open(at: choice.panel) },
                                             onRemove: { state.apply(choice.without) })
                        }
                    }.padding(.horizontal, AppLayout.inset)
                }.scrollIndicators(.hidden)
            }
        }
    }

    var body: some View {
        VStack(spacing: AppLayout.headingGap) {
            AppSearchField(query: Binding(get: { state.saved.findQuery }, set: state.setFindQuery), placeholder: "Genre, author, place or tag")
                .padding(.horizontal, AppLayout.inset)
            dockedChoices
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: .zero) { sections }.scrollTargetLayout()
                }.appSheetScrollContent().scrollPosition(id: Binding(get: { state.saved.overviewSection }, set: { state.saved.overviewSection = $0 }), anchor: .top)
                .task(id: state.navigationRevision) {
                    if let section = state.saved.overviewSection { proxy.scrollTo(section, anchor: .top) }
                }
            }
        }
    }
    @ViewBuilder var sections: some View {
        if !trimmed(state.saved.findQuery).isEmpty { LibraryFilterFindResults(state: state) }
        else {
            ForEach(Array(state.sections.enumerated()), id: \.element) { index, panel in
                VStack(alignment: .leading, spacing: .zero) {
                    if index > 0 { AppSheetDivider() }
                    if let heading = state.groupHeadings[index] {
                        AppGroupLabel(heading).padding(.horizontal, AppLayout.inset).padding(.top, AppLayout.gridGap)
                    }
                    if state.withChoice.contains(panel) {
                        LibraryFilterOverviewSection(panel: panel, state: state, covers: covers)
                    } else {
                        AppSheetLabel(panel.label)
                        Text("None with these filters").loopText(LoopType.caption).padding(.horizontal, AppLayout.inset)
                    }
                    AppSheetSectionEnd()
                }.id(panel.rawValue)
            }
            if !state.sections.isEmpty { AppSheetDivider() }
        }
    }
}
