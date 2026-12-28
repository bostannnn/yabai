import SwiftUI
import YabaiUI

/// The bottom inset belongs to the window too, even when the dock changes size.
struct LibraryFoldWindow: Equatable {
  let size: CGSize
  let status: CGFloat
  let scale: Float

  var pane: CGFloat? {
    let full = CGSize(width: size.width, height: size.height + status)
    guard !libraryListSlidesUp(size: full, fontScale: scale) else { return nil }
    return LoopReadingLayout.paneWidth(full, largeType: scale >= largeFoldText)
  }

  @MainActor func measure(_ page: LibraryFoldPage, hidden: Bool) {
    let width = hidden ? size.width : pane ?? size.width
    page.measure(size: CGSize(width: width, height: size.height), statusBar: status, fontScale: scale)
    page.fold.apart = pane != nil
    if pane != nil { page.fold.move(to: hidden ? page.fold.range : 0) }
  }
}

struct LibraryFoldPane: View {
  let screen: LibraryScreen
  let page: LibraryFoldPage
  let available: CGSize
  let insets: EdgeInsets
  @LibraryFoldFontScale private var fontScale
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.libraryDockHeight) private var dockHeight
  @Environment(\.loopColors) private var colors
  @State private var touch = LibraryPileTouch()
  @State private var heading: CGFloat = 0
  @State private var bar = libraryFoldBar

  static let sheet = UnevenRoundedRectangle(topLeadingRadius: DesignTokens.Radius.radiusSheet,
                                             topTrailingRadius: DesignTokens.Radius.radiusSheet)

  private var state: LibraryScreenState { screen.state }

  var body: some View {
    let bottom = insets.bottom
    let size = CGSize(width: available.width, height: available.height + bottom)
    let window = LibraryFoldWindow(size: size, status: insets.top, scale: fontScale)
    let hidden = window.pane != nil && state.shelvesHidden
    let docked = window.pane != nil && state.saved.isFilterSheetOpen && screen.slots.dockedPanel != nil
    let width = hidden && !docked ? nil : window.pane
    let push = screen.slots.push
    let height = push == nil ? bar : screen.slots.barHeight
    let art = LibraryPileArt(provider: state.coverURL, visible: state.onCoverVisible)
    ZStack(alignment: .top) {
      if push == nil { colors.background.ignoresSafeArea() }
      if page.metrics.width > 0 {
        if window.pane != nil && !hidden {
          if push == nil {
            PileField(pile: page.pile, items: page.books.map(\.item), art: art).modifier(PileGround())
          }
        } else {
          LibraryPileLayer(page: page, touch: touch, art: art, bar: height, staged: push != nil)
            .modifier(LibraryPushedBooks(push: push, size: size, vertical: window.pane != nil,
                                         fold: page.fold, otherFolds: screen.slots.otherFolds, bar: height))
        }
        VStack(spacing: .zero) {
          ZStack(alignment: .leading) {
            LibraryFoldBar(page: page)
              .modifier(LibraryPushedBooks(push: push, size: size, vertical: window.pane != nil))
              .padding(.trailing, window.pane == nil ? .zero : AppLayout.iconTouchSize)
            screen.slots.foldTools?(state, window.pane != nil)
          }
          .frame(minHeight: push == nil ? nil : height)
          .onGeometryChange(for: CGFloat.self) { max(libraryFoldBar, $0.size.height) } action: { bar = $0 }
          HStack(alignment: .top, spacing: .zero) {
            if let width {
              ZStack {
                if !hidden {
                  books(art: art, bottom: bottom)
                    .modifier(LibraryPushedBooks(push: push, size: size, vertical: true))
                    .opacity(docked ? 0 : 1)
                    .allowsHitTesting(!docked)
                    .accessibilityHidden(docked)
                }
                if docked { screen.slots.dockedPanel?(state).clipShape(Self.sheet) }
              }
              .frame(width: width)
              .transition(.opacity.animation(AppMotion.effects))
            }
            list(window: window, width: size.width - (width ?? 0), bottom: max(bottom, dockHeight), art: art)
          }
        }
      }
    }
    .ignoresSafeArea(.container, edges: .bottom)
    .overlay {
      if !docked && state.saved.isFilterSheetOpen { screen.slots.filterSheet?(state) }
    }
    .onChange(of: window, initial: true) { _, value in value.measure(page, hidden: hidden) }
    .onChange(of: hidden) { _, value in window.measure(page, hidden: value) }
    .onChange(of: page.fold.range) { _, range in
      if hidden { page.fold.move(to: range) }
    }
    .onChange(of: reduced, initial: true) { _, value in page.fold.reduceMotion = value }
  }

  private func books(art: LibraryPileArt, bottom: CGFloat) -> some View {
    ScrollView {
      ZStack(alignment: .top) {
        LibraryPileLayer(page: page, touch: touch, art: art, inPane: true)
          .offset(y: -libraryFoldBar)
        LibraryPileWindow(page: page, touch: touch, gap: .zero, art: art, bookActions: state.pileActions)
      }
      .frame(height: page.fold.range)
      .padding(.bottom, bottom)
    }
    .scrollBounceBehavior(.basedOnSize)
  }

  private func list(window: LibraryFoldWindow, width: CGFloat, bottom: CGFloat, art: LibraryPileArt) -> some View {
    let beside = window.pane != nil
    let rows = LibraryFoldRows(range: beside ? 0 : page.fold.range, heading: heading,
      sticky: fontScale < largeFoldText && !page.metrics.startsUp && state.tagSuggestions.isEmpty, beside: beside)
    let columns = screen.gridColumns(width: width)
    return GeometryReader { area in
      let list = LibraryFoldList(screen: screen, page: page, art: art, touch: touch,
        rows: rows, heading: $heading, columns: columns, height: area.size.height, bottom: bottom)
      Group {
        if state.refresh.canPullToRefresh {
          list.refreshable { await state.refresh.pull() }
        } else {
          list
        }
      }
      .clipShape(Self.sheet)
      .overlay { LibraryFoldOverlays(state: state, rows: rows, bottom: bottom) }
      .modifier(LibraryPushedList(push: screen.slots.push, fold: page.fold,
                                 otherFolds: screen.slots.otherFolds, beside: beside))
    }
    .environment(\.loopCommandsNamed, width >= wideWindow)
    .onChange(of: columns, initial: true) { state.setGridColumns(columns) }
  }
}
