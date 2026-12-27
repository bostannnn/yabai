import CoreModel
@testable import DataRepository
import FeatureReaderComics
import Foundation
import Testing
@testable import YabaiApp

@MainActor struct ArchiveStartupTests {
  @Test func observersStartWhileCleanupIsHeld() async throws {
    let box = Sandbox()
    let graph = try await YabaiAppGraph(configuration: box.config)
    let release = AsyncStream<Void>.makeStream()
    let entered = CurrentValueFlow(false)
    defer { release.continuation.finish(); graph.cancel() }
    let start = Task {
      try await graph.start { _ in
        entered.set(true)
        for await _ in release.stream {}
      }
    }
    try await eventually { entered.value }
    try await eventually(timeout: .seconds(5)) {
      graph.tags.sortings != nil && graph.lists.shelves != nil
        && graph.stores.remoteCatalog.isHydratedFlow.value
    }
    try await start.value
    release.continuation.finish()
    try await stop(graph)
  }

  @Test func archiveOperationsWaitForCleanup() async throws {
    let box = Sandbox()
    let cache = box.config.caches
    let codecs = defaultComicArchiveCodecs(cacheDirectory: cache)
    let gate = RarComicArchiveCodec.startupLock(cacheDirectory: cache)
    let graph = try await YabaiAppGraph(configuration: box.config)
    let release = AsyncStream<Void>.makeStream()
    let entered = CurrentValueFlow(false)
    defer { release.continuation.finish(); graph.cancel() }
    let start = Task {
      try await graph.start { _ in
        entered.set(true)
        for await _ in release.stream {}
      }
    }
    try await eventually { entered.value }
    let completed = CurrentValueFlow(0)
    // Even the first file check has to wait. Both operations return immediately on a missing file.
    let url = box.directory.appendingPathComponent("missing")
    let operations = codecs.flatMap { codec in
      [Task {
        _ = try await codec.listEntries(archiveURL: url)
        completed.update { $0 += 1 }
      }, Task {
        _ = try await codec.readEntryBytes(archiveURL: url, entryName: "1.png")
        completed.update { $0 += 1 }
      }]
    }
    try await eventually { gate.queuedWaiterCount + completed.value == operations.count }
    #expect(gate.queuedWaiterCount == 4)
    #expect(completed.value == 0)
    release.continuation.finish()
    try await start.value
    for operation in operations { try await operation.value }
    #expect(completed.value == 4)
    try await stop(graph)
  }
}
