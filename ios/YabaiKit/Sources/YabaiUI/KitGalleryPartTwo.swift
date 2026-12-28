import SwiftUI
import CoreModel

/// Kept separate so the foundation gallery does not grow into a screen-sized implementation.
public struct KitGalleryPartTwo: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.dynamicTypeSize) private var size
    @State private var minimum = "50"
    @State private var maximum = ""
    @State private var checked = true
    @State private var tab = 0
    @State private var value = 0.5
    @State private var range: ClosedRange<Double> = 0.25...0.75
    @State private var query = "lantern"
    @State private var letter: String? = "A"
    @State private var items = ["Kavita", "Grimmory", "Local"]
    @State private var reorder = AppReorderState { _, _ in }
    @State private var toast = AppToastState()
    @State private var showAnchor = false
    @State private var showPanel = false
    @State private var showSearch = false
    @State private var search = AppSearchPanelState()
    let snapshot: Bool
    public init(snapshot: Bool = false) { self.snapshot = snapshot }
    public var body: some View {
        samples.onAppear { reorder.onMove = { items = items.movedItem(fromIndex: $0, toIndex: $1) } }
            .overlay { if !snapshot { AppToastHost(state: toast) } }
    }
    public var samples: some View {
        VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
            AppSettingsGroup(label: "Reading defaults") {
                AppSettingsRow("Download", supporting: "Ready", icon: .Download, value: "Wi-Fi", onClick: {}, supportingTone: .good)
                AppSettingsRowDivider()
                AppSettingsRow("Font", value: "Manrope", onClick: {}, sheetValue: true)
                AppSettingsRow("Sync", supporting: "Sign-in needed", supportingTone: .problem, supportingContent: { AppProgressBar(fraction: 0.5) }) {
                    AppSwitch(checked: checked, label: "Sync", onCheckedChange: { checked = $0 })
                }
            }
            AppFormRow("Font", supportingText: "The reader's typeface") { AppTextButton("Manrope") {} }
            AppChoiceRow("Layout", options: [0, 1, 2], selected: tab, onSelected: { tab = $0 }, optionLabel: { ["Auto", "Single", "Spread"][$0] })
            AppSliderRow("Brightness", value: $value, valueLabel: "\(Int(value * 100))%")
            AppStepperRow("Text size", valueLabel: "\(Int(value * 20))", onDecrement: { value -= 0.05 }, onIncrement: { value += 0.05 })
            catalog
            AppCheckRow("London", checked: !checked, count: 28, share: 0.2, indent: true) { checked.toggle() }
            HStack { AppCheckBox(checked: false); AppCheckBox(checked: true) }
            AppPanel {
                AppBookRow("The Lantern Keepers", onClick: {}) { art(0) } supporting: { AppBookRowLine("M. Wren · 12%") } leading: { AppBookRowNumber(1) }
                AppListRowDivider()
                AppListRow("Night reading", line: "Reading list · 9 of 22 read", onClick: {}, progress: 0.4, pinned: true, updatesItself: true, highlight: "Night") {
                    AppListCover(count: 4, cell: art)
                } contextMenu: {
                    Button("Pin") { checked.toggle() }; Button("Hide") {}; Button("Select several") {}; Button("Edit") {}
                }
            }
            HStack(alignment: .top, spacing: AppLayout.gridGap) {
                ForEach([0, 1, 3, 4], id: \.self) { count in AppListCover(count: count, cell: art).frame(width: AppBookRowDefaults.coverWidth) }
            }
            AppCoverAccentTheme(colors: coverColors) {
                AppPanel { AppSettingsRow("Cover accent", selected: true); AppButton("Continue") {}.padding(AppLayout.inset) }
            }
            HStack(spacing: AppLayout.gridGap) {
                AppLetterStrip(letters: ["#", "A", "B", "C"], present: ["A", "C"], current: letter) { letter = $0 }
                AppLetterBubble(letter: letter ?? "A")
                AppGroupLabel("Authors", count: "1,284")
            }
            AppTimeline(entries: [AppTimelineEntry(key: "19", label: "19th century", count: 35, selected: checked), AppTimelineEntry(key: "war", label: "World War II", count: 12, selected: false, period: true)], onToggle: { _ in checked.toggle() })
            AppHistogram(counts: [0, 4, 16, 8, 2, 1, 9], highlighted: 1...4)
            AppRangeSlider(values: $range, label: "Pages", steps: 6)
            AppSliderScale(marks: [(0, "0"), (0.25, "100"), (0.6, "300"), (1, "1,000+")])
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element) { index, item in
                    AppSettingsRow(item, showChevron: false, trailing: { AppSwitch(checked: checked, label: item, onCheckedChange: { checked = $0 }) }, leading: {
                        AppReorderHandleIcon(state: reorder, index: index, label: item)
                    }).appReorderableItem(state: reorder, index: index)
                }
            }.appReorderContainer(state: reorder)
            HStack(spacing: AppLayout.smallGap) {
                AppTabPill("In progress", selected: tab == 0, count: 3) { tab = 0 }
                AppTabPill("Finished", selected: tab == 1, count: 1474) { tab = 1 }
            }
            LoopEmptyMessage("No matches", body: "Try a different name.") {
                LoopPrimaryAction("Clear search", icon: .ArrowForward) { query = "" }
            }
            AppEmptyState("No books yet", body: "Add a book to get started.") { AppEmptyStateBooks() } actions: { AppButton("Add a book") {} }
            AppToast(message: AppToastMessage(text: "Added to your list", icon: .added, supportingText: "Night reading", actionLabel: "Undo"))
            AppSnackbar(message: AppSnackbarMessage(text: "Library updated", actionLabel: "Open"), actionContentColor: theme.colors[.inverseOnSurface].color)
            AppSearchBar(query: $query, placeholder: "Search library", focus: .constant(false), onCancel: { query = "" })
            AppSearchEndRow("Show all 12 in All books") {}
            HStack {
                AppTextButton("At word") { showAnchor.toggle() }
                AppTextButton("Reader panel") { showPanel.toggle() }
                AppTextButton("Toast") { toast.show(AppToastMessage(text: "Added to your list")) }
            }
            ZStack {
                Color.clear
                if showAnchor || snapshot { AppAnchoredCard(anchor: CGRect(x: 120, y: 30, width: 60, height: 20), onDismissRequest: { showAnchor = false }) { AppBookRowLine("A small translation at the word.") } }
            }.frame(height: 160)
            AppFloatingPanel(visible: showPanel || snapshot, title: "Reading settings", onDismissRequest: { showPanel = false }) {
                AppSettingsRow("Direction", value: "Left to right", sheetValue: true)
            }.frame(height: 500)
            if snapshot {
                AppFloatingPanel(visible: true, title: "Contents", onDismissRequest: {}, topBarInset: 56) {
                    AppSettingsRow("Chapter one", sheetValue: true)
                }.frame(height: 300)
            }
            if !snapshot {
                AppTextButton("Full-screen search") { showSearch.toggle() }
                if showSearch { AppSearchPanel(query: $query, placeholder: "Search library", state: search, onCancel: { search.dismiss() }, onClosed: { showSearch = false; search = .init() }) { AppBookRow("The Lantern Keepers", cover: { art(0) }) }.frame(height: 400) }
            }
        }
    }
    @ViewBuilder private var catalog: some View {
        AppPanelHeader("Filters", subtitle: "Showing 38 books", onClose: {},
                       beside: AnyView(LoopJackets(count: 3, width: LoopJacketDefaults.header, cover: art)))
            .environment(\.loopSheet, true)
        LoopCountBands(options: [
            .init(label: "In progress", count: 8, selected: checked),
            .init(label: "Finished", count: 24, selected: false),
            .init(label: "Not started", count: 6, selected: !checked)
        ]) { _ in checked.toggle() }
        AppSheetLabel("Genre", more: "All 19", onMore: { showPanel = true })
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: LoopJacketDefaults.columns(size))) {
            ForEach(["Mystery", "Historical fiction"], id: \.self) { name in
                let selected = (name == "Mystery") == checked
                LoopJacketChoice(name, selected: selected, count: 17, onToggle: { checked.toggle() }) {
                    LoopJackets(count: 2, width: LoopJacketDefaults.grid, picked: selected, cover: art)
                }
            }
        }
        AppFlowRow(horizontal: LoopFacetDefaults.gap, vertical: .zero) {
            LoopFacetButton("EPUB", selected: checked, count: 38) { checked.toggle() }
            LoopFacetButton("PDF", selected: !checked, count: 9) { checked.toggle() }
            LoopFacetButton("Comics", selected: false, count: 0, enabled: false) {}
        }
        AppCheckRow("English", checked: checked, supporting: "1,474", share: 0.65, found: 0..<3, jackets: {
            LoopJackets(count: 2, width: LoopJacketDefaults.row, slots: 3, picked: checked, cover: art)
        }) { checked.toggle() }
        LoopJacketRow("Mystery", supporting: "Genre · 38 books", onClick: { showPanel = true }) {
            LoopJackets(count: 3, width: LoopJacketDefaults.result, cover: art)
        }
        let fields = size.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
        fields {
            LoopNumberField("Minimum", value: $minimum, placeholder: "0", readOnly: snapshot)
            LoopNumberField("Maximum", value: $maximum, readOnly: snapshot)
        }
    }

    @ViewBuilder private func art(_ index: Int) -> some View {
        let colors: [AppColorToken] = [.primary, .tertiary, .secondaryContainer, .primaryContainer]
        RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).fill(DesignTokens.paper.colors[colors[index % colors.count]].color)
            .overlay { Text(String(index + 1)).appTextStyle(DesignTokens.Typography.panelTitle).foregroundStyle(DesignTokens.paper.colors[.onPrimary].color) }
    }
    private var coverColors: AppCoverColors {
        appCoverColors(AppCoverSwatches(ambient: Int32(bitPattern: 0xFF2B2F4E), ambientSecond: Int32(bitPattern: 0xFF5D3C50), accent: Int32(bitPattern: 0xFFE07A62)), dark: isAppThemeDark(theme),
                       fallbackAccent: theme.colors.primary, fallbackOnAccent: theme.colors.onPrimary)
    }
}
#Preview { KitPreview { KitGalleryPartTwo() } }
