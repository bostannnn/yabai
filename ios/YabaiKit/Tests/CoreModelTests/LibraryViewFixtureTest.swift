import Testing
@testable import CoreModel

extension LibraryView: FixtureValue {
  init(fixture: FixtureJSON) throws {
    switch try fixture.value("type", String.self) {
    case "All": self = .All
    case "InProgress": self = .InProgress
    case "NotStarted": self = .NotStarted
    case "OnThisDevice": self = .OnThisDevice
    case "Library": self = .Library(try fixture.value("id"))
    default: throw FixtureFailure("Unknown LibraryView: \(fixture)")
    }
  }
  var fixtureJSON: FixtureJSON {
    switch self {
    case .All: .record("All", [])
    case .InProgress: .record("InProgress", [])
    case .NotStarted: .record("NotStarted", [])
    case .OnThisDevice: .record("OnThisDevice", [])
    case .Library(let id): .record("Library", [("id", id.fixtureJSON)])
    }
  }
}

struct LibraryViewFixtureTest {
  @Test func kotlinFixtures() throws {
    try runFixtures("LibraryView", handlers: [
      "LibraryView.filterPanel": { try $0.value("view", LibraryView.self).filterPanel.fixtureJSON },
      "libraryViews": { try libraryViews($0.value("source"), libraryIds: $0.value("libraryIds")).fixtureJSON },
      "LibraryFilterState.libraryView": {
        try $0.value("filters", LibraryFilterState.self).libraryView($0.value("source")).fixtureJSON
      },
      "LibraryFilterState.withView": {
        try $0.value("filters", LibraryFilterState.self).withView($0.value("view"), source: $0.value("source")).fixtureJSON
      },
      "countLibraryViews": { i in
        let statuses = try i.value("readingStatusById", ModelStringMap<LibraryReadingStatus?>.self)
        return try countLibraryViews(items: i.value("items"), downloadedRemoteItemIds: i.value("downloadedRemoteItemIds"),
                                     readingStatusProvider: { statuses[$0.id] ?? nil }).fixtureJSON
      }
    ])
  }
}
