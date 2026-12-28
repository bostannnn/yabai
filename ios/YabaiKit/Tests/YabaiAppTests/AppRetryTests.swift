import AppCore
import CoreCommon
import CoreModel
import FeatureLibrary
import Foundation
import Testing
@testable import YabaiApp

private final class TagAnswers: LibraryTagChoiceStore {
  let attempts = CurrentValueFlow(0)
  let persistent: Bool
  init(persistent: Bool) { self.persistent = persistent }
  var sortings: ModelFlow<ModelOrderedMap<SourceType, LibraryTagSorting>> {
    ModelFlow { [self] in
      attempts.update { $0 += 1 }
      return AsyncThrowingStream { stream in
        if persistent || attempts.value == 1 { stream.finish(throwing: CocoaError(.fileReadUnknown)) }
        else { stream.yield([:]); stream.finish() }
      }
    }
  }
  func sort(source: SourceType, changes: [LibraryTagSortChange]) async throws {}
}

@MainActor struct AppRetryTests {
  @Test(arguments: [false, true])
  func failedLaunchRebuildsOnce(failDuringStart: Bool) async throws {
    let box = Sandbox()
    let bootstrap = AppBootstrap()
    var builds = 0
    var starts = 0
    @MainActor func attempt(_ retry: Bool) async {
      await bootstrap.load(retry: retry, build: {
        builds += 1
        if builds == 1 && !failDuringStart { throw CocoaError(.fileReadUnknown) }
        return try await YabaiAppGraph(configuration: box.config)
      }, start: { graph in
        starts += 1
        if builds == 1 { throw CocoaError(.fileReadUnknown) }
        try await graph.start()
      })
    }
    await attempt(false)
    #expect(bootstrap.failed && bootstrap.graph == nil)
    let other = Task { @MainActor in await attempt(true) }
    await attempt(true)
    await other.value
    #expect(builds == 2 && starts == (failDuringStart ? 2 : 1))
    #expect(bootstrap.ready && !bootstrap.failed)
    let graph = try #require(bootstrap.graph)
    try await stop(graph)
  }

  @Test func theFirstMomentHasTheThemeOfTheLastRun() async {
    let bootstrap = AppBootstrap(savedTheme: .sepiaReading)
    #expect(bootstrap.graph == nil && bootstrap.theme == .sepiaReading)
    await bootstrap.load(build: { throw CocoaError(.fileReadUnknown) })
    #expect(bootstrap.failed && bootstrap.theme == .sepiaReading)
  }

  @Test(arguments: [false, true])
  func tagWatchRetriesOnlyOnce(persistent: Bool) async throws {
    let answers = TagAnswers(persistent: persistent)
    let scope = TaskScope()
    defer { scope.cancel() }
    let tags = AppLibraryTagsViewModel(store: answers, scope: scope)
    try await YabaiAppGraph.observeTags(tags)
    #expect(answers.attempts.value == 2)
    #expect((tags.sortings == nil) == persistent)
  }
}
