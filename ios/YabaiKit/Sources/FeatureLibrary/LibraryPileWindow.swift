import CoreModel
import SwiftUI
import YabaiUI

/// Row zero owns all input. The field behind the scroll view never participates in hit testing.
package struct LibraryPileWindow: View {
  @Environment(\.layoutDirection) private var direction
  @Environment(\.isEnabled) private var enabled
  @Environment(\.bookOrigin) private var origin
  @Environment(\.loopColors) private var colors
  @FocusState private var focused: Bool
  let page: LibraryFoldPage
  let touch: LibraryPileTouch
  let gap: CGFloat
  let art: LibraryPileArt
  @State private var sideTap = PileTap()
  let bookActions: ((ReadableItem, @escaping () -> Void) -> [AppContextAction])?

  package init(page: LibraryFoldPage, touch: LibraryPileTouch, gap: CGFloat,
               art: LibraryPileArt, bookActions: ((ReadableItem, @escaping () -> Void) -> [AppContextAction])? = nil) {
    self.page = page
    self.touch = touch
    self.gap = gap
    self.art = art
    self.bookActions = bookActions
  }

  package var body: some View {
    let held = page.fold.held
    Group {
      if !enabled {
        Rectangle().opacity(0)
      } else if let front = page.front, page.words.indices.contains(page.pile.settled) {
        controls(front.item, words: page.words[page.pile.settled])
      } else {
        // Something clear has no place on the screen for VoiceOver unless it is given one.
        Rectangle().fill(colors.coverInk.opacity(0)).contentShape(.accessibility, Rectangle())
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(page.isLoading
            ? "Loading the books you are reading" : "\(nothingInProgress). \(openAnything)")
      }
    }
    .frame(maxWidth: .infinity)
    .frame(height: max(0, page.fold.range - gap))
    .allowsHitTesting(!held).accessibilityHidden(held)
    .accessibilityIdentifier("library-pile")
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    .onDisappear { touch.pressed = false; touch.focused = false }
    #if os(iOS)
    .background { RefreshInk(ink: colors.coverInk).allowsHitTesting(false) }
    #endif
  }

  private func controls(_ item: ReadableItem, words: LibraryPileWords) -> some View {
    let metrics = page.metrics
    let size = metrics.cover
    let top = LibraryFoldMetrics.coverTop - libraryFoldBar
    let side = min(metrics.width, LoopPileType.widest) / 2 - wordsInset - AppLayout.fieldIcon / 2
    return ZStack(alignment: .top) {
      Rectangle().fill(colors.coverInk.opacity(0)).contentShape(Rectangle())
        .observePileTap(sideTap, pile: page.pile)
        .onTapGesture { point in
          guard sideTap.stayed else { return }
          let x = (point.x - metrics.width / 2) * (direction == .rightToLeft ? -1 : 1)
          if let step = metrics.booksAside(aside: x, down: point.y + libraryFoldBar), step != 0 {
            page.pile.turnBy(step)
          }
        }
      VStack(spacing: .zero) {
        readButton.frame(width: size.width, height: size.height)
          .pileMenu(menu(item)) {
            art.cover(item).frame(width: size.width, height: size.height)
              .clipShape(AppCoverShape(comic: item.isComic))
          }
        readButton
      }.padding(.top, top)
      LoopPileHit(pile: page.pile, action: details)
        .frame(width: AppLayout.iconTouchSize, height: AppLayout.iconTouchSize)
        .offset(x: side, y: metrics.wordsTop - libraryFoldBar + (metrics.titleLine - AppLayout.iconTouchSize) / 2)
        .accessibilityLabel("Details")
    }
    .appCoverPileSwipe(page.pile, coverWidth: size.width)
    .focusable(!page.fold.held).focused($focused).focusEffectDisabled()
    .onChange(of: focused) { _, value in touch.focused = value }
    .onKeyPress(keys: [.leftArrow, .rightArrow, .return], phases: .down) { key in
      guard !page.fold.held, key.modifiers.isDisjoint(with: [.command, .option, .control, .shift])
      else { return .ignored }
      if key.key == .return { page.readFront(); return .handled }
      guard page.books.count > 1 else { return .ignored }
      let right = key.key == .rightArrow
      page.pile.turnBy(right == (direction == .leftToRight) ? 1 : -1)
      return .handled
    }
    .appCoverPileAccessibility(page.pile) { index in
      page.words.indices.contains(index) ? page.words[index].spoken : ""
    }
    .accessibilityLabel(page.description)
    .accessibilityAddTraits(.isButton)
    .accessibilityAction(.default, page.readFront)
    .accessibilityAction(named: Text(verbatim: words.action), page.readFront)
    .accessibilityAction(named: Text("Details"), details)
  }

  private var readButton: some View {
    LoopPileHit(pile: page.pile, press: { touch.pressed = $0 }) {
      if !page.fold.held { page.readFront() }
    }
  }

  private func details() {
    guard !page.fold.held, let item = page.front?.item else { return }
    origin?.wrappedValue = touch.namespace.map { LoopSheetOrigin(namespace: $0, key: textKey(item.id)) }
    page.showDetails()
  }

  private func menu(_ item: ReadableItem) -> [AppContextAction] {
    if let bookActions { return bookActions(item, details) }
    return [AppContextAction(id: "book-page", title: "Book page", action: details)]
  }
}

#if os(iOS)
import UIKit

private struct RefreshInk: UIViewRepresentable {
  let ink: Color
  func makeUIView(context: Context) -> Marker { Marker(frame: .zero) }
  func updateUIView(_ view: Marker, context: Context) {
    view.ink = UIColor(ink)
    view.apply()
  }

  final class Marker: UIView {
    var ink: UIColor?
    override func didMoveToWindow() {
      super.didMoveToWindow()
      if window != nil { apply() }
    }
    override func layoutSubviews() {
      super.layoutSubviews()
      apply()
    }
    func apply() {
      var ancestor = superview
      while let view = ancestor {
        if let scroll = view as? UIScrollView {
          if let wheel = scroll.refreshControl, let ink, wheel.tintColor != ink { wheel.tintColor = ink }
          return
        }
        ancestor = view.superview
      }
    }
  }
}
#endif
