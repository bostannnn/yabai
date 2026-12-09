import Testing

@testable import FeatureLibrary

struct LibraryProgressTest {
  @Test("percentages round as the readers do") func percentagesRoundAsTheReadersDo() throws {
    #expect(try ItemProgressSummary(label: "", fraction: 78 / 202).percentLabel == "39%")
    #expect(try ItemProgressSummary(label: "", fraction: 0).percentLabel == "0%")
    #expect(try ItemProgressSummary(label: "", fraction: 1).percentLabel == "100%")
  }
}
