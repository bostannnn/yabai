import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import Testing
@testable import YabaiUI

@Suite(.serialized) @MainActor
struct ComponentRenderTest {
    /// Real ImageRenderer output at 1 pixel per point, not just a layout constant assertion.
    private func render<V: View>(_ view: V, height: Int? = nil, width: Int? = nil, theme: AppTheme = DesignTokens.graphite,
                                  source: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let renderer = ImageRenderer(content: view.appTheme(theme))
        renderer.scale = 1
        let image = try #require(renderer.cgImage, "\(source) produced no image", sourceLocation: sourceLocation)
        #expect(image.width > 0 && image.height > 0, sourceLocation: sourceLocation)
        if let height { #expect(image.height == height, "\(source): got \(image.height)", sourceLocation: sourceLocation) }
        if let width { #expect(image.width == width, "\(source): got \(image.width)", sourceLocation: sourceLocation) }
    }
    @Test func buttons() throws {
        for theme in [DesignTokens.graphite, DesignTokens.paper] {
            try render(AppButton("Continue") {}, height: 40, theme: theme, source: "AppButton/README.md: 40")
            try render(AppTonalButton("Later") {}, height: 40, theme: theme, source: "AppButton/README.md: 40")
            try render(AppTextButton("Clear") {}, height: 40, theme: theme, source: "AppButton/README.md: 40")
            try render(AppIconButton(.Add, label: "Add") {}, height: 40, width: 40, theme: theme, source: "bundle.css .yb-icon-btn: 40")
            try render(AppTonalIconButton(.Close, label: "Close") {}, height: 40, width: 40, theme: theme, source: "bundle.css .yb-icon-btn: 40")
            try render(AppButtonSpinner(), height: 18, width: 18, theme: theme, source: "AppButton/README.md spinner: 18")
            try render(AppButton("Disabled", enabled: false) {}, height: 40, theme: theme, source: "AppButton/README.md: 40")
        }
    }
    @Test func sharedLookTouchAndWidth() throws {
        try render(AppButton("Done") {}.minimumTouchTarget(), height: 44, source: "Done hit target")
        try render(AppButton("Details", kind: .text, horizontalPadding: .zero) {}.minimumTouchTarget(), height: 44, source: "Details hit target")
        let letters = AppLetterGrid(alphabets: [AppLetterGridDefaults.latin], available: ["A"], onLetter: { _ in })
        try render(letters.frame(width: 350), height: 188, source: "Four rows of seven 44 pt targets")
        try render(letters.frame(width: 300), height: 236, source: "Five rows of six")
        for width in [370, 480, 481] {
            let action = LoopPrimaryAction("Connect", icon: .Cloud) {}
            let renderer = ImageRenderer(content: action)
            renderer.proposedSize = .init(width: CGFloat(width), height: nil)
            #expect(try #require(renderer.cgImage).width == (width > 480 ? 360 : width))
        }
        let row = AppCheckRow("Saint Vincent and the Grenadines", checked: false, count: 42, share: 0.5) {}
        let large = ImageRenderer(content: row.frame(width: 190).dynamicTypeSize(.accessibility2))
        #expect(try #require(large.cgImage).height > 52)
    }

    @Test func chipStates() throws {
        for selected in [true, false] { for enabled in [true, false] {
            try render(AppChip("EPUB", selected: selected, enabled: enabled, count: 12345) {}, height: 36, source: "AppChip/README.md: 36")
        } }
    }
    @Test func statusTones() throws {
        for tone in [AppStatusTone.good, .neutral, .problem] {
            try render(AppStatusPill("Connected", tone: tone), height: 28, source: "AppStatusPill/README.md: 28")
            try render(AppStatusDot(tone: tone), height: 8, width: 8, source: "AppStatusPill/README.md dot: 8")
        }
    }
    @Test func divider() throws { try render(AppDivider().frame(width: 200), height: 1, source: "AppDivider Material hairline: 1") }
    @Test func panelHeaderAndRowMinimum() throws {
        try render(AppPanelHeader("Filters", onClose: {}).frame(width: 360), height: 64, source: "AppPanelHeader/README.md: 40 control + 16 + 8 = 64")
        try render(AppPanelHeader("Author", onBack: {}, onClose: {}).frame(width: 360), height: 64, source: "AppPanelHeader/README.md: min 64")
        try render(AppPanelHeader("Filters").frame(width: 360), height: 64, source: "AppPanelHeader/README.md: min 64 even without buttons")
        try render(AppPanelHeader(nil, onClose: {}).frame(width: 360), height: 64, source: "AppPanelHeader/README.md: untitled 64")
        try render(AppPanelHeader("Filters", subtitle: "Showing all 35", onClose: {}).frame(width: 360), source: "AppPanelHeader subtitle may grow")
    }
    @Test func barFrame() throws {
        try render(AppTopBarCentredRow { AppIcon(.ArrowBack) } trailing: { AppIcon(.MoreHoriz) } centre: { Text("Title") }.frame(width: 380), height: 56, width: 380, source: "AppTopBar/README.md: custom frame 56; native toolbar uses OS sizing")
    }
    @Test func fields() throws {
        let reference = LoopNameField("Server", value: .constant("")).frame(width: 300)
        let height = try #require(ImageRenderer(content: reference).cgImage).height
        try render(AppTextField("Server", value: .constant("https://books.example"), singleLine: true).frame(width: 300), height: height, source: "Loop label, editor and rule")
        try render(AppTextField("Password", value: .constant(""), secure: true, trailing: { AppTextButton("Show") {} }).frame(width: 300), height: height, source: "Shared baseline")
        try render(AppSearchField(query: .constant(""), placeholder: "Search library").frame(width: 300), height: 46, source: "Loop inputsKit search: 46")
        try render(AppSearchField(query: .constant("lantern"), placeholder: "Search library").frame(width: 300), height: 46, source: "Loop inputsKit with clear button: 46")
        try render(AppSearchField(query: .constant(""), placeholder: "Search library", onClick: {}).frame(width: 300), height: 46, source: "Loop search entry: 46")
        try render(AppSearchField(query: .constant(""), placeholder: "Search library", height: 40).frame(width: 300), height: 40, source: "Explicit compact search height")
        try render(LoopNameField("List name", value: .constant("Weekend reading")).frame(width: 300), source: "Loop inputsKit name")
        try render(LoopDescriptionField("Description", value: .constant("")).frame(width: 300), source: "Loop inputsKit description")
    }
    @Test func controls() throws {
        try render(AppCheckbox(checked: true, label: "Selected", onCheckedChange: { _ in }), height: 40, width: 40, source: "Kit control frame: 40")
        try render(AppSwitch(checked: true, label: "Sync", onCheckedChange: { _ in }), source: "System switch sizing")
        try render(AppSlider(value: .constant(0.5), label: "Cover size").frame(width: 300), height: 40, source: "Kit control frame: 40; track 18, handle 28")
        try render(AppRoundCheck(checked: true), height: 22, width: 22, source: "AppControls.kt round check: 22")
    }
    @Test func progress() throws {
        for fraction: Double? in [0, 0.6, 1, nil] {
            try render(AppProgressBar(fraction: fraction).frame(width: 300), height: 4, source: "AppProgressBar/README.md: 4 (overrides Kotlin 6)")
        }
        try render(AppLinearProgress(progress: 0.5).frame(width: 300), height: 4, source: "Progress bar: 4")
        try render(AppCircularProgress(), height: 40, width: 40, source: "Kotlin circular default: 40")
        try render(AppIcon(.Download).padding(8).appProgressRing(progress: 0.5), height: 40, source: "AppProgressRingDefaults: 40")
        try render(Text("Progress").appProgressFill(fraction: 0.5), source: "Progress fill overlay")
    }
    @Test func segmented() throws {
        try render(AppSegmentedRow { AppSegment("Month", selected: true) {}; AppSegment("Year", selected: false) {} }.frame(width: 240), height: 44, source: "AppSegmentedRow/README.md: 36 + 4 + 4")
    }
    @Test func loopGraphicChoices() throws {
        for selected in [true, false] {
            let item = LoopGraphicChoice("Spread", selected: selected, action: {}) {
                AppIcon(.MenuBook, size: AppLayout.fieldIcon)
            }
            try render(item.frame(width: 112), height: 62, source: "Loop choicesKit graphic option: 62")
        }
    }
    @Test func menu() throws {
        try render(AppMenuItem("Open") {}.frame(width: 300), height: 52, source: "Loop native action row: 52")
        try render(AppMenuItem("List", supporting: "You pick the books") {}.frame(width: 300), height: 56, source: "AppMenu/README.md: 56")
        try render(AppMenuChoiceItem("Last read", selected: true) {}.frame(width: 300), height: 44, source: "AppMenu.kt: 44")
        try render(AppMenuSwitchItem("Fade read books", checked: .constant(true)).frame(width: 300), height: 44, source: "AppMenu.kt: 44")
        try render(AppMenuHeading("Sort by"), source: "Menu heading")
        try render(AppMenuPanel { AppMenuItem("Open") {} }.frame(width: 300), height: 68, source: "Loop native menu: 52 + 8 + 8")
        try render(AppMenu(expanded: .constant(false)) { AppIcon(.MoreHoriz) } content: { AppMenuItem("Open") {} }, height: 24, source: "Menu anchor remains icon size")
    }
    @Test func panels() throws {
        try render(AppPanel { AppPanelHeader("Panel") }.frame(width: 300), height: 64, source: "Panel wraps 64 header")
        try render(AppBadge { Text("12").padding(8) }, source: "Badge content-sized")
        try render(AppBackground { Text("Ground") }, source: "Background content-sized")
    }
    @Test func sheetSections() throws {
        try render(AppSheetLabel("Pages", value: "150–300").frame(width: 300), source: "AppSheetLabel text and insets")
        try render(AppSheetDivider().frame(width: 300), height: 1, source: "Sheet divider hairline: 1")
        try render(AppSheetSectionEnd().frame(width: 300).background(DesignTokens.graphite.colors[.surface].color), height: 16, source: "Sheet section end grid-gap: 16")
    }
    @Test func dialogBodyClosureIsNotTheLeadingImage() {
        let dialog = AppDialogCard("Question") { Text("Body") } actions: { AppDialogConfirmButton("OK") {} }
        #expect(type(of: dialog.leading) == EmptyView.self)
        #expect(type(of: dialog.content) == Text.self)
        let list = AppListDialog("Lists") { Text("Item") } actions: { AppDialogDismissButton("Cancel") {} }
        #expect(type(of: list.header) == EmptyView.self)
        #expect(type(of: list.content) == Text.self)
    }
    @Test func dialog() throws {
        try render(AppDialogConfirmButton("Remove", destructive: true) {}, height: 42, source: "AppDialog.kt: 42")
        try render(AppDialogDismissButton("Cancel") {}, height: 42, source: "AppDialog.kt: 42")
    }
    @Test func titles() throws {
        try render(AppScreenTitle("The Lantern Keepers").frame(width: 300), source: "Phone display title")
        try render(AppSectionHeading("All books", count: "1,474"), source: "Phone section heading")
        try render(Text("Book title").appTextStyle(AppBookType.title(AppTypography.displayTitle)), source: "Book serif")
    }
    @Test func icons() throws {
        for icon in AppIcons.allCases { try render(AppIcon(icon), height: 24, width: 24, source: "Icons/README.md: 24") }
        try render(AppIcons.Add.templateImage(), height: 24, width: 24, source: "Native template at 24 points")
    }
    @Test func groundPatterns() throws {
        for theme in DesignTokens.themes { try render(AppGround().frame(width: 100, height: 100), height: 100, width: 100, theme: theme, source: "Ground proposed size") }
    }
    @Test func glassPressSkeletonAndCover() throws {
        try render(Text("Glass").padding(20).appGlass(in: Capsule()), source: "Material glass")
        try render(AppButton("Press") {}, height: 40, source: "AppPress preserves size at rest")
        try render(AppPanelHeader("Loading").frame(width: 300).appSkeletonPulse(), height: 64, source: "Skeleton preserves header geometry")
        try render(AppPanel { Text("Book").padding(20) }.clipShape(AppCoverShape()).coverSpine(), source: "Book cover shape and spine")
        try render(AppPanel { Text("Comic").padding(20) }.comicPile(), source: "Comic pile")
    }
    @Test func sheetLayoutAndHosts() throws {
        try render(AppSheetLayout(title: "Filters", height: .content) { Text("Format").padding(20) } primaryAction: { AppButton("Show books") {} }.frame(width: 380), width: 380, source: "Content-sized sheet")
        try render(Text("Sheet anchor").appSheet(isPresented: .constant(false), title: "Filters") { Text("Format") }, source: "Sheet anchor")
        try render(Text("Side sheet anchor").modifier(AppSideSheet(isPresented: .constant(false), title: "Filters") { Text("Format") }), source: "Side sheet anchor")
        try render(Text("Dialog anchor").appDialog(isPresented: .constant(false)) { AppDialogCard("Question") }, source: "Dialog anchor")
    }
    @Test func screenHost() throws {
        try render(AppScreenHost { AppSectionHeading("Your lists") }.frame(width: 393, height: 500), height: 500, width: 393, source: "Native screen proposed viewport")
    }
    @Test func gallerySnapshots() throws {
        let output = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/ui-kit-renders")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for theme in [DesignTokens.graphite, DesignTokens.paper] {
            let renderer = ImageRenderer(content: AppBackground { KitGallery().samples.padding(16) }.frame(width: 393).appTheme(theme))
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            let url = output.appendingPathComponent("gallery-\(theme.id.rawValue).png")
            let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, image, nil)
            #expect(CGImageDestinationFinalize(destination))
        }
    }
    @Test func nativeNavigationFrame() throws {
        try render(NavigationStack { AppScreenHost { Text("Lists") }.appTopBar(title: "List") }.frame(width: 393, height: 500), height: 500, width: 393, source: "Native top toolbar proposed viewport")
        try render(TabBarPreview().frame(width: 393, height: 500), height: 500, width: 393, source: "Native tab frame proposed viewport")
    }
}
