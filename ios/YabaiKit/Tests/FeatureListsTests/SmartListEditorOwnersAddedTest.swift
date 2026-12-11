import CoreModel
import FeatureLibrary
import Foundation
import Synchronization
import Testing

@testable import FeatureLists

@MainActor struct SmartListEditorOwnersAddedTest {
  func owner(worker: SmartListAnalysisWorker? = nil) throws
    -> SmartListEditorState
  {
    try .init(
      draft: .init(name: "Comics"),
      items: [listBook("a"), listBook("b", source: .GRIMMORY, format: .EPUB)],
      progressByItemId: [:], onDevice: [], servers: [.GRIMMORY], canDelete: true, worker: worker,
      onDraftChange: { _ in })
  }
  @Test func addedRulesThroughPickerAndValues() throws {
    let state = try owner()
    #expect(!state.canSave)
    state.edit(.init(group: nil, index: nil))
    #expect(state.pickerOpen)
    state.pick(.Format)
    #expect(state.valuesOpen)
    let sheet = try #require(state.ruleSheet)
    sheet.toggle("CBZ")
    #expect(sheet.matching == 1)
    try state.saveRule()
    #expect(state.slot == nil && state.canSave)
    #expect(state.matches.map(\.itemId) == ["a"])
    state.edit(.init(group: nil, index: 0))
    let edit = try #require(state.ruleSheet)
    edit.toggle("CBZ")
    edit.toggle("EPUB")
    try state.saveRule()
    #expect(state.matches.map(\.itemId) == ["b"])
    try state.addGroup()
    #expect(state.draft.rules.groups.count == 1)
    try state.closeRule()
    #expect(state.draft.rules.groups.isEmpty)
    let saved = try JSONDecoder().decode(
      SmartListEditorState.Snapshot.self, from: JSONEncoder().encode(state.save()))
    #expect(try SmartListEditorState.restoreDraft(saved) == state.draft)
  }
  @Test func addedMatchesAndCountsOnlyChangeWithTheirKeys() async throws {
    let state = try owner()
    let matches = state.matchesRevision
    let analysis = state.analysisRevision
    try state.change { $0.name = "Renamed" }
    #expect(state.matchesRevision == matches && state.analysisRevision == analysis)
    try state.change { $0.order = .Title }
    #expect(state.matchesRevision == matches + 1 && state.analysisRevision == analysis)
    try state.setRules { $0.rules = [newRule(.Downloaded)] }
    #expect(state.analysisRevision == analysis + 1)
    try await state.evaluateRules()
    #expect(state.completedAnalysisRevision == state.analysisRevision)
    #expect(state.ruleCounts.count == 1)
  }
  @Test func addedCancelledCountsDoNotPublishAndNewPassRuns() async throws {
    let calls = Mutex(0)
    let state = try owner(worker: { rules, pool, context in
      let call = calls.withLock {
        $0 += 1
        return $0
      }
      if call == 1 { try await Task.sleep(for: .seconds(60)) }
      return try await analyzeSmartListRules(rules, pool, context)
    })
    let first = Task { try await state.evaluateRules() }
    while calls.withLock({ $0 }) == 0 { await Task.yield() }
    try state.setRules { $0.rules = [newRule(.Downloaded)] }
    first.cancel()
    do {
      try await first.value
      Issue.record("Cancelled pass returned")
    } catch is CancellationError {} catch { throw error }
    #expect(state.completedAnalysisRevision == nil)
    try await state.evaluateRules()
    #expect(calls.withLock { $0 } == 2)
    #expect(state.completedAnalysisRevision == state.analysisRevision)
  }
  @Test func addedKeepItChoicesAndDeviceRules() throws {
    let state = try owner()
    #expect(state.canChoosePlace)
    try state.keep(on: .GRIMMORY)
    #expect(state.pool.map(\.id) == ["b"])
    state.edit(.init(group: nil, index: nil))
    state.pick(.Downloaded)
    #expect(state.ruleSheet == nil)
    state.pick(.Format)
    #expect(state.ruleSheet != nil)
    try state.closeRule()
    try state.keep(on: nil)
    #expect(state.pool.count == 2)
    let existing = try SmartListEditorState(
      draft: .init(listId: "saved", name: "Saved"), items: [], progressByItemId: [:], onDevice: [],
      servers: [.GRIMMORY], canDelete: true, onDraftChange: { _ in })
    try existing.keep(on: .GRIMMORY)
    #expect(existing.draft.onServer == nil)
  }
  @Test func addedValueSearchNumberAndChangedPool() throws {
    let state = try owner()
    state.edit(.init(group: nil, index: nil))
    state.pick(.Format)
    let sheet = try #require(state.ruleSheet)
    sheet.toggle("CBZ")
    sheet.setQuery("epub")
    #expect(sheet.sections.flatMap(\.values).map(\.value) == ["EPUB"])
    try state.update(
      draft: state.draft, items: [listBook("a"), listBook("c")], progressByItemId: [:],
      onDevice: [], shelfNames: [])
    #expect(sheet.matching == 2)
    let number = ListRuleValueState(
      field: .Pages, initial: nil, pool: [], context: state.context, shelfNames: [])
    number.number("12x345678", high: true)
    #expect(number.rule.high == 123456)
  }
}
