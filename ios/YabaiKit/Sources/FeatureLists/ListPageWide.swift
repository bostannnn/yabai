import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

struct ListPageWide<Controls: View, Grid: View>: View {
  let state: UserListPageState
  let size: CGSize
  let paneWidth: CGFloat
  let scale: Float
  let library: ListPileLibrary
  let art: ListFolderArt
  let context: LibraryItemActionContext?
  let onDeleteImported: ((ReadableItem) -> Void)?
  let onBack: () -> Void
  let actions: [AppContextAction]
  let selection: UserListBookSelectionActions?
  let controls: Controls
  @ViewBuilder let grid: (CGFloat) -> Grid

  @Environment(\.listPageInsets) private var insets
  @Environment(\.listPagePlaces) private var places
  @Environment(\.listFlight) private var flight
  @Environment(\.loopColors) private var colors
  @Environment(\.loopRailVisible) private var railed
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var touch = LibraryPileTouch()
  @State private var quick: UserListBook?
  @AccessibilityFocusState private var focused: Bool

  private var pane: ListPaneState { state.pane }
  private var page: LibraryFoldPage { pane.page }
  private var picking: Bool { state.selection != nil }
  private var pileArt: LibraryPileArt {
    LibraryPileArt(provider: art.tones, visible: art.onCoverVisible ?? { _, _ in })
  }

  private struct Window: Equatable {
    let size: CGSize
    let insets: EdgeInsets
    let width: CGFloat
    let scale: Float
    let strip: Bool

    var sheetWidth: CGFloat { size.width - (strip ? 0 : width) }
  }

  var body: some View {
    let window = Window(size: size, insets: insets, width: paneWidth, scale: scale, strip: pane.hidden)
    let request = ListPileRequest(name: textKey(state.list.name), books: state.books, library: library)
    let overArt = !railed && !colors.highContrast
    let clock = railed ? insets.top : .zero
    ZStack(alignment: .topLeading) {
      PileField(pile: page.pile, items: page.books.map(\.item), art: pileArt)
        .modifier(PileGround())
        .modifier(FlightPart(.field(height: size.height - clock, top: clock)))
        .padding(.top, clock)
      sheet
        .frame(width: window.sheetWidth)
        .padding(.leading, window.strip ? .zero : paneWidth)
        .padding(.top, insets.top + (window.strip ? libraryFoldBar : .zero))
        .modifier(FlightPart(.beside))
      pile(strip: window.strip)
        .frame(width: window.strip ? size.width : paneWidth, alignment: .top)
        .padding(.top, insets.top)
        // As one picture, or the covers shine through each other.
        .compositingGroup()
        .opacity(picking ? 0.42 : 1)
        .allowsHitTesting(!picking)
        .accessibilityHidden(picking)
        // Only the pile gets a priority: one on the sheet takes its buttons away from VoiceOver's finger.
        .accessibilitySortPriority(-1)
    }
    .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    .background(colors.background)
    .modifier(ListPileActions(state: state, book: $quick, context: context, art: art))
    .onChange(of: window, initial: true) { _, value in
      page.measure(size: CGSize(width: value.strip ? size.width : value.width, height: size.height - insets.top),
                   statusBar: insets.top, fontScale: scale)
      page.fold.move(to: value.strip ? page.fold.range : 0)
      places?.scrolled = false
      places?.pane = ListPanePlaces(pane: pane, origin: CGPoint(x: insets.leading, y: insets.top),
                                    sheetWidth: value.sheetWidth)
      flight?.layoutChanged()
    }
    .onChange(of: page.fold.range) { _, range in if pane.hidden { page.fold.move(to: range) } }
    .onChange(of: reduced, initial: true) { _, value in page.fold.reduceMotion = value }
    .onChange(of: overArt, initial: true) { _, value in
      if flight?.colorAtTop != value { flight?.colorAtTop = value }
    }
    .task(latest: request) {
      pane.connect(state, context: context)
      await pane.load(request)
      if !Task.isCancelled { flight?.layoutChanged() }
    }
  }

