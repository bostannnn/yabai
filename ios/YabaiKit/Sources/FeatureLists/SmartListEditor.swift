import CoreModel
import FeatureLibrary
import Foundation

public struct SmartListDraft: Hashable, Sendable, ModelCopying {
  public var listId: String?
  public var name: String
  public var onServer: SourceType?
  public var rules: ListRules
  public var order: UserListOrder
  public var limit: Int?
  public var filter: SmartListFilter?
  public init(
    listId: String? = nil, name: String = "", onServer: SourceType? = nil,
    rules: ListRules = ListRules(), order: UserListOrder = .DateAdded, limit: Int? = nil,
    filter: SmartListFilter? = nil
  ) {
    self.listId = listId
    self.name = name
    self.onServer = onServer
    self.rules = rules
    self.order = order
    self.limit = limit
    self.filter = filter
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.listId.map(textKey) == rhs.listId.map(textKey) && textKey(lhs.name) == textKey(rhs.name)
      && lhs.onServer == rhs.onServer && lhs.rules == rhs.rules && lhs.order == rhs.order
      && lhs.limit == rhs.limit && lhs.filter == rhs.filter
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.listId.map(textKey))
    hasher.combine(textKey(self.name))
    hasher.combine(self.onServer)
    hasher.combine(self.rules)
    hasher.combine(self.order)
    hasher.combine(self.limit)
    hasher.combine(self.filter)
  }
}

public struct RuleSlot: Hashable, Sendable, ModelCopying {
  public var group: Int?
  public var index: Int?
  public init(group: Int?, index: Int?) {
    self.group = group
    self.index = index
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.group == rhs.group && lhs.index == rhs.index
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.group)
    hasher.combine(self.index)
  }
}

extension SmartListDraft {
  public var isNew: Bool { listId == nil }
  public var savedRules: ListRules {
    rules.copy { $0.groups = $0.groups.filter { !$0.rules.isEmpty } }
  }
  public var canSave: Bool {
    !trimmed(name).isEmpty && !rules.isEmpty && rules.allRules.allSatisfy(\.isComplete)
      && (onServer == nil || rules.fitsMagicShelf)
  }
  public var spec: SmartListSpec {
    SmartListSpec(rules: savedRules, limit: onServer == nil ? limit : nil, filter: filter)
  }
}
extension UserList {
  public func toSmartDraft() -> SmartListDraft? {
    smart.map {
      SmartListDraft(
        listId: id, name: name, onServer: server?.sourceType, rules: $0.rules, order: order,
        limit: $0.limit, filter: $0.filter)
    }
  }
}
extension UserListOrder {
  public func sortLabel() -> String {
    switch self {
    case .Published: "Published, oldest first"
    case .DateAdded: "Date added, newest first"
    default: label
    }
  }
}
extension ListRules {
  public func withRule(slot: RuleSlot, rule: ListRule) -> ListRules {
    func put(_ rules: [ListRule]) -> [ListRule] {
      var out = rules
      if let i = slot.index, out.indices.contains(i) { out[i] = rule } else { out.append(rule) }
      return out
    }
    var result = self
    if let g = slot.group {
      result.groups = groups.enumerated().map { i, group in
        i == g ? group.copy { $0.rules = put($0.rules) } : group
      }
    } else {
      result.rules = put(rules)
    }
    return result
  }
}
// All SmartListEditorDefaults members in Kotlin are Dp sizes; they belong to the screen slice.
