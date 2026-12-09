import Foundation
import Testing
@testable import CoreModel

struct LibraryTagSortingFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryTagSorting")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryTagSorting", handlers: [
      "libraryTagKey": { i in
        try (libraryTagKey(i.value("name"))).fixtureJSON
      },
      "LibraryTagSorting.kindOf": { i in
        try ((i.value("sorting", LibraryTagSorting.self)).kindOf(i.value("name"))).fixtureJSON
      },
      "LibraryTagSorting.regionOfTag": { i in
        try ((i.value("sorting", LibraryTagSorting.self)).regionOfTag(i.value("name"))).fixtureJSON
      },
      "LibraryTagSorting.regionOfLocation": { i in
        try ((i.value("sorting", LibraryTagSorting.self)).regionOfLocation(i.value("name"))).fixtureJSON
      },
      "LibraryTagSorting.choiceOf": { i in
        try ((i.value("sorting", LibraryTagSorting.self)).choiceOf(i.value("field"), i.value("name"))).fixtureJSON
      },
      "LibraryTagSorting.with": { i in
        try ((i.value("sorting", LibraryTagSorting.self)).with(i.value("changes"))).fixtureJSON
      },
      "LibraryTagSorting.hasPlacesOrTimes": { i in
        try ((i.value("sorting", LibraryTagSorting.self)).hasPlacesOrTimes).fixtureJSON
      },
      "LibraryTagEntry.isNew": { i in
        try ((i.value("entry", LibraryTagEntry.self)).isNew).fixtureJSON
      },
      "LibraryTagEntry.shownAs": { i in
        try ((i.value("entry", LibraryTagEntry.self)).shownAs).fixtureJSON
      },
      "LibraryTagEntry.proposed": { i in
        try ((i.value("entry", LibraryTagEntry.self)).proposed).fixtureJSON
      },
      "LibraryTagEntry.acceptChange": { i in
        try ((i.value("entry", LibraryTagEntry.self)).acceptChange()).fixtureJSON
      },
      "libraryTagEntries": { i in
        try (libraryTagEntries(i.value("items"), i.value("sorting"))).fixtureJSON
      },
    ])
  }
}
