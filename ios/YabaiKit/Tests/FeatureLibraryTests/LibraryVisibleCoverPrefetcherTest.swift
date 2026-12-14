import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryVisibleCoverPrefetcherTest {
  @Test("scrolling forward only prefetches trailing visible items") func test0() throws {
    let items = (0..<6).map { index in remoteItem(index: index) }

    let targets = try visibleRemoteCoverPrefetchTargets(
      visibleGridItemIndices: [0, 1, 2, 3, 4, 5], itemIndexOffset: 0, items: items,
      variant: LibraryCoverImageVariant.Grid, isScrollInProgress: true,
      scrollDirection: RemoteCoverPrefetchScrollDirection.Forward, maxTargetsWhileScrolling: 2,
      coverPrefetchKeyProvider: { item, _ in item.id })

    libraryAssertEqual(["item-4", "item-5"], targets.map { target in target.item.id })
  }

  @Test("idle prefetch keeps all visible items") func test1() throws {
    let items = (0..<4).map { index in remoteItem(index: index) }

    let targets = try visibleRemoteCoverPrefetchTargets(
      visibleGridItemIndices: [0, 1, 2, 3], itemIndexOffset: 0, items: items,
      variant: LibraryCoverImageVariant.Grid, isScrollInProgress: false,
      scrollDirection: RemoteCoverPrefetchScrollDirection.Idle, maxTargetsWhileScrolling: 2,
      coverPrefetchKeyProvider: { item, _ in item.id })

    libraryAssertEqual(
      ["item-0", "item-1", "item-2", "item-3"], targets.map { target in target.item.id })
  }

  @Test("paged grid slots map past unloaded placeholders after a rail jump") func test2() throws {
    // A rail jump to slot 200 loads one page there; every slot before $0 is still a placeholder.
    let loaded = (0..<6).map { remoteItem(index: 200 + $0) }
    let snapshot: [ReadableItem?] =
      Array(repeating: nil, count: 200) + loaded.map(Optional.some)
      + Array(repeating: nil, count: 100)
    // One leading header row: grid indices 199..206 are slots 198..205.
    let visibleGridItemIndices = Array(199...206)

    let targets = try visibleRemoteCoverPrefetchTargets(
      visibleGridItemIndices: visibleGridItemIndices, itemIndexOffset: 1, items: snapshot,
      variant: LibraryCoverImageVariant.Grid, isScrollInProgress: false,
      scrollDirection: RemoteCoverPrefetchScrollDirection.Idle, maxTargetsWhileScrolling: 2,
      coverPrefetchKeyProvider: { item, _ in item.id })
    // The loaded items alone lose the slot positions and match nothing on screen.
    let targetsFromLoadedItemsOnly = try visibleRemoteCoverPrefetchTargets(
      visibleGridItemIndices: visibleGridItemIndices, itemIndexOffset: 1,
      items: loaded.map(Optional.some), variant: LibraryCoverImageVariant.Grid,
      isScrollInProgress: false, scrollDirection: RemoteCoverPrefetchScrollDirection.Idle,
      maxTargetsWhileScrolling: 2, coverPrefetchKeyProvider: { item, _ in item.id })

    libraryAssertEqual(
      (200...205).map { index in "item-\(index)" }, targets.map { target in target.item.id })
    libraryAssertEqual([String](), targetsFromLoadedItemsOnly.map { target in target.item.id })
  }

  @Test("unsignaled targets exclude already requested keys") func test3() throws {
    let targets = [
      RemoteCoverPrefetchTarget(
        item: remoteItem(index: 0), prefetchKey: "item-0", variant: LibraryCoverImageVariant.Grid),
      RemoteCoverPrefetchTarget(
        item: remoteItem(index: 1), prefetchKey: "item-1", variant: LibraryCoverImageVariant.Grid),
      RemoteCoverPrefetchTarget(
        item: remoteItem(index: 2), prefetchKey: "item-2", variant: LibraryCoverImageVariant.Grid),
    ]

    var signaled = LibraryCoverPrefetchHistory()
    signaled.insert("item-0", item: remoteItem(index: 0), variant: .Grid)
    signaled.insert("item-2", item: remoteItem(index: 2), variant: .Grid)
    let unsignaledTargets = unsignaledRemoteCoverPrefetchTargets(
      targets: targets, signaledPrefetchKeys: signaled)

    libraryAssertEqual(["item-1"], unsignaledTargets.map { target in target.prefetchKey })
  }

  private func remoteItem(
    index: Int
  ) -> ReadableItem {
    return ReadableItem(
      id: "item-\(index)", sourceType: SourceType.KAVITA, libraryId: "library",
      remoteId: "remote-\(index)", remoteFileId: "file-\(index)", title: "Item \(index)",
      format: FormatType.CBZ, coverUrl: "https://example.com/\(index).jpg")
  }
}
