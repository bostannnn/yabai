import AppCore
import CoreModel
import FeatureLibrary
import Foundation
import Testing
@testable import YabaiApp

@MainActor struct LibraryStageTests {
  private let order: [SourceType] = [.LOCAL, .KAVITA, .GRIMMORY]

  private func screen(_ source: SourceType) -> LibraryScreenState {
    LibraryScreenState(input: .init(source: source, browseContextKey: source.rawValue))
  }

  private func complete(_ stage: LibraryStage, _ ticket: Int) {
    for _ in 0..<3 { stage.completed(ticket) }
  }

  @Test func eachLaterLibraryComesFromTheEndOnAPhoneAndBelowOnATablet() throws {
    for first in order {
      for last in order where first != last {
        let stage = LibraryStage()
        let sign = order.prefix(while: { $0 != last }).contains(first) ? 1 : -1
        stage.show(screen(first), order: order, animated: false)
        stage.show(screen(last), order: order, animated: true)
        let arriving = try #require(stage.shown)
        let leaving = try #require(stage.pages.first)
        #expect(arriving.side == CGFloat(sign) && arriving.ground == 0 && arriving.paper == 0)
        // Reordering a menu is not another selection, even before the next layout.
        stage.show(arriving.screen, order: order.reversed(), animated: true)
        stage.move(stage.turn)
        #expect(arriving.side == 0 && leaving.side == -CGFloat(sign))
        #expect(arriving.ground == 1 && arriving.paper == 1 && arriving.content == 1)
        #expect(leaving.ground == 1 && leaving.paper == 1 && leaving.content == 0)
      }
    }
  }

  @Test func aMissingSourceComesAfterTheSavedOrderAsInTheRail() {
    let stage = LibraryStage()
    stage.show(screen(.LOCAL), order: [.LOCAL], animated: true)
    stage.show(screen(.KAVITA), order: [.LOCAL], animated: true)
    #expect(stage.shown?.side == 1)
  }

  @Test func arrivingLibraryTakesTheBarAndKeepsItWhenTheOldOneIsGone() throws {
    let stage = LibraryStage()
    let a = screen(.KAVITA), b = screen(.LOCAL)
    stage.show(a, order: order, animated: true)
    #expect(stage.shown?.screen === a)
    stage.show(b, order: order, animated: true)
    #expect(stage.shown?.screen === b && a.isLeaving && !b.isLeaving)
    let ticket = stage.turn
    stage.move(ticket)
    stage.completed(ticket)
    stage.completed(ticket)
    #expect(stage.pages.count == 2)
    stage.completed(ticket)
    #expect(stage.pages.count == 1 && stage.shown?.screen === b && stage.shown?.base == true)
    stage.clear()
    #expect(stage.shown == nil && stage.pages.isEmpty)
  }

  @Test func aLibraryThatComesBackHalfWayHasTheBarAgain() throws {
    let stage = LibraryStage()
    let a = screen(.LOCAL), b = screen(.KAVITA)
    a.reportViewport(position: .init(index: 12, offset: 45), visible: [12], scrolling: false)
    stage.show(a, order: order, animated: true)
    let initial = try #require(stage.shown)
    stage.show(b, order: order, animated: true)
    let old = stage.turn
    stage.move(old)
    a.reportViewport(position: .init(), visible: [], scrolling: true)
    #expect(a.scrollPosition == .init(index: 12, offset: 45))
    stage.show(a, order: order, animated: true)
    #expect(stage.shown === initial && stage.shown?.screen === a)
    #expect(stage.pages.first === initial && stage.pages.count == 2)
    #expect(!a.isLeaving && b.isLeaving)
    stage.move(stage.turn)
    complete(stage, old)
    #expect(stage.pages.count == 2)
    #expect(initial.content == 1 && initial.ground == 1 && initial.side == 0)
    #expect(stage.pages.last?.paper == 0 && stage.pages.last?.ground == 0)
    complete(stage, stage.turn)
    #expect(stage.pages.count == 1 && stage.shown === initial)
  }

  @Test func threeSelectionsKeepPaintOrderAndCanReturnToTheFirst() throws {
    for back in [false, true] {
      let stage = LibraryStage()
      let a = screen(.LOCAL)
      stage.show(a, order: order, animated: false)
      stage.show(screen(.GRIMMORY), order: order, animated: true)
      stage.move(stage.turn)
      stage.show(screen(.KAVITA), order: order, animated: true)
      #expect(stage.shown?.side == -1)
      stage.move(stage.turn)
      #expect(stage.pages.map(\.source) == [.LOCAL, .GRIMMORY, .KAVITA])
      #expect(stage.pages.map(\.side) == [-1, 1, 0])
      #expect(stage.pages.map(\.ground) == [1, 0, 1])
      if back {
        stage.show(a, order: order, animated: true)
        stage.move(stage.turn)
        #expect(stage.pages.map(\.side) == [0, 1, 1])
        #expect(stage.pages.map(\.paper) == [1, 0, 0])
        #expect(stage.shown?.screen === a)
      }
      complete(stage, stage.turn)
      #expect(stage.pages.map(\.source) == [back ? .LOCAL : .KAVITA])
    }
  }

  @Test func reduceMotionKeepsBothPilesInPlace() {
    let stage = LibraryStage()
    stage.reduceMotion = true
    stage.show(screen(.LOCAL), order: order, animated: false)
    stage.show(screen(.KAVITA), order: order, animated: true)
    #expect(stage.pages.allSatisfy { $0.side == 0 && $0.reduced })
    #expect(stage.pages.last?.paper == 0)
    stage.move(stage.turn)
    #expect(stage.pages.allSatisfy { $0.side == 0 })
    #expect(stage.pages.first?.content == 0 && stage.pages.last?.paper == 1)
  }

