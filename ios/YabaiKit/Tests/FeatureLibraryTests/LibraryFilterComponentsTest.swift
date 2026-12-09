import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryFilterComponentsTest {
  @Test("searchable facet display values can preserve duplicate labels with stable value keys")
  func test1() throws {
    let titlesById = ["list-1": "Hellboy", "list-2": "Hellboy"]

    let displayValues = searchableFacetDisplayValues(
      values: ["list-1", "list-2"], selectedValues: [], valueKey: { id in id })

    libraryAssertEqual(["list-1", "list-2"], displayValues)
    libraryAssertEqual(["Hellboy", "Hellboy"], displayValues.map { titlesById[$0]! })
  }

  @Test("searchable facet display values still support label based dedupe") func test2() throws {
    let titlesById = ["list-1": "Hellboy", "list-2": "Hellboy"]

    let displayValues = searchableFacetDisplayValues(
      values: ["list-1", "list-2"], selectedValues: [],
      valueKey: { id in rootLower(titlesById[id]!) })

    libraryAssertEqual(["list-1"], displayValues)
  }

  @Test("searchable facet display values sort selected values by display label") func test3() throws
  {
    let titlesById = ["list-a": "Alpha", "list-b": "Beta", "list-z": "Zulu"]

    let displayValues = searchableFacetDisplayValues(
      values: ["list-b", "list-z"], selectedValues: ["list-a"], valueKey: { id in id },
      valueLabel: { titlesById[$0]! }, letterKey: { $0 })

    libraryAssertEqual(["list-a", "list-b", "list-z"], displayValues)
  }

  @Test("searchable facet display values sort by letter key before label") func test4() throws {
    let displayValues = searchableFacetDisplayValues(
      values: ["Alan Moore", "Brian Michael Bendis"], selectedValues: [],
      valueKey: { value in value.lowercased() }, letterKey: { $0.authorFacetKey() })

    libraryAssertEqual(["Brian Michael Bendis", "Alan Moore"], displayValues)
  }
}
