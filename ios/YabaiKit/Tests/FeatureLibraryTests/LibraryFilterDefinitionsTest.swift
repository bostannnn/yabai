import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryFilterDefinitionsTest {
  @Test("grimmory defaults include series and metadata facets") func test1() throws {
    let panels = defaultVisibleLibraryFilterPanels(SourceType.GRIMMORY)

    #expect(panels.contains(LibraryFilterPanel.Author))
    #expect(panels.contains(LibraryFilterPanel.Series))
    #expect(panels.contains(LibraryFilterPanel.Publisher))
    #expect(panels.contains(LibraryFilterPanel.Language))
  }

  @Test("kavita defaults include metadata facets") func test2() throws {
    let panels = defaultVisibleLibraryFilterPanels(SourceType.KAVITA)

    #expect(panels.contains(LibraryFilterPanel.Series))
    #expect(panels.contains(LibraryFilterPanel.Publisher))
    #expect(panels.contains(LibraryFilterPanel.Genre))
    #expect(panels.contains(LibraryFilterPanel.Tag))
    #expect(panels.contains(LibraryFilterPanel.Language))
  }
}
