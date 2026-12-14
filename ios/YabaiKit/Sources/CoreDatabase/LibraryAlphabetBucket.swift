import CoreModel
import GRDB

extension LibraryAlphabetBucket: FetchableRecord {
  public init(row: Row) throws {
    self.init(
      firstChar: try row.decode(String?.self, forColumn: "firstChar"),
      count: try row.decode(Int.self, forColumn: "count"))
  }
}
