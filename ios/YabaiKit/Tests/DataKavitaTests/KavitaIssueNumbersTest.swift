import Foundation
import Testing
@testable import DataKavita

struct KavitaIssueNumbersTest {
  @Test func volumeWithoutChaptersGetsVolumeNumber() {
    #expect(kavitaIssueNumber(range: "-100000", number: "-100000", volumeName: "2") == "v2")
    #expect(kavitaIssueNumber(range: "-100000", number: nil, volumeName: "Volume 2") == "v2")
    #expect(kavitaIssueNumber(range: "-100000", number: "-100000", volumeName: "-100000") == nil)
    #expect(kavitaIssueNumber(range: " ", number: "12", volumeName: "2") == "12")
    #expect(kavitaIssueNumber(range: "1-3", number: "1", volumeName: nil) == "1-3")
  }

  @Test func kotlinIssueNumbers() throws {
    struct Fixture: Decodable { let numbers: [[String?]] }
    let url = try #require(Bundle.module.url(forResource: "KavitaIssueNumbers", withExtension: "json", subdirectory: "Fixtures"))
    let rows = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).numbers
    #expect(rows.count == 572)
    for row in rows {
      try #require(row.count == 4)
      #expect(kavitaIssueNumber(range: row[0], number: row[1], volumeName: row[2]) == row[3], "\(row)")
    }
  }
}
