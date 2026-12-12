import CoreModel
import FeatureLibrary

public func newListServers(
  _ sources: ModelOrderedSet<SourceType>, _ sourceOrder: [SourceType] = SourceType.allCases
) -> [NewListServer] {
  sources.inRailOrder(sourceOrder).compactMap { source in
    switch source.profile.newListKind {
    case .ReadingList: .readingList(source)
    case .Shelf: .shelf(source)
    case nil: nil
    }
  }
}

public func magicShelfServers(
  _ connected: ModelOrderedSet<SourceType>, sourceOrder: [SourceType],
  keepsRuledLists: (SourceType) -> Bool
) -> [SourceType] {
  connected.inRailOrder(sourceOrder).filter {
    $0.profile.capabilities.contains(.SMART_SHELVES) && keepsRuledLists($0)
  }
}

public func smartShelfNames(_ shelves: [ServerShelf], connected: ModelOrderedSet<SourceType>) -> [String] {
  shelves.filter {
    $0.sourceType.profile.capabilities.contains(.SERVER_SHELVES)
      && $0.kind == .ServerShelf && connected.contains($0.sourceType)
  }.map(\.remote.name)
}

public struct SaveFiltersChoice: Sendable {
  public let spec: SmartListSpec
  public let servers: [NewListServer]
  private let shelfRules: ListRules

  public init(spec: SmartListSpec, source: SourceType, keepsRuledLists: (SourceType) -> Bool) {
    self.spec = spec
    shelfRules = spec.rules.forMagicShelf()
    if source.profile.capabilities.contains(.SMART_SHELVES) && keepsRuledLists(source)
      && shelfRules.fitsMagicShelf
    {
      let name = source.displayName()
      servers = [NewListServer(
        sourceType: source, description: "A magic shelf, also in \(name)'s web app. \(name) books only.")]
    } else {
      servers = []
    }
  }

  public func saved(on server: NewListServer?) -> SmartListSpec {
    server == nil ? spec : SmartListSpec(rules: shelfRules)
  }
}

public struct AddToListChoices: Sendable {
  public let server: SourceType?
  public let wantToReadNote: String?
  public let subtitle: String
  public var servers: [NewListServer] { newListServers(server.map { [$0] } ?? []) }

  public init(items: [ReadableItem], connected: ModelOrderedSet<SourceType>) {
    server = (items.first?.sourceType).flatMap { source in
      connected.contains(source) && source.profile.newListKind != nil
        && items.allSatisfy { $0.sourceType == source && !$0.isSeriesContainer() } ? source : nil
    }
    wantToReadNote = items.first {
      connected.contains($0.sourceType) && $0.sourceType.profile.capabilities.contains(.WANT_TO_READ)
    }.map { "Also on \($0.sourceType.displayName())'s Want to read" }
    let goesIn: String
    if items.count == 1, let item = items.first { goesIn = "\(item.libraryBookTitle()) goes into it" }
    else { goesIn = "\(items.count) books go into it" }
    subtitle = server == nil ? "\(goesIn), in your order." : "\(goesIn)."
  }

  public func lists(_ shelves: [ServerShelf], itemsById: ModelStringMap<ReadableItem>) throws -> [UserList] {
    try shelves.filter {
      $0.sourceType == server && ($0.kind == .ServerShelf || $0.kind == .ServerReadingList)
    }.map { try $0.toUserList(itemsById) }
  }
}

/// Retain per presentation. A changed source list does not reset a remembered choice.
public struct SmartListSourceChoice: Sendable, Hashable {
  public var picked: SourceType?
  public var canContinue: Bool { picked != nil }
  public init(sources: [SourceType], restored: SourceType? = nil) {
    picked = restored ?? sources.first
  }
  public func next(_ onPick: (SourceType) -> Void) {
    if let picked { onPick(picked) }
  }
}
