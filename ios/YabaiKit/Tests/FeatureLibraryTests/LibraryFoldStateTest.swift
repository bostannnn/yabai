import Observation
import Synchronization
import Testing
@testable import FeatureLibrary

@MainActor struct LibraryFoldStateTest {
  @Test func pullMakesRoomWithoutChangingProgress() {
    let fold = LibraryFoldState(range: 200)
    fold.move(to: -32)
    #expect(fold.pulled == 32)
    #expect(fold.listTop == 232)
    #expect(fold.scrolled == 0 && fold.progress == 0 && !fold.isUp)
    fold.move(to: 99)
    #expect(fold.listTop == 101 && fold.pulled == 0)
    #expect(fold.pose == 0.495)
    fold.reduceMotion = true
    #expect(fold.pose == 0)
    fold.move(to: 100)
    #expect(fold.isUp && fold.pose == 1 && fold.progress == 0.5)
    fold.range = 300
    #expect(!fold.isUp && fold.pose == 0)
    fold.range = 0
    #expect(fold.isUp && fold.progress == 1)
  }

  @Test func observesTheThresholdOnceAndStopsObservingDeepScroll() {
    let fold = LibraryFoldState(range: 200)
    let changed = Mutex(false)
    withObservationTracking {
      _ = (fold.isUp, fold.range, fold.held)
    } onChange: {
      changed.withLock { $0 = true }
    }
    fold.range = 200
    fold.held = false
    fold.move(to: 90)
    #expect(!changed.withLock { $0 })
    fold.move(to: 100)
    let crossed = changed.withLock { $0 }
    #expect(crossed)
    fold.move(to: 500)
    let deep = Mutex(false)
    withObservationTracking {
      _ = (fold.offset, fold.scrolled, fold.isUp, fold.listTop, fold.pose)
    } onChange: {
      deep.withLock { $0 = true }
    }
    fold.move(to: 50_000)
    #expect(!deep.withLock { $0 })
    #expect(fold.listTop == 0 && fold.scrolled == 200)
  }

  @Test func snapUsesTheProjectedStopAndRespectsHeldAndListTargets() {
    let fold = LibraryFoldState(range: 100)
    fold.move(to: 40)
    #expect(fold.goal(velocity: 120) == 0)
    #expect(fold.goal(velocity: 121) == 100)
    let snap = LibraryFoldSnap(fold: fold)
    #expect(snap.destination(42, velocity: 0) == 0)
    #expect(snap.destination(43, velocity: 0) == 100)
    #expect(snap.destination(90, velocity: -121) == 0)
    #expect(snap.destination(170, velocity: -200) == 170)
    #expect(snap.destination(0, velocity: 200) == 0)
    fold.held = true
    #expect(fold.goal(velocity: -300) == 100)
    let held = LibraryFoldSnap(fold: fold)
    #expect(held.destination(-10, velocity: -300) == 100)
    #expect(held.destination(20, velocity: -300) == 100)
    #expect(held.destination(180, velocity: -300) == 180)
  }
}
