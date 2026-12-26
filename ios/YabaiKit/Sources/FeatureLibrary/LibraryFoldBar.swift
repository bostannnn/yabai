import SwiftUI
import YabaiUI

package struct LibraryFoldBar: View {
  let page: LibraryFoldPage
  package init(page: LibraryFoldPage) { self.page = page }

  package var body: some View {
    let tools = AppLayout.iconTouchSize * 2 + AppLayout.inset
    let words = page.words
    let index = page.pile.settled
    ZStack(alignment: .leading) {
      ZStack(alignment: .leading) {
        ForEach(page.near(), id: \.self) { book in
          if words.indices.contains(book) {
            BarWords(words: words[book]).equatable()
              .modifier(SweptWith(pile: page.pile, index: book, travel: 40))
          }
        }
      }
      .frame(maxWidth: AppLayout.actionMaxWidth, alignment: .leading)
      .padding(.leading, LoopPileType.barStart)
      .modifier(BarArrival(fold: page.fold))
      .modifier(PilePresence(fold: page.fold))
      .allowsHitTesting(false).accessibilityHidden(true)

      if page.fold.isUp && !page.fold.held && words.indices.contains(index) {
        let front = words[index]
        AppCoverButton("\(front.action): \(front.spoken)", action: page.readFront) {
          Rectangle().opacity(0)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(height: libraryFoldBar)
    .padding(.trailing, tools)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
  }
}

private struct BarWords: View, Equatable {
  let words: LibraryPileWords

  var body: some View {
    VStack(alignment: .leading, spacing: LoopPileType.gap) {
      BarTitle(title: words.title)
      PileProgress(words: words)
        .frame(maxWidth: LoopPileType.barLine)
        .frame(height: LoopPileType.barHeight)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct BarTitle: View {
  @Environment(\.loopColors) private var colors
  #if DEBUG
  @Environment(\.pileBody) private var bodyRan
  #endif
  let title: String

  var body: some View {
    #if DEBUG
    let _ = bodyRan?.record("bar " + title)
    #endif
    Text(verbatim: title).loopText(LoopPileType.smallTitle)
      .lineLimit(1).foregroundStyle(colors.coverInk)
  }
}

private struct BarArrival: ViewModifier {
  let fold: LibraryFoldState
  func body(content: Content) -> some View {
    let pose = fold.pose
    content.opacity(Double(pileRamp(pose, 0.62, 0.96)))
      .offset(y: AppLayout.gridGap * CGFloat(1 - pileRamp(pose, 0.55, 1)))
  }
}

package extension View {
  func libraryFoldName(_ fold: LibraryFoldState) -> some View {
    modifier(FoldName(fold: fold))
  }
}

private struct FoldName: ViewModifier {
  let fold: LibraryFoldState
  func body(content: Content) -> some View {
    content.opacity(Double(1 - pileRamp(fold.pose, 0.2, 0.5)))
      .allowsHitTesting(!fold.isUp).accessibilityHidden(fold.isUp)
  }
}

package struct LibraryInProgressButton: View {
  @Environment(\.loopColors) private var colors
  let fold: LibraryFoldState
  let count: Int
  let shown: Bool
  let toggle: () -> Void

  package init(fold: LibraryFoldState, count: Int, shown: Bool, toggle: @escaping () -> Void) {
    self.fold = fold
    self.count = count
    self.shown = shown
    self.toggle = toggle
  }

  package var body: some View {
    AppCoverButton("In progress", action: toggle) {
      HStack(spacing: LoopPileType.gap) {
        AppIcon(.PileN, size: AppLayout.fieldIcon)
        Text(verbatim: String(count)).loopText(LoopPileType.number).lineLimit(1)
      }
      .foregroundStyle(shown ? colors.background : colors.coverInk)
      .padding(.leading, LoopPileType.numberStart).padding(.trailing, AppLayout.sheetLabelTop)
      .frame(height: AppLayout.iconButtonSize)
      .background { LoopPileGlass(selected: shown) }
      .frame(height: AppLayout.iconTouchSize)
    }
    .accessibilityValue(Text(verbatim: String(count)))
    .accessibilityAddTraits(shown ? .isSelected : [])
    .libraryFoldName(fold)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
  }
}
