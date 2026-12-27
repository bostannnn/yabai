import SwiftUI

/// Shared preview harness, intentionally uses the generated theme values rather than a theme catalog.
struct KitPreview<Content: View>: View {
    let content: () -> Content
    init(@ViewBuilder content: @escaping () -> Content) { self.content = content }
    var body: some View {
        HStack(alignment: .top, spacing: AppLayout.gridGap) {
            sample(DesignTokens.graphite)
            sample(DesignTokens.paper)
        }
    }
    private func sample(_ theme: AppTheme) -> some View {
        AppBackground {
            VStack(alignment: .leading, spacing: AppLayout.gridGap) { content() }.padding(AppLayout.inset)
                .frame(width: AppLayout.sheetWidth)
        }.appTheme(theme)
    }
}
public struct KitGallery: View {
    @State private var showSheet = false
    @State private var showSideSheet = false
    @State private var showDialog = false
    @State private var showMenu = false
    public init() {}
    public var body: some View {
        AppScreenHost { samples; KitGalleryPartTwo() }
            .appTopBar(actions: { AppIconButton(.MoreHoriz, label: "Gallery actions") { showMenu = true } })
            .appSheet(isPresented: $showSheet, title: "Sort and view", height: .half) {
                AppSheetLabel("Cover size")
                AppSlider(value: .constant(0.5), label: "Cover size", steps: 2).padding(.horizontal, AppLayout.inset)
            }
            .modifier(AppSideSheet(isPresented: $showSideSheet, title: "Filters", height: .full) {
                AppSheetLabel("Format")
                AppChip("EPUB", selected: true) {}.padding(.horizontal, AppLayout.inset)
            } primaryAction: { AppButton("Show books") { showSideSheet = false } })
            .appDialog(isPresented: $showDialog) {
                AppDialogCard("Remove from library?") { Text("This clears local reading state.") } actions: {
                    AppDialogDismissButton("Cancel") { showDialog = false }
                    AppDialogConfirmButton("Remove", destructive: true) { showDialog = false }
                }
            }
    }
    /// Non-scrolling form for ImageRenderer; AppKit scroll views are not rasterized by it.
    public var samples: some View {
        VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
            HStack {
                AppTextButton("Sheet") { showSheet = true }
                AppTextButton("Filters") { showSideSheet = true }
                AppTextButton("Dialog") { showDialog = true }
            }
            AppMenu(expanded: $showMenu) { AppButton("Menu") { showMenu = true } } content: {
                AppMenuItem("Open") { showMenu = false }
                AppMenuSwitchItem("Fade read books", checked: .constant(true))
            }
            AppScreenTitle("The Lantern Keepers")
            AppSectionHeading("All books", count: "1,474")
            AppPanelHeader("Filters", subtitle: "Showing all 35", onBack: {}, onClose: {})
            HStack { AppButton("Continue") {}; AppTonalButton("Later") {}; AppTextButton("Clear") {} }
            HStack { AppIconButton(.Add, label: "Add") {}; AppTonalIconButton(.Close, label: "Close") {}; AppButtonSpinner() }
            HStack { AppChip("EPUB", selected: true, count: 14) {}; AppChip("CBZ", selected: false) {} }
            HStack { AppStatusPill("Connected", tone: .good); AppStatusPill("Offline", tone: .neutral) }
            AppProgressBar(fraction: 0.6)
            AppLinearProgress()
            AppCircularProgress(progress: 0.6)
            AppDivider()
            AppSearchField(query: .constant("lantern"), placeholder: "Search library")
            AppTextField("Server", value: .constant("https://books.example"))
            HStack { AppCheckbox(checked: true, label: "Checked", onCheckedChange: { _ in }); AppSwitch(checked: true, label: "Sync", onCheckedChange: { _ in }); AppRoundCheck(checked: true) }
            AppSlider(value: .constant(0.5), label: "Cover size", steps: 2)
            AppSegmentedRow { AppSegment("Month", selected: true) {}; AppSegment("Year", selected: false) {} }
            AppSheetLabel("Pages", value: "150–300")
            AppSheetDivider()
            AppSheetSectionEnd()
            AppPanel { Text("Panel").padding(AppLayout.inset) }
            AppBadge { Text("12").padding(AppLayout.headingGap) }
            AppMenuPanel { AppMenuHeading("Sort by"); AppMenuChoiceItem("Last read", selected: true) {}; AppMenuItem("List", supporting: "You pick the books") {}; AppMenuSwitchItem("Fade read books", checked: .constant(true)) }
            AppDialogCard("Remove from library?") { Text("This clears local reading state.") } actions: { AppDialogDismissButton("Cancel") {}; AppDialogConfirmButton("Remove", destructive: true) {} }
            Text("Glass").padding(AppLayout.inset).appGlass(in: Capsule())
            AppPanel { Text("Loading").padding(AppLayout.inset) }.appSkeletonPulse()
            KitPileSamples()
            Text("Book face").appTextStyle(AppBookType.title(AppTypography.displayTitle))
            AppTopBarCentredRow { AppIcon(.ArrowBack) } trailing: { AppIcon(.MoreHoriz) } centre: { Text("Centred") }
            TabBarPreview().frame(height: AppLayout.sheetWidth)
        }
    }
}
#Preview { KitPreview { NavigationStack { KitGallery() } } }

struct KitPileSamples: View {
    private let rest = AppCoverPileState(count: 7)
    private let halfway: AppCoverPileState
    private let tones = [Float(212), 20, 349, 156, 42, 272, 184].map { loopCoverTonesOf(hue: $0) }
    private let issues: [Image?]

    init() {
        halfway = AppCoverPileState(count: tones.count)
        halfway.take()
        halfway.pull(0.5 * pileStep)
        issues = tones.dropFirst().prefix(2).map { tone in
            let art = Self.art(tone).frame(width: 96, height: 144)
            return ImageRenderer(content: art).cgImage.map { Image(decorative: $0, scale: 1) }
        }
    }

    private static func art(_ tone: LoopCoverTones) -> some View {
        tone.glow.color.overlay {
            Circle().fill(.white.opacity(0.72)).padding(12)
                .overlay { Circle().fill(tone.night.color).padding(24) }
        }.overlay(alignment: .bottom) {
            tone.deep.color.frame(height: 17)
        }
    }

    private func pile(_ state: AppCoverPileState) -> some View {
        LoopCoverField(state: state, tones: tones)
            .frame(height: 212)
            .overlay {
                AppCoverPile(state: state, count: tones.count, coverSize: CGSize(width: 104, height: 156)) { index in
                    Self.art(tones[index]).coverSpine()
                }
            }.clipped()
    }

    var body: some View {
        VStack(spacing: AppLayout.gridGap) {
            pile(rest)
            pile(halfway)
            ForEach([ComicPileStep.wide, .close], id: \.self) { step in
                HStack(spacing: AppLayout.gridGap) {
                    ForEach([2, 1, 0], id: \.self) { count in
                        Self.art(loopCoverTones(nil))
                            .modifier(LoopJacket(comic: true))
                            .comicPile(step: step, issues: Array(issues.prefix(count)))
                            .padding(.trailing, step.aside * 2)
                            .padding(.bottom, step.down * 2)
                            .frame(width: step == .wide ? 94 : 74, height: step == .wide ? 141 : 111)
                    }
                }
            }
        }
    }
}

#Preview("Cover piles") {
    HStack {
        ForEach([DesignTokens.graphite, DesignTokens.paper, DesignTokens.highContrast], id: \.id) { theme in
            AppBackground { KitPileSamples().frame(width: 360) }.appTheme(theme)
        }
    }
}
