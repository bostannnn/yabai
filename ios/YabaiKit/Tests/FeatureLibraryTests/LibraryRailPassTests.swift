import CoreModel
import Testing
@testable import FeatureLibrary

@MainActor struct LibraryRailPassTests {
  @Test func redrawsAndJumpsReadEachBookOnce() {
    let books = ["", "2", "Apple", "Apple pie", "Bear", "City"].map {
      ReadableItem(id: $0, sourceType: .LOCAL, libraryId: "lib", title: $0, format: .PDF)
    }
    var input = LibraryScreenInput(source: .LOCAL, browseContextKey: "root", items: books)
    input.sortMode = .TITLE
    let state = LibraryScreenState(input: input)
    for (letter, offset) in [("A", 2), ("C", 5), ("#", 1), ("B", 4)] {
      input.fadeReadItems.toggle()
      state.update(input)
      #expect(state.railVisible)
      #expect(state.letters == ["#", "A", "B", "C"])
      state.jump(to: letter)
      #expect(state.scrollCommand?.position.index == state.leadingCount + offset)
    }
    #expect(state.railBookReads == books.count)
    input.items.reverse()
    input.sortReversed = true
    state.update(input)
    #expect(state.letters == ["C", "B", "A", "#"])
    state.jump(to: "A")
    #expect(state.scrollCommand?.position.index == state.leadingCount + 2)
    #expect(state.railBookReads == books.count * 2)
  }
}
