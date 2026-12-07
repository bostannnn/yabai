import Foundation
import Testing
@testable import CoreModel

struct LibraryFilterPanelsFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryFilterPanels")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryFilterPanels", handlers: [
      "LibraryFilterPanel.group": { i in
        try ((i.value("panel", LibraryFilterPanel.self)).group).fixtureJSON
      },
      "availableLibraryFilterPanels": { i in
        try (availableLibraryFilterPanels(i.value("sourceType"))).fixtureJSON
      },
      "defaultVisibleLibraryFilterPanels": { i in
        try (defaultVisibleLibraryFilterPanels(i.value("sourceType"))).fixtureJSON
      },
      "resolveLibraryFilterPanels": { i in
        try (resolveLibraryFilterPanels(sourceType: i.value("sourceType"), preferredPanels: i.value("preferredPanels"))).fixtureJSON
      },
    ])
  }
}
