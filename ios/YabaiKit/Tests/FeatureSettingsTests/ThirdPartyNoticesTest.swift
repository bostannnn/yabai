import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct ThirdPartyNoticesTest {
  @Test("components are the headings before the first rule, the license text follows")
  func test1() {
    let notices = parseThirdPartyNotices(
      """
      # Third-party notices

      ## Manrope (UI typeface)

      Bundled as a variable font. Licensed under the SIL Open Font License,
      Version 1.1; the full text follows.

      ## Material Symbols Rounded (UI icons)

      Converted from the Material icons (Apache License 2.0).

      ---

      SIL OPEN FONT LICENSE Version 1.1

      PREAMBLE The goals of the Open Font License.
      """)
    #expect(notices.components.map(\.name) == ["Manrope", "Material Symbols Rounded"])
    #expect(notices.components.map(\.about) == ["UI typeface", "UI icons"])
    #expect(notices.components[0].includesFullText)
    #expect(!notices.components[1].includesFullText)
    let paragraphs = notices.fullText.compactMap { block -> String? in
      if case .paragraph(let text) = block { return text }
      return nil
    }
    #expect(
      paragraphs == [
        "SIL OPEN FONT LICENSE Version 1.1", "PREAMBLE The goals of the Open Font License.",
      ])
  }
  @Test("a license page goes back to the list")
  func test2() {
    #expect(SettingsPage.license("Manrope").parent == .licenses)
    #expect(SettingsPage.theme.parent == nil)
    #expect(SettingsPage.fromKey(SettingsPage.license("Manrope").key) == .license("Manrope"))
  }
}
