import CoreModel
import FeatureLibrary
import Foundation
import Observation

public struct SmartListAnalysis: Sendable {
  public var counts: ModelOrderedMap<ListRule, Int>
  public var emptiedBy: ListsPair<ListRule, Int>?
  public init(counts: ModelOrderedMap<ListRule, Int>, emptiedBy: ListsPair<ListRule, Int>?) {
    self.counts = counts
    self.emptiedBy = emptiedBy
  }
}
public typealias SmartListAnalysisWorker =
  @Sendable (ListRules, [ReadableItem], ListRuleContext) async throws -> SmartListAnalysis
@concurrent public func analyzeSmartListRules(
  _ rules: ListRules, _ pool: [ReadableItem], _ context: ListRuleContext
) async throws -> SmartListAnalysis {
  try await analyzeSmartListPass(rules, pool, context, previousEmptied: nil, needsEmptied: true)
}
@concurrent private func analyzeSmartListPass(
  _ rules: ListRules, _ pool: [ReadableItem], _ context: ListRuleContext,
  previousEmptied: ListsPair<ListRule, Int>?, needsEmptied: Bool
) async throws -> SmartListAnalysis {
  try Task.checkCancellation()
  let counts = smartListRuleCounts(rules, pool, context)
  try Task.checkCancellation()
  let saved = rules.copy { $0.groups.removeAll { $0.rules.isEmpty } }
  let emptied = needsEmptied ? smartListEmptiedBy(saved, pool, context) : previousEmptied
  try Task.checkCancellation()
  return SmartListAnalysis(counts: counts, emptiedBy: emptied)
}
@MainActor @Observable public final class SmartListEditorState {
  public private(set) var draft: SmartListDraft
  public private(set) var pool: [ReadableItem] = []
  public private(set) var context: ListRuleContext
  public private(set) var matches: [UserListEntry] = []
  public private(set) var matchItems: [ReadableItem] = []
  public private(set) var ruleCounts = ModelOrderedMap<ListRule, Int>()
  public private(set) var emptiedBy: ListsPair<ListRule, Int>?
  public private(set) var matchesRevision = 0
  public private(set) var analysisRevision = 0
  public private(set) var completedAnalysisRevision: Int?
  public private(set) var slot: RuleSlot?
  public private(set) var pickedField: ListRuleField?
  public private(set) var ruleSheet: ListRuleValueState?
  public var confirmDelete = false
  public private(set) var nameFocus = false
  public let servers: [SourceType]
  public let canDelete: Bool
  public private(set) var shelfNames: [String]
  @ObservationIgnored public var onDraftChange: (SmartListDraft) -> Void
  @ObservationIgnored private var items: [ReadableItem]
  @ObservationIgnored private var progress: ModelStringMap<ItemProgressSummary>
  @ObservationIgnored private var onDevice: ModelStringSet
  @ObservationIgnored private let now: () -> Int64
  @ObservationIgnored private let worker: SmartListAnalysisWorker?
  @ObservationIgnored public var tagKindOf: (String) -> LibraryTagKind
  @ObservationIgnored private var matchKey: MatchKey?
  @ObservationIgnored private var analysisKey: AnalysisKey?
  @ObservationIgnored private var completedEmptiedKey: AnalysisKey?
  @ObservationIgnored private var contextRevision = 0
  private struct MatchKey: Equatable {
    let rules: ListRules
    let order: UserListOrder
    let limit: Int?
    let pool: [ReadableItem]
    let context: Int
  }
  private struct AnalysisKey: Equatable {
    let rules: ListRules
    let pool: [ReadableItem]
    let context: Int
  }
  public struct Snapshot: Codable, Sendable {
    public var listId: String?
    public var name: String
    public var onServer: String?
    public var rules: String
    public var order: String
    public var limit: Int?
    public var filter: String?
  }
  public init(
    draft: SmartListDraft, items: [ReadableItem],
    progressByItemId: ModelStringMap<ItemProgressSummary>, onDevice: ModelStringSet,
    servers: [SourceType], canDelete: Bool, shelfNames: [String] = [],
    now: @escaping () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) },
    worker: SmartListAnalysisWorker? = nil,
    tagKindOf: @escaping (String) -> LibraryTagKind = { _ in .THEME },
    onDraftChange: @escaping (SmartListDraft) -> Void
  ) throws {
    self.draft = draft
    self.items = items
    progress = progressByItemId
    self.onDevice = onDevice
    self.servers = servers
    self.canDelete = canDelete
    self.shelfNames = shelfNames
    self.now = now
    self.worker = worker
    self.tagKindOf = tagKindOf
    self.onDraftChange = onDraftChange
    context = listRuleContext(progressByItemId, onDevice, nowEpochMillis: now())
    pool = smartListPool(items, sourceType: draft.onServer)
    try derive()
  }
  public var canSave: Bool { draft.canSave }
  public var noun: String { draft.onServer == nil ? "smart list" : "magic shelf" }
  public var canChoosePlace: Bool { draft.isNew && !servers.isEmpty }
  public var pickerOpen: Bool { slot != nil && ruleSheet == nil }
  public var valuesOpen: Bool { ruleSheet != nil }
  public func save() -> Snapshot {
    Snapshot(
      listId: draft.listId, name: draft.name, onServer: draft.onServer?.rawValue,
      rules: draft.rules.encode(), order: draft.order.rawValue, limit: draft.limit,
      filter: draft.filter?.encode())
  }
  public static func restoreDraft(_ saved: Snapshot) throws -> SmartListDraft {
    SmartListDraft(
      listId: saved.listId, name: saved.name,
      onServer: saved.onServer.flatMap(SourceType.init(rawValue:)),
      rules: try decodeListRules(saved.rules) ?? ListRules(),
      order: UserListOrder(rawValue: saved.order) ?? .DateAdded,
      limit: saved.limit, filter: try decodeSmartListFilter(saved.filter))
  }
  public func update(
    draft: SmartListDraft, items: [ReadableItem],
    progressByItemId: ModelStringMap<ItemProgressSummary>, onDevice: ModelStringSet,
    shelfNames: [String]
  ) throws {
    let sheetChanged =
      self.items != items || self.draft.onServer != draft.onServer || progress != progressByItemId
      || self.onDevice != onDevice || self.shelfNames.map(textKey) != shelfNames.map(textKey)
    if self.items != items || self.draft.onServer != draft.onServer {
      pool = smartListPool(items, sourceType: draft.onServer)
    }
    if progress != progressByItemId || self.onDevice != onDevice {
      context = listRuleContext(progressByItemId, onDevice, nowEpochMillis: now())
      contextRevision += 1
    }
    self.draft = draft
    self.items = items
    progress = progressByItemId
    self.onDevice = onDevice
    self.shelfNames = shelfNames
    if sheetChanged { ruleSheet?.update(pool: pool, context: context, shelfNames: shelfNames) }
    try derive()
  }
  public func change(_ update: (inout SmartListDraft) -> Void) throws {
    let source = draft.onServer
    update(&draft)
    if source != draft.onServer { pool = smartListPool(items, sourceType: draft.onServer) }
    try derive()
    onDraftChange(draft)
  }
  public func setRules(_ update: (inout ListRules) -> Void) throws {
    try change {
      update(&$0.rules)
      $0.filter = nil
    }
  }
  public func removeGroup(_ group: Int) throws {
    guard draft.rules.groups.indices.contains(group) else { return }
    try setRules { $0.groups.remove(at: group) }
  }
  public func removeRule(_ slot: RuleSlot) throws {
    guard let index = slot.index else { return }
    if let group = slot.group {
      guard draft.rules.groups.indices.contains(group),
        draft.rules.groups[group].rules.indices.contains(index)
      else { return }
      try setRules { $0.groups[group].rules.remove(at: index) }
    } else {
      guard draft.rules.rules.indices.contains(index) else { return }
      try setRules { $0.rules.remove(at: index) }
    }
  }
  public func setMatchAll(_ all: Bool, group: Int?) throws {
    if let group {
      guard draft.rules.groups.indices.contains(group) else { return }
      try setRules { $0.groups[group].matchAll = all }
    } else {
      try setRules { $0.matchAll = all }
    }
  }
  public func keep(on server: SourceType?) throws {
    guard canChoosePlace else { return }
    try change { $0.onServer = server }
  }
  public func addGroup() throws {
    let index = draft.rules.groups.count
    try setRules { $0.groups.append(ListRuleGroup(matchAll: false)) }
    edit(RuleSlot(group: index, index: nil))
  }
  public func setNameFocus(_ focused: Bool) { nameFocus = focused }
  public func edit(_ slot: RuleSlot) {
    self.slot = slot
    nameFocus = false
    pickedField = nil
    if let rule = existingRule(slot) {
      openValues(rule.field, initial: rule)
    } else {
      ruleSheet = nil
    }
  }
  private func existingRule(_ slot: RuleSlot) -> ListRule? {
    guard let index = slot.index else { return nil }
    let rules: [ListRule]
    if let group = slot.group {
      guard draft.rules.groups.indices.contains(group) else { return nil }
      rules = draft.rules.groups[group].rules
    } else {
      rules = draft.rules.rules
    }
    return rules.indices.contains(index) ? rules[index] : nil
  }
  public func pick(_ field: ListRuleField) {
    guard !(draft.onServer != nil && field.onDeviceOnly) else { return }
    pickedField = field
    openValues(field, initial: nil)
  }
  private func openValues(_ field: ListRuleField, initial: ListRule?) {
    ruleSheet = ListRuleValueState(
      field: field, initial: initial, pool: pool, context: context, shelfNames: shelfNames,
      tagKindOf: tagKindOf)
  }
  public func backFromValues() {
    if slot?.index == nil {
      pickedField = nil
      ruleSheet = nil
    }
  }
  public func saveRule() throws {
    guard let slot, let sheet = ruleSheet, sheet.rule.isComplete else { return }
    try setRules { $0 = $0.withRule(slot: slot, rule: sheet.rule.cleaned()) }
    self.slot = nil
    pickedField = nil
    ruleSheet = nil
  }
  public func closeRule() throws {
    let old = slot
    slot = nil
    pickedField = nil
    ruleSheet = nil
    if let old, old.index == nil, let group = old.group, draft.rules.groups.indices.contains(group),
      draft.rules.groups[group].rules.isEmpty
    {
      try setRules { $0.groups.remove(at: group) }
    }
  }
  /// Called only from the view's task(id: analysisRevision). Old/cancelled passes cannot publish.
  public func evaluateRules() async throws {
    let revision = analysisRevision
    if completedAnalysisRevision == revision { return }
    let savedKey = AnalysisKey(rules: draft.savedRules, pool: pool, context: contextRevision)
    let result: SmartListAnalysis
    if let worker { result = try await worker(draft.rules, pool, context) }
    else {
      result = try await analyzeSmartListPass(draft.rules, pool, context, previousEmptied: emptiedBy,
        needsEmptied: savedKey != completedEmptiedKey)
    }
    try Task.checkCancellation()
    guard revision == analysisRevision else { return }
    ruleCounts = result.counts
    emptiedBy = result.emptiedBy
    completedAnalysisRevision = revision
    completedEmptiedKey = savedKey
  }
  private func derive() throws {
    let mk = MatchKey(
      rules: draft.rules, order: draft.order, limit: draft.limit, pool: pool,
      context: contextRevision)
    if mk != matchKey {
      matches = try smartListEntries(
        draft.savedRules, pool, context, draft.order, draft.onServer == nil ? draft.limit : nil)
      let byId = ModelStringMap(pool.map { ($0.id, $0) })
      matchItems = matches.prefix(MatchStripCount).map { byId[$0.itemId] ?? $0.asReadableItem() }
      matchKey = mk
      matchesRevision += 1
    }
    let ak = AnalysisKey(rules: draft.rules, pool: pool, context: contextRevision)
    if ak != analysisKey {
      analysisKey = ak
      analysisRevision += 1
    }
  }
}
