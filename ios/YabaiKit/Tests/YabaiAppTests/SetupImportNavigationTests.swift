import AppCore
import CoreModel
import FeatureSettings
import Foundation
import Testing
@testable import YabaiApp
@testable import YabaiUI

@MainActor struct SetupImportNavigationTests {
  @Test func firstLaunchStaysOpenUntilFilesActuallyImportsABook() async throws {
    try await withFrame { frame, directory in
      let suite = UUID().uuidString
      let preferences = try #require(UserDefaults(suiteName: suite))
      defer { preferences.removePersistentDomain(forName: suite) }
      let start = SourceStartRoute(preferences: preferences)
      let owner = frame.graph.owner
      start.resolve(owner.uiState)
      try await eventually {
        start.resolve(owner.uiState)
        return start.resolved
      }
      #expect(start.request == .init(mode: .firstLaunch))
      let bad = directory.appendingPathComponent("Broken.pdf")
      try Data("not a PDF".utf8).write(to: bad)
      start.picked(bad, owner: owner)
      #expect(start.importing)
      try await eventually { !start.importing }
      #expect(owner.toasts.current?.message.isError == true)
      #expect(start.request == .init(mode: .firstLaunch))
      #expect(!preferences.bool(forKey: "done"))
      let book = directory.appendingPathComponent("Good.pdf")
      try Data("%PDF-1.7".utf8).write(to: book)
      start.picked(book, owner: owner)
      try await eventually { !start.importing }
      #expect(start.request == nil && preferences.bool(forKey: "done"))
      #expect(owner.uiState.activeReader == .PDF && owner.uiState.selectedSource == .LOCAL)
    }
  }

  @Test func cancelAndRetryIgnoreTheOldCompletion() async throws {
    try await withFrame { frame, directory in
      let start = SourceStartRoute(preferences: nil, saved: "AddSource:")
      let owner = frame.graph.owner
      let first = directory.appendingPathComponent("First.pdf")
      let second = directory.appendingPathComponent("Second.pdf")
      try Data("%PDF-1.7".utf8).write(to: first)
      try Data("%PDF-1.7".utf8).write(to: second)
      start.picked(first, owner: owner)
      start.cancelImport()
      #expect(!start.importing && start.request == .init(mode: .addSource))
      start.picked(second, owner: owner)
      start.picked(first, owner: owner)
      try await eventually { !start.importing }
      #expect(start.request == nil && owner.uiState.activeReader == .PDF)
      // The first catalog snapshot, read before the import, can land after it and empty the list for a moment.
      try await eventually { owner.uiState.selectedItem?.title == "Second" }
      #expect(frame.graph.stores.documents.getImportedItems().count == 1)
    }
  }

  @Test func changingSetupDestinationsCancelsTheOldImport() async throws {
    try await withFrame { frame, directory in
      let start = SourceStartRoute(preferences: nil, saved: "AddSource:")
      let book = directory.appendingPathComponent("Wrong.pdf")
      try Data("%PDF-1.7".utf8).write(to: book)
      start.picked(book, owner: frame.graph.owner)
      start.request = .init(mode: .addSource, server: .KAVITA)
      #expect(!start.importing)
      #expect(start.request?.server == .KAVITA && !frame.graph.owner.uiState.isReading)
    }
  }
}
