import Foundation
import Testing
@testable import YabaiUI

struct AppReorderTest {
    private let bounds = [0: ReorderItemBounds(top: 0, height: 60), 1: ReorderItemBounds(top: 60, height: 60), 2: ReorderItemBounds(top: 120, height: 60)]
    @Test("an item stays put until its centre crosses a neighbour's centre") func anItemStaysPutUntilItsCentreCrossesANeighboursCentre() {
        for center: CGFloat in [90, 31, 149] { #expect(resolveReorderTarget(index: 1, draggedCenter: center, boundsByIndex: bounds) == 1) }
    }
    @Test("crossing a neighbour moves one step in that direction") func crossingANeighbourMovesOneStepInThatDirection() {
        #expect(resolveReorderTarget(index: 1, draggedCenter: 29, boundsByIndex: bounds) == 0)
        #expect(resolveReorderTarget(index: 1, draggedCenter: 151, boundsByIndex: bounds) == 2)
    }
    @Test("the ends of the list have nowhere further to go") func theEndsOfTheListHaveNowhereFurtherToGo() {
        #expect(resolveReorderTarget(index: 0, draggedCenter: -500, boundsByIndex: bounds) == 0)
        #expect(resolveReorderTarget(index: 2, draggedCenter: 500, boundsByIndex: bounds) == 2)
    }
    @Test("movedItem shifts one element and ignores bad indices") func movedItemShiftsOneElementAndIgnoresBadIndices() {
        let list = ["a", "b", "c"]
        #expect(list.movedItem(fromIndex: 0, toIndex: 1) == ["b", "a", "c"])
        #expect(list.movedItem(fromIndex: 0, toIndex: 2) == ["b", "c", "a"])
        #expect(list.movedItem(fromIndex: 2, toIndex: 0) == ["c", "a", "b"])
        #expect(list.movedItem(fromIndex: 1, toIndex: 1) == list)
        #expect(list.movedItem(fromIndex: 1, toIndex: 7) == list)
    }
    @Test @MainActor func dragPreservesFingerPositionAcrossUnequalRowsAndFastSwaps() {
        var list = ["a", "b", "c"]
        let state = AppReorderState { list = list.movedItem(fromIndex: $0, toIndex: $1) }
        state.updateBounds(index: 0, top: 0, height: 60); state.updateBounds(index: 1, top: 60, height: 80); state.updateBounds(index: 2, top: 140, height: 50)
        state.onDragStart(index: 0); state.onDrag(deltaY: 130)
        #expect(state.draggingIndex == 1); #expect(state.dragOffset == 50); #expect(list == ["b", "a", "c"])
        state.updateBounds(index: 1, top: 999, height: 999) // Dragged layout must not overwrite predicted resting bounds.
        state.onDrag(deltaY: 10)
        #expect(state.draggingIndex == 2); #expect(state.dragOffset == 10); #expect(list == ["b", "c", "a"])
        state.onDragEnd(); #expect(state.draggingIndex == nil); #expect(state.dragOffset == 0)
    }
    @Test func exactCentresAndBadSourceAreNoOps() {
        #expect(resolveReorderTarget(index: 1, draggedCenter: 30, boundsByIndex: bounds) == 1)
        #expect(resolveReorderTarget(index: 1, draggedCenter: 150, boundsByIndex: bounds) == 1)
        #expect([1, 2].movedItem(fromIndex: -1, toIndex: 0) == [1, 2])
    }
}
