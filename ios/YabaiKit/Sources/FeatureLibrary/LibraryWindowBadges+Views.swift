import CoreModel
import Observation

@MainActor @Observable public final class LibraryWindowBadgesState {
  public private(set) var value = LibraryWindowBadges()
  @ObservationIgnored private var pass = 0
  public init() {}
  public func resolve(
    items: [ReadableItem], needed: Bool,
    resolver: (@Sendable ([ReadableItem]) async throws -> LibraryWindowBadges)?
  ) async throws {
    pass += 1
    let ticket = pass
    guard let resolver else {
      value = LibraryWindowBadges()
      return
    }
    try await resolveLibraryWindowBadges(renderedItems: items, resolver: resolver, isNeeded: needed)
    { @Sendable [self] result in
      try Task.checkCancellation()
      await accept(result, ticket: ticket)
    }
  }
  private func accept(_ result: LibraryWindowBadges, ticket: Int) {
    if ticket == pass { value = result }
  }
}
