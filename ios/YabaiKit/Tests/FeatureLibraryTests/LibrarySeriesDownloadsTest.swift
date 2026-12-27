import CoreCommon
import CoreModel
import Testing
@testable import FeatureLibrary

@MainActor struct LibrarySeriesDownloadsTest {
  @Test func smallDownloadsNeverSayZero() {
    #expect(downloadSizeLabel(999_999) == "Under 1 MB")
    #expect(downloadSizeLabel(1_000_000) == "About 5 MB")
    #expect(downloadSizeLabel(7_499_999) == "About 5 MB")
    #expect(downloadSizeLabel(7_500_000) == "About 10 MB")
  }

  @Test func fiveThenTenDecimalMegabytes() {
    #expect(downloadSizeLabel(94_000_000) == "About 95 MB")
    #expect(downloadSizeLabel(99_000_000) == "About 100 MB")
    #expect(downloadSizeLabel(104_999_999) == "About 100 MB")
    #expect(downloadSizeLabel(105_000_000) == "About 110 MB")
    #expect(downloadSizeLabel(242_000_000) == "About 240 MB")
  }

  @Test func tenthsOfAGigabyte() {
    #expect(downloadSizeLabel(994_000_000) == "About 990 MB")
    #expect(downloadSizeLabel(995_000_000) == "About 1.0 GB")
    #expect(downloadSizeLabel(1_000_000_000) == "About 1.0 GB")
    #expect(downloadSizeLabel(1_160_000_000) == "About 1.2 GB")
    #expect(downloadSizeLabel(4_300_000_000) == "About 4.3 GB")
  }

  @Test func questionAndQueueLabels() {
    let one = SeriesDownloadBatch(items: stackIssues(1), active: false, kind: .Issues)
    #expect(one.question == "Download 1 issue?")
    #expect(SeriesDownloadBatch(items: stackIssues(3), active: false, kind: .Volumes).question == "Download 3 volumes?")
    #expect(SeriesDownloadBatch(items: stackIssues(2), active: false, kind: .Books).question == "Download 2 books?")
    #expect(SeriesDownloadBatch(items: stackIssues(14), active: false, kind: .Issues).question == "Download 14 issues?")
    #expect(SeriesDownloadBatch(items: stackIssues(14), active: true, kind: .Issues).label == "Downloading 14")
    #expect(SeriesDownloadBatch(items: [], active: false, kind: .Issues).label == "On this device")
  }

  @Test func unfilteredBatchAndQueueActions() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let issues = stackIssues(6)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "series", items: [issues[0]])
    input.searchQuery = "1"
    input.actionContext.progressByItemId = ["1": .init(label: "Read", fraction: 1)]
    input.actionContext.locallyAvailableItemIds = ["2"]
    input.actionContext.downloadingItemIds = ["3"]
    let visit = LibrarySeriesPageState(key: "series", screen: .init(input: input), scope: scope)
    let state = visit.downloads
    try await visit.update(issues: issues, input: input, unreadFirst: true).value
    #expect(!state.hasCommand)
    try await visit.update(issues: issues, input: input, unreadFirst: true, queued: ["4"]).value
    #expect(state.batch?.items.map(\.id) == ["5","6"])
    var opens = 0
    state.press(offline: true, sizeOf: nil) { opens += 1 }
    #expect(!state.confirming && opens == 0)
    state.press(offline: false, sizeOf: nil) { opens += 1 }
    #expect(state.confirming && state.sizeLine == nil)
    try await visit.update(issues: issues, input: input, unreadFirst: true, queued: ["4","5","6"]).value
    #expect(!state.confirming && state.batch?.label == "Downloading 4")
    state.press(offline: false, sizeOf: nil) { opens += 1 }
    #expect(opens == 1)
    state.press(offline: true, sizeOf: nil) { opens += 1 }
    #expect(opens == 2 && !state.confirming)
    input.actionContext.locallyAvailableItemIds = ModelStringSet(issues.map(\.id))
    try await visit.update(issues: issues, input: input, unreadFirst: true, queued: []).value
    state.press(offline: false, sizeOf: nil) { opens += 1 }
    #expect(state.batch?.label == "On this device" && !state.confirming && opens == 2)
  }

  @Test func dismissalCancelsTheQuestionAndLateRepliesCannotReplaceIt() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let state = LibrarySeriesDownloads(scope: scope)
    state.replace(.init(items: stackIssues(2), active: false, kind: .Issues))
    let (started, signal) = AsyncStream<Void>.makeStream()
    let task = try #require(state.ask { _ in
      signal.yield(())
      try await Task.sleep(for: .seconds(30))
      return 100
    })
    for await _ in started { break }
    #expect(state.sizeLine == "Asking Kavita how large they are")
    state.dismiss()
    do {
      try await task.value
      Issue.record("Dismissal should stop the server request")
    } catch is CancellationError {}
    #expect(!state.confirming && state.sizeLine == nil)
    try await state.ask { _ in 570_000_000 }?.value
    #expect(state.sizeLine == "About 570 MB")
    state.dismiss()
    try await state.ask { _ in nil }?.value
    #expect(state.confirming && state.sizeLine == nil)
  }

  @Test func confirmationDoesNotWaitAndAllowsRetryAfterTwoSeconds() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let state = LibrarySeriesDownloads(scope: scope)
    let items = stackIssues(2)
    state.replace(.init(items: items, active: false, kind: .Issues))
    let request = state.ask { _ in try await Task.sleep(for: .seconds(30)); return nil }
    var batches: [[ReadableItem]] = []
    let handoff = state.confirm(sleep: { millis in #expect(millis == 2_000) }) { batches.append($0) }
    state.ask(sizeOf: nil)
    state.confirm { batches.append($0) }
    #expect(request?.isCancelled == true && state.submitted && !state.confirming)
    #expect(batches == [items])
    try await handoff?.value
    state.ask(sizeOf: nil)
    #expect(state.confirming && !state.submitted)
  }
}
