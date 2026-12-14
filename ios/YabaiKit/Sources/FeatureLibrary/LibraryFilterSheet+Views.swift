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
    init(state: LibraryFilterSheetState, seriesCovers: LibraryFilterSeriesCovers?, dialog: AnyView?) {
        self.state = state
        covers = seriesCovers
        self.dialog = dialog
    }
    public var body: some View {
        Rectangle().opacity(0).frame(width: .zero, height: .zero)
            .modifier(AppSideSheet(isPresented: Binding(get: { state.isPresented }, set: { if !$0 { state.dismiss() } }),
                                   title: state.title, subtitle: state.subtitle, height: .full, scrollsContent: false,
                                   onBack: state.page == nil ? nil : { state.back() }, headerActions: AnyView(headerActions), onDismiss: state.dismiss, loop: true) {
                LibraryFilterContent(state: state, seriesCovers: covers)
                    .background { dialog }
                    .overlay {
                        if let sheet = state.tagSheet {
                            LibraryTagSortSheet(state: sheet, items: tagContext.items, coverImageUrlProvider: tagContext.coverImageUrlProvider)
                        }
                    }
            } primaryAction: { footer })
            .onChange(of: ObjectIdentifier(tagContext), initial: true) { _, _ in state.updateTagContext(tagContext) }
    }
    @ViewBuilder var headerActions: some View {
        if state.page != nil {
            if let page = state.page, page.selectedCount(filterState: state.filters) > 0 { AppTextButton("Clear", action: state.clearPage) }
        } else if state.anyApplied { AppTextButton("Clear all", action: state.clearAll) }
    }
    @ViewBuilder var footer: some View {
        if let mode = state.listMode {
            HStack(spacing: AppLayout.headingGap) {
                AppTextButton(mode.cancelLabel, action: mode.onCancel)
                AppButton(mode.primaryLabel, enabled: mode.primaryEnabled, action: mode.onPrimary)
            }
        } else {
            VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                if state.onSaveAsList != nil && !state.filters.isEmpty {
                    Text("Save as list keeps these filters, so the list changes as your library does.").appTextStyle(DesignTokens.Typography.bodySmall)
                }
                HStack(spacing: AppLayout.headingGap) {
                    if state.onSaveAsList != nil && !state.filters.isEmpty { AppTonalButton("Save as list", action: state.saveAsList) }
                    AppButton(containerColor: colors.action, contentColor: colors.onAction, action: state.showBooks) {
                        Text(state.showLabel).loopText(LoopType.action)
                    }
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
        if state.page != nil { LibraryFilterFacetPage(state: state) }
        else { LibraryFilterOverview(state: state, covers: covers) }
    }
}
struct LibraryFilterOverview: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterSeriesCovers?
    var body: some View {
        VStack(spacing: AppLayout.headingGap) {
            AppSearchField(query: Binding(get: { state.saved.findQuery }, set: state.setFindQuery), placeholder: "Find a place, tag, mood or author")
                .padding(.horizontal, AppLayout.inset)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: .zero) { sections }.scrollTargetLayout()
                }.scrollPosition(id: Binding(get: { state.saved.overviewSection }, set: { state.saved.overviewSection = $0 }), anchor: .top)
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
                    LibraryFilterOverviewSection(panel: panel, state: state, covers: covers)
                    AppSheetSectionEnd()
                }.id(panel.rawValue)
            }
            if !state.sections.isEmpty { AppSheetDivider() }
        }
    }
}
