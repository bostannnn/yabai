import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryFilterSheet: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    private var dialog: AnyView?
    private var docked = false
    private var headingView: LibraryView = .All
    private let presenter: UUID?

    public init(state: LibraryFilterSheetState, covers: LibraryFilterCovers? = nil) {
        self.init(state: state, covers: covers, dialog: nil)
    }

    init(state: LibraryFilterSheetState, covers: LibraryFilterCovers?, dialog: AnyView?,
         docked: Bool = false, headingView: LibraryView = .All, presenter: UUID? = nil) {
        self.headingView = headingView
        self.docked = docked
        self.state = state
        self.covers = covers
        self.dialog = dialog
        self.presenter = presenter
    }

    private func dismiss() {
        guard state.isPresented, presenter == nil || presenter == state.presenter else { return }
        let cancel = state.listMode?.countBefore == nil ? nil : state.listMode?.onCancel
        state.dismiss()
        cancel?()
    }

    private var surface: LibraryFilterSurface {
        LibraryFilterSurface(state: state, covers: covers, dialog: dialog, docked: docked,
                             headingView: headingView)
    }

    public var body: some View {
        if docked {
            surface
        } else {
            Rectangle().opacity(0).frame(width: .zero, height: .zero)
                .modifier(AppSheetPresentation(
                    isPresented: Binding(get: { state.isPresented }, set: { if !$0 { dismiss() } }),
                    height: surface.height, onDismiss: dismiss
                ) { surface })
        }
    }
}

struct LibraryFilterSurface: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.libraryTagSorting) private var tagContext
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    var dialog: AnyView?
    var docked = false
    var headingView: LibraryView = .All
    private var editingRules: Bool {
        get { state.editingRules }
        nonmutating set { state.editingRules = newValue }
    }
    private var editedName: String? {
        get { state.editedName }
        nonmutating set { state.editedName = newValue }
    }
    @State private var arrived = false

    private var savedList: LibraryFilterListMode? {
        guard !docked, let mode = state.listMode, mode.countBefore != nil else { return nil }
        return mode
    }
    private var showsSummary: Bool { savedList != nil && state.page == nil && !editingRules }
    private var saveInHeader: Bool {
        docked && state.listMode == nil && state.onSaveAsList != nil && size < .xxxLarge
    }
    var height: AppSheetHeight { showsSummary ? .content : .full }

    private func close() {
        if savedList != nil && !showsSummary {
            if state.page != nil { state.back() }
            editingRules = false
        } else if let savedList {
            state.dismiss()
            savedList.onCancel()
        } else { state.dismiss() }
    }

    var body: some View {
        Group {
            if docked {
                VStack(spacing: .zero) {
                    header
                    panel
                    footer.padding(.horizontal, AppLayout.inset)
                }
                .padding(.vertical, AppLayout.gridGap)
                .environment(\.loopSheet, true)
                .loopDockedPanel()
            } else {
                AppSheetLayout(title: nil, height: height, scrollsContent: false, headerContent: AnyView(header)) {
                    panel
                } primaryAction: { footer }
            }
        }
        .appDynamicType()
        .task(latest: state.facetRequest) { await state.prepareFacets() }
        .environment(\.filterCoversArrived, arrived)
        .task(latest: covers.map(ObjectIdentifier.init)) {
            await Task.yield()
            guard !Task.isCancelled else { return }
            arrived = true
            await covers?.prepare()
        }
        .task(latest: ObjectIdentifier(tagContext)) { await state.updateTagContext(tagContext) }
    }

    private var beside: AnyView? {
        guard !docked, !showsSummary, state.page == nil, !size.isAccessibilitySize, let covers else { return nil }
        let books = Array(covers.showing().prefix(3))
        guard !books.isEmpty else { return nil }
        return AnyView(LibraryFilterHeaderJackets(covers: covers, books: books))
    }

    private var goBack: (() -> Void)? {
        guard state.page != nil else { return nil }
        return { state.back() }
    }

    private var saveAsList: (() -> Void)? {
        guard state.anyApplied, state.onSaveAsList != nil else { return nil }
        return { state.saveAsList() }
    }

    var header: some View {
        AppPanelHeader(showsSummary ? "Smart list" : state.title,
                       subtitle: showsSummary || saveInHeader ? nil : state.subtitle,
                       onBack: goBack, onClose: close,
                       backContentDescription: "Back to filters", closeContentDescription: docked ? "Close filters" : "Close",
                       beside: beside) { headerActions }
            .fixedSize(horizontal: false, vertical: true)
    }

    var panel: some View {
        Group {
            if showsSummary, let mode = savedList {
                LibrarySavedListSummary(
                    state: state, name: Binding(get: { editedName ?? mode.title }, set: { editedName = $0 }),
                    edit: { editingRules = true })
            } else {
                LibraryFilterContent(state: state, covers: covers, headingView: docked ? headingView : .All)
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
        if let page = state.page {
            if page.selectedCount(filterState: state.filters) > 0 {
                AppTextButton("Clear", action: state.clearPage)
            }
        } else if saveInHeader, let save = state.onSaveAsList {
            AppTextButton("Save as list", enabled: state.anyApplied, contentColor: colors.action, action: save)
        }
    }

    @ViewBuilder var footer: some View {
        if state.page != nil {
            VStack(spacing: AppLayout.headingGap) {
                if state.page == .Pages && state.pagesState.typing {
                    Text(bookCountLabel(count: state.shownCount)).loopText(LoopControlType.label)
                        .foregroundStyle(colors.action)
                }
                LoopPrimaryAction("Done", icon: .Check, action: state.back)
                    .accessibilityIdentifier("filter-detail-done")
            }
        } else if let mode = state.listMode {
            let name = editedName ?? mode.title
            LibraryFilterFoot(label: savedList != nil && editingRules ? "Done" : mode.primaryLabel,
                              enabled: mode.primaryEnabled && (!(showsSummary || docked) || !trimmed(name).isEmpty),
                              primary: {
                if savedList != nil && editingRules { editingRules = false }
                else if showsSummary || docked, let save = mode.onSaveNamed { save(name) }
                else { mode.onPrimary() }
            }, quietLabel: mode.cancelLabel, quiet: mode.onCancel)
        } else if docked {
            if !saveInHeader, state.anyApplied, let save = state.onSaveAsList {
                LoopSecondaryAction("Save as list", action: save)
            }
        } else {
            LibraryFilterFoot(label: state.showLabel, icon: .ArrowForward, primary: state.showBooks,
                              quiet: saveAsList)
        }
    }
}

public struct LibraryFilterContent: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterCovers?
    let headingView: LibraryView
    public init(state: LibraryFilterSheetState, covers: LibraryFilterCovers? = nil, headingView: LibraryView = .All) {
        self.state = state
        self.covers = covers
        self.headingView = headingView
    }

    public var body: some View {
        if let page = state.page {
            LibraryFilterFacetPage(state: state, covers: covers).id(page)
        } else {
            LibraryFilterOverview(state: state, covers: covers, headingView: headingView)
        }
    }
}

private struct LibraryFilterHeaderJackets: View {
    let covers: LibraryFilterCovers
    let books: [ReadableItem]
    @Environment(\.filterCoversArrived) private var arrived

    var body: some View {
        LoopJackets(count: arrived ? books.count : 0, width: LoopJacketDefaults.header, slots: books.count) { i in
            if books.indices.contains(i) { covers.cover(books[i]) }
        }
    }
}
