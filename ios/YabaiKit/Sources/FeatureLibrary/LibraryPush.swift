import CoreModel
import SwiftUI
import YabaiUI

/// The host changes the targets. Only the layers that move observe them.
@MainActor @Observable package final class LibraryPush: Identifiable {
  package let screen: LibraryScreenState
  package let source: SourceType
  package var side: CGFloat = 0
  package var ground = 1.0
  package var paper = 1.0
  package var content = 1.0
  package var reduced = false
  package var base = true

  package init(screen: LibraryScreenState) {
    self.screen = screen
    source = screen.input.source
  }
}

/// All fields are behind all books, including the ones leaving the stage.
package struct LibraryPushGround: View {
  let push: LibraryPush
  let bar: CGFloat
  @LibraryFoldFontScale private var fontScale
  @Environment(\.loopColors) private var colors
  @Environment(\.loopRailVisible) private var railed

  package init(push: LibraryPush, bar: CGFloat) {
    self.push = push
    self.bar = bar
  }

  package var body: some View {
    let state = push.screen
    GeometryReader { proxy in
      if push.base { colors.background.ignoresSafeArea() }
      if let page = state.input.foldPage {
        let size = CGSize(width: proxy.size.width, height: proxy.size.height + proxy.safeAreaInsets.bottom)
        let window = LibraryFoldWindow(size: size, status: proxy.safeAreaInsets.top, scale: fontScale)
        let width = state.shelvesHidden && !state.saved.isFilterSheetOpen ? nil : window.pane
        let art = LibraryPileArt(provider: state.coverURL, visible: state.onCoverVisible)
        PileField(pile: page.pile, items: page.books.map(\.item), art: art)
          .modifier(LibraryGroundCutout(push: push, fold: page.fold, pane: width,
            top: bar + (railed ? 0 : proxy.safeAreaInsets.top)))
          .modifier(PileGround())
      }
    }
    .ignoresSafeArea(.container, edges: .bottom)
    .allowsHitTesting(false).accessibilityHidden(true)
  }
}

/// The lower sheet remains opaque. Cut its place out of the incoming colour, including the rounded corners.
struct LibraryGroundCutout: ViewModifier {
  let push: LibraryPush
  let fold: LibraryFoldState
  let pane: CGFloat?
  let top: CGFloat

  func body(content: Content) -> some View {
    content
      .mask {
        Rectangle().overlay {
          if !push.base {
            LibraryFoldPane.sheet
              .padding(.leading, pane ?? .zero)
              .padding(.top, top + (pane == nil ? fold.listTop : .zero))
              .blendMode(.destinationOut)
          }
        }.compositingGroup()
      }
      .opacity(push.ground)
  }
}

// Short and full headers can meet in the same push. The higher sheet bounds both piles.
@MainActor private func listEdge(_ fold: LibraryFoldState, _ others: [LibraryFoldState]) -> CGFloat {
  others.reduce(fold.listTop) { min($0, $1.listTop) }
}

struct LibraryPushedBooks: ViewModifier {
  let push: LibraryPush?
  let size: CGSize
  let vertical: Bool
  var fold: LibraryFoldState?
  var otherFolds: [LibraryFoldState] = []
  var bar = libraryFoldBar

  @ViewBuilder func body(content: Content) -> some View {
    if let push {
      let side = push.side
      content
        .offset(x: vertical ? 0 : size.width * side, y: vertical ? size.height * side : 0)
        .opacity(push.reduced ? (push.base ? push.content : push.paper) : 1)
        .mask(alignment: .top) {
          if let fold { Rectangle().frame(height: bar + listEdge(fold, otherFolds)) }
          else { Rectangle() }
        }
        .clipped()
    } else {
      content
    }
  }
}

struct LibraryPushedList: ViewModifier {
  @Environment(\.loopColors) private var colors
  let push: LibraryPush?
  var fold: LibraryFoldState?
  var otherFolds: [LibraryFoldState] = []
  var beside = false

  @ViewBuilder func body(content: Content) -> some View {
    if let push {
      content.opacity(push.content)
        .background {
          if let fold {
            LibraryFoldPane.sheet.fill(colors.background)
              .padding(.top, beside ? .zero : listEdge(fold, otherFolds))
          } else if !push.base {
            colors.background.ignoresSafeArea()
          }
        }
        .opacity(push.paper)
    } else {
      content
    }
  }
}