  @Test func routeFreezesTheLeavingScreenAndReturnsToItsFold() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let book = ReadableItem(id: "a", sourceType: .LOCAL, libraryId: "l", title: "First", format: .EPUB)
      var ui = AppUiState(selectedSource: .LOCAL, sourceItems: [book], libraryBrowseContextKey: "a")
      ui.libraryShelvesState.pile = [.init(item: book, progress: nil, lastReadAtEpochMillis: 1)]
      route.update(ui)
      route.stage.finish()
      let a = try #require(route.home)
      let fold = try #require(a.input.foldPage)
      a.reportViewport(position: .init(index: 1), visible: [1], scrolling: false)
      let revision = a.revision
      var second = ui
      second.selectedSource = .GRIMMORY
      second.libraryBrowseContextKey = "b"
      route.update(second)
      #expect(route.home?.scrollPosition.index == 1)
      route.stage.move(route.stage.turn)
      second.sourceOrder.reverse()
      route.update(second)
      #expect(a.revision == revision && a.isLeaving)
      route.update(ui)
      #expect(route.home === a && a.input.foldPage === fold && !a.isLeaving)
      #expect(a.scrollPosition.index == 1)
    }
  }

  @Test func loadingOnPaperKeepsThePreviousFoldWhenBooksArrive() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let book = ReadableItem(id: "a", sourceType: .GRIMMORY, libraryId: "l", title: "Day", format: .EPUB)
      route.update(AppUiState(selectedSource: .GRIMMORY, sourceItems: [book]))
      route.stage.finish()
      let first = try #require(route.home)
      first.reportViewport(position: .init(index: 1), visible: [1], scrolling: false)
      var next = AppUiState(selectedSource: .LOCAL)
      route.update(next)
      let loading = try #require(route.home)
      #expect(loading.input.foldPage == nil)
      loading.reportViewport(position: .init(), visible: [0], scrolling: false)
      next.sourceItems = [book.copy { $0.sourceType = .LOCAL }]
      next.hydratedSources = [.LOCAL]
      route.update(next)
      #expect(route.home === loading && loading.input.foldPage != nil)
      #expect(loading.scrollPosition.index == 1)
    }
  }

  @Test func removalTabReaderAndSeriesEndTheChangeImmediately() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let a = AppUiState(selectedSource: .LOCAL)
      let b = AppUiState(selectedSource: .KAVITA)
      for event in ["removed", "tab", "reader", "series"] {
        route.update(a)
        route.stage.finish()
        route.update(b)
        let ticket = route.stage.turn
        route.stage.move(ticket)
        #expect(route.stage.pages.count == 2)
        var next = b
        switch event {
        case "removed": next.sourceOrder = [.KAVITA, .GRIMMORY]
        case "tab": next.topLevel = .Lists
        case "reader": next.activeReader = .EPUB
        default: next.selectedSeriesKeys[.KAVITA] = "one"
        }
        route.update(next)
        complete(route.stage, ticket)
        #expect(route.stage.pages.map(\.source) == [.KAVITA])
        if event == "series" {
          route.update(a)
          #expect(route.series == nil && route.stage.pages.map(\.source) == [.LOCAL])
        }
      }
    }
  }
}

#if os(macOS)
import AppKit
import SwiftUI
import YabaiUI

extension LibraryStageTests {
  @Test func oneStationaryBarOverTheActualPagesAtEveryOffset() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/library-stage")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for size in [CGSize(width: 390, height: 700), CGSize(width: 1000, height: 700)] {
      let stage = LibraryStage()
      for source in [SourceType.LOCAL, .GRIMMORY] {
        let item = ReadableItem(id: source.rawValue, sourceType: source, libraryId: "l",
                                title: "Orchard", format: .EPUB)
        let page = LibraryFoldPage()
        page.update(items: [item], progressByItemId: [:])
        page.measure(size: size, statusBar: 0, fontScale: 1)
        var input = LibraryScreenInput(source: source, browseContextKey: source.rawValue, items: [item])
        input.foldPage = page
        stage.show(LibraryScreenState(input: input), order: order, animated: true)
      }
      let old = try #require(stage.pages.first)
      let new = try #require(stage.shown)
      var baseline: Data?
      for step in 0...4 {
        old.side = -CGFloat(step) / 4
        new.side = 1 + old.side
        new.ground = Double(step) / 4
        new.paper = Double(step) / 4
        old.content = 1 - new.paper
        let view = LibraryStageView(stage: stage, slots: .init()) { state, pane in
          LibraryFoldTools(state: state, pane: pane, downloads: AnyView(Color.white.frame(width: 32, height: 32))) {
            Text(verbatim: state.input.source.rawValue)
          }.background(Color.black)
        }.frame(width: size.width, height: size.height).appTheme(DesignTokens.graphite)
        let image = try #require(ImageRenderer(content: view).cgImage)
        let name = "stage-\(image.width)-\(step)"
        let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        try png.write(to: folder.appendingPathComponent(name + ".png"))
        let data = try #require(image.dataProvider?.data) as Data
        let bar = Data(data.prefix(image.bytesPerRow * Int(libraryFoldBar)))
        if let baseline {
          let delta = zip(bar, baseline).map { abs(Int($0) - Int($1)) }
          let largest = delta.max() ?? 0
          let first = delta.firstIndex(of: largest) ?? 0
          let x = first % image.bytesPerRow / 4
          let y = first / image.bytesPerRow
          // The colour behind the glass is mixed again in every picture: one step of 255 is rounding, not movement.
          #expect(bar.count == baseline.count && largest <= 1, "\(name), max difference \(largest) at \(x),\(y)")
        } else {
          #expect(bar.contains { $0 > 0 && $0 < 255 })
          baseline = bar
        }
      }
    }
  }
}
#endif
