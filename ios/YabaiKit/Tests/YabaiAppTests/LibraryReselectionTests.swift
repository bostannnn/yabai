@testable import AppCore
import AppGrimmory
import CoreModel
import DataRepository
import FeatureLibrary
import Foundation
import SwiftUI
import Synchronization
import Testing
@testable import YabaiApp
@testable import YabaiUI

/// Hold the real graph's progress response until after the selection has been forwarded.
private final class PendingBookPull: URLProtocol, @unchecked Sendable {
  static let pending = Mutex<PendingBookPull?>(nil)
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() { Self.pending.withLock { $0 = self } }
  override func stopLoading() { Self.pending.withLock { $0 = nil } }

  func succeed() throws {
    let url = try #require(request.url)
    #expect(url.path == "/api/v1/books/1")
    let response = try #require(HTTPURLResponse(
      url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"]))
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(#"{"id":1,"libraryId":4,"primaryFile":{"bookType":"EPUB"}}"#.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }
}

@MainActor struct LibraryReselectionTests {
  private func binding(_ frame: PhoneFrame, onSelect: @escaping () -> Void = {}) -> Binding<AppTab> {
    AppTabBar(
      selection: Binding(get: { frame.tab }, set: { onSelect(); frame.select($0) }),
      query: .constant(""), onLibraryReselected: frame.reselectLibrary,
      library: { EmptyView() }, lists: { EmptyView() }, journal: { EmptyView() },
      settings: { EmptyView() }, search: { _ in EmptyView() }).tabSelection
  }

  @Test func reselectInvalidatesPendingRemoteOpenBeforeSendingScroll() async throws {
    let box = Sandbox()
    try await KeychainGrimmoryCredentialStore(storage: box.storage).save(session: .init(
      displayName: "Grimmory", baseUrl: "https://g.invalid", username: "reader",
      accessToken: "fixture", refreshToken: "refresh"))
    var config = box.config
    config.configureSession = { $0.protocolClasses = [PendingBookPull.self] }
    let graph = try await YabaiAppGraph(configuration: config)
    defer { graph.cancel(); PendingBookPull.pending.withLock { $0 = nil } }
    let frame = PhoneFrame(graph: graph, start: SourceStartRoute(preferences: nil))
    let screen = try #require(frame.library.home)
    let before = screen.scrollCommand
    let book = ReadableItem(id: "grimmory:book:1", sourceType: .GRIMMORY,
      libraryId: "grimmory:library:4", remoteId: "1", title: "Pending book", format: .EPUB)
    var state = graph.owner.uiState
    state.items = [book]
    let pending = graph.services.reader.onItemSelected(
      item: book, updateState: { state = $0(state) }, scope: graph.ownerScope,
      refreshProgress: {}, onSyncFailures: { #expect($0.isEmpty) })
    let job = try #require(pending)
    try await eventually { PendingBookPull.pending.withLock { $0 != nil } }
    let pull = try #require(PendingBookPull.pending.withLock { $0 })
    #expect(frame.tab == .library && state.activeReader == nil)
    var calls = 0
    let tabs = binding(frame) {
      calls += 1
      #expect(screen.scrollCommand == before)
    }
    tabs.wrappedValue = .library
    try pull.succeed()
    try await job.value
    #expect(graph.stores.policy.isReachable(.GRIMMORY))
    #expect(state.activeReader == nil)
    #expect(calls == 1)
    let command = try #require(screen.scrollCommand)
    #expect(command != before && command.position == .init() && !command.animated)
    try await stop(graph)
  }

  @Test func reselectResetsPushedShelfOnlyAndSearchReturnKeepsOffset() async throws {
    try await withFrame { frame, _ in
      frame.start.finish()
      var ui = AppUiState(libraryBrowseContextKey: "home")
      ui.libraryShelvesState.continueReading = (1...30).map { index in
        .init(item: .init(id: "local:\(index)", sourceType: .LOCAL, libraryId: "local",
          title: "An Extraordinarily Long Comic Title For Testing \(index)", format: .CBZ),
          progress: .init(label: "Half", fraction: 0.5))
      }
      let route = frame.library
      route.update(ui)
      let home = try #require(route.home)
      let previous = home.scrollCommand
      let zone = route.shelves.zone
      #expect(frame.libraryMarqueesEnabled)
      let stripItem = try #require(zone.stripItems.first)
      zone.deleteImportedItem = stripItem
      #expect(!frame.libraryMarqueesEnabled)
      zone.deleteImportedItem = nil
      #expect(frame.libraryMarqueesEnabled)
      zone.seeAll()
      let browser = try #require(route.browser)
      browser.reportViewport(indices: [20, 21], offset: 1200, scrolling: false)
      let reset = browser.scrollReset
      let tabs = binding(frame)
      #expect(frame.libraryMarqueesEnabled && !frame.shelfSearchMarqueesEnabled)
      tabs.wrappedValue = .search
      #expect(!frame.libraryMarqueesEnabled && frame.shelfSearchMarqueesEnabled)
      frame.graph.owner.showDownloadsSheet()
      #expect(!frame.shelfSearchMarqueesEnabled)
      frame.graph.owner.hideDownloadsSheet()
      #expect(frame.shelfSearchMarqueesEnabled)
      tabs.wrappedValue = .library
      #expect(frame.libraryMarqueesEnabled && !frame.shelfSearchMarqueesEnabled)
      #expect(browser.scrollReset == reset && browser.viewState.scrolled)
      tabs.wrappedValue = .library
      #expect(route.browser === browser && browser.scrollReset == reset + 1)
      #expect(!browser.viewState.scrolled && browser.visibleIndices.isEmpty)
      #expect(home.scrollCommand == previous)
    }
  }
}