  private func pile(strip: Bool) -> some View {
    let art = pileArt
    return ZStack(alignment: .top) {
      LibraryPileLayer(page: page, touch: touch, art: art, inPane: true)
        .environment(\.travellingPileIndices, Set(flight?.plan?.covers.compactMap(\.pileIndex) ?? []))
      if strip {
        LibraryFoldBar(page: page)
      } else {
        LibraryPileWindow(page: page, touch: touch, gap: .zero, art: art) { item, details in
          guard let book = state.book(for: item) else { return [] }
          let more = AppContextAction(id: "book-actions", title: "Book actions") { quick = book }
          return [more] + state.bookMenu(book, context: context, onDeleteImported: onDeleteImported, details: details)
        }
        .padding(.top, libraryFoldBar)
      }
    }
    .frame(height: strip ? libraryFoldBar : page.metrics.height, alignment: .top)
    .clipped()
    .modifier(FlightPart(.rest))
  }

  private var sheet: some View {
    VStack(spacing: .zero) {
      row
      ScrollView {
        VStack(alignment: .leading, spacing: AppLayout.gridGap) {
          ListIntroduction(state: state)
          grid(size.width - (pane.hidden ? 0 : paneWidth))
        }
        .padding(.horizontal, appGutter())
        .padding(.bottom, AppLayout.contentBottom + insets.bottom)
      }
    }
    .appDynamicType()
    .background(colors.background)
    .clipShape(UnevenRoundedRectangle(topLeadingRadius: DesignTokens.Radius.radiusSheet,
                                      topTrailingRadius: DesignTokens.Radius.radiusSheet))
  }

  private var row: some View {
    ZStack {
      ViewThatFits(in: .horizontal) {
        commands(stacked: false)
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
          commands(stacked: true)
          controls
        }
      }
      .opacity(picking ? 0 : 1)
      .allowsHitTesting(!picking)
      .accessibilityHidden(picking)
      if picking { selection }
    }
    .frame(maxWidth: .infinity, minHeight: AppLayout.iconTouchSize + 2 * AppLayout.smallGap)
    .padding(.horizontal, appGutter()).padding(.vertical, AppLayout.headingGap)
  }

  private func commands(stacked: Bool) -> some View {
    HStack(spacing: AppLayout.headingGap) {
      AppIconButton(.ArrowBack, label: "Back to lists", action: onBack)
      HStack(spacing: AppLayout.countGap) {
        Text(state.list.name).loopText(LoopListPageStyle.wideName).foregroundStyle(colors.onBackground)
          .lineLimit(1).accessibilityAddTraits(.isHeader)
          .accessibilityFocused($focused)
          .onChange(of: flight?.focus, initial: true) { _, value in focused = value == .name }
          // ViewThatFits measures the shortened name before moving the commands below.
          .frame(idealWidth: AppLayout.iconTouchSize * 2, alignment: .leading)
        Text(state.headingCount).loopText(LoopListPageStyle.caption).monospacedDigit()
          .lineLimit(1).fixedSize().foregroundStyle(colors.muted)
      }.frame(maxWidth: .infinity, alignment: .leading)
      AppIconButton(pane.hidden ? .ShowShelves : .HideShelves,
                    label: pane.hidden ? "Show the books in front" : "Hide the books in front") {
        pane.hidden.toggle()
      }
      if !stacked { controls.fixedSize() }
      UserListPageToolbarItems(actions: actions)
    }
  }
}

struct ListIntroduction: View {
  let state: UserListPageState
  @Environment(\.loopColors) private var colors

  var line: String {
    ([state.caption] + state.summary.components(separatedBy: " · ").dropFirst()).joined(separator: " · ")
  }

  var editTitle: String? {
    guard state.list.isEditable else { return nil }
    if state.list.smart != nil { return "Change filters" }
    return state.list.kind == .ServerMagicShelf ? nil : "Edit"
  }

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      HStack(spacing: AppLayout.sectionGap) {
        VStack(alignment: .leading, spacing: AppLayout.smallGap) {
          Text(line).loopText(LoopListPageStyle.caption).foregroundStyle(colors.muted)
          ListDescription(state: state, secondary: colors.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
        if let editTitle {
          ViewThatFits(in: .horizontal) {
            HStack(spacing: AppLayout.headingGap) { actions(editTitle) }
            VStack(alignment: .trailing, spacing: AppLayout.smallGap) { actions(editTitle) }
          }
        }
      }
      ListRulePills(state: state, ink: colors.onBackground, secondary: colors.muted)
    }
  }

  @ViewBuilder private func actions(_ title: String) -> some View {
    if state.list.smart == nil, let add = state.onAddBooks {
      AppChip("Add books", selected: false, leadingIcon: .Add, onClick: add)
    }
    AppChip(title, selected: false, leadingIcon: state.list.smart == nil ? .Edit : .Tune, onClick: state.onEdit)
  }
}
