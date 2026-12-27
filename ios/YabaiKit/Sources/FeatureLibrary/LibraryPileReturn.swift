import CoreModel

/// Remember only what switching the heading replaces. All other picks stay live.
public struct LibraryPileReturn: Codable, Hashable, Sendable {
  private struct Picks: Hashable, Sendable {
    let statuses: ModelOrderedSet<LibraryReadingStatus>
    let locations: ModelOrderedSet<LibraryFileLocation>
    let libraries: ModelStringSet

    init(_ filters: LibraryFilterState) {
      statuses = filters.readingStatuses
      locations = filters.fileLocations
      libraries = filters.libraries
    }
  }

  private var left: ModelOrderedMap<SourceType, Picks> = [:]

  public init() {}

  public mutating func opened(source: SourceType, from: LibraryFilterState) {
    left[source] = Picks(from)
  }

  public mutating func picked(source: SourceType, before: LibraryFilterState, now: LibraryFilterState) {
    let stays = now.libraryView(source) == .InProgress
      && (before.libraryView(source) == .InProgress || left[source] == Picks(before))
    if !stays { left[source] = nil }
  }

  public func before(source: SourceType, now: LibraryFilterState) -> LibraryFilterState? {
    guard let picks = left[source] else { return nil }
    return now.copy {
      $0.readingStatuses = picks.statuses
      $0.fileLocations = picks.locations
      $0.libraries = picks.libraries
    }
  }

  private struct Entry: Codable {
    let source: String
    let statuses: [String]
    let locations: [String]
    let libraries: [String]
  }

  public func encode(to encoder: Encoder) throws {
    try left.map { source, picks in
      Entry(source: source.rawValue, statuses: picks.statuses.map(\.rawValue),
            locations: picks.locations.map(\.rawValue), libraries: Array(picks.libraries))
    }.encode(to: encoder)
  }

  public init(from decoder: Decoder) throws {
    for entry in try [Entry](from: decoder) {
      guard let source = SourceType(rawValue: entry.source) else { continue }
      opened(source: source, from: .init(
        libraries: ModelStringSet(entry.libraries),
        fileLocations: ModelOrderedSet(entry.locations.compactMap(LibraryFileLocation.init(rawValue:))),
        readingStatuses: ModelOrderedSet(entry.statuses.compactMap(LibraryReadingStatus.init(rawValue:)))))
    }
  }
}
