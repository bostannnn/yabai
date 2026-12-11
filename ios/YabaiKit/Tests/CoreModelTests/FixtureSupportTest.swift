import Foundation
import Testing
@testable import CoreModel

struct FixtureSupportTest {
  @Test func removedSourceNamesAreUnknownWithoutTrapping() throws {
    #expect(SourceType(rawValue: "STUMP") == nil)
    #expect(remoteItemSourceType("stump:item:1:2") == nil)
    let encoded = try FixtureJSON.parse(Data(#"{"type":"SourceType","name":"STUMP"}"#.utf8))
    #expect(throws: (any Error).self) { try SourceType(fixture: encoded) }
  }

  // Infrastructure data only: these are not oracle cases or generated fixture files.
  @Test func orderedJSONPreservesKeysAndLiteralStrings() throws {
    let object = FixtureJSON.object([
      ("z", .number("9223372036854775807")), ("a", .null),
      ("é", .string("\"line\n\t\\\u{1}")), ("e\u{301}", .bool(true)),
    ])
    let decoded = try FixtureJSON.parse(Data(object.description.utf8))
    #expect(try decoded.fields.map { textKey($0.0) } == object.fields.map { textKey($0.0) })
    #expect(decoded == object)
    #expect(try decoded.value("z", Int64.self) == Int64.max)
    #expect(FixtureJSON.string("é") != .string("e\u{301}"))
    #expect(FixtureJSON.number("1.0") == .number("1"))
    #expect(FixtureJSON.number("9223372036854775807") != .number("9223372036854775806"))
    #expect(throws: (any Error).self) { try FixtureJSON.parse(Data("{\"x\":1,\"x\":2}".utf8)) }
    #expect(throws: (any Error).self) { try FixtureJSON.parse(Data("[1,]".utf8)) }
    #expect(throws: (any Error).self) { try FixtureJSON.parse(Data("true false".utf8)) }
  }

  @Test func taggedAdaptersKeepNullsAndOrderedMaps() throws {
    let metadata = BookMetadata(author: nil, authors: ["Second", "First"])
    let item = ReadableItem(id: "book", sourceType: .LOCAL, libraryId: "l", title: "Title",
      format: .EPUB, addedAtEpochMillis: Int64.max, bookMetadata: metadata)
    let encoded = item.fixtureJSON
    #expect(try encoded.field("remoteId") == .null)
    #expect(try ReadableItem(fixture: encoded).fixtureJSON == encoded)
    #expect(try encoded.fields.map(\.0) == ["type"] + encoded.fields.dropFirst().map(\.0).sorted())
    let map = ModelStringMap<Int?>([("z", 2), ("a", nil), ("é", 3), ("e\u{301}", 4)])
    let decoded = try ModelStringMap<Int?>(fixture: map.fixtureJSON)
    #expect(decoded.keys.map(textKey) == map.keys.map(textKey))
    #expect(decoded.fixtureJSON == map.fixtureJSON)
    #expect(ModelStringMap<Int>([("z", 2), ("a", 1)]).fixtureJSON
      != ModelStringMap<Int>([("a", 1), ("z", 2)]).fixtureJSON)
    let range = 8..<14
    #expect(try range.fixtureJSON.value("last", Int.self) == 13)
    #expect(try Range<Int>(fixture: range.fixtureJSON) == range)
    #expect(throws: (any Error).self) { try SourceType(fixture: FormatType.CBZ.fixtureJSON) }
    #expect(throws: (any Error).self) { try ReadableItem(fixture: metadata.fixtureJSON) }
    let snapshot = JournalSnapshot(entries: [item.toJournalEntry(
      rating: nil, reviewText: "", reviewedAtEpochMillis: nil, updatedAtEpochMillis: 0)])
    #expect(try JournalSnapshot(fixture: snapshot.fixtureJSON).fixtureJSON == snapshot.fixtureJSON)
    #expect(try snapshot.fixtureJSON.fields.map(\.0) == ["type", "entries", "events", "itemSummaries", "monthStats", "sessions", "yearStats"])
  }

  @Test func unknownFunctionsFailEvenForCanonicallyEquivalentSpelling() throws {
    let handlers: [String: FixtureHandler] = ["knownKey": { $0 }]
    let handler = try fixtureHandler("knownKey", in: handlers)
    #expect(try handler(.null) == .null)
    #expect(throws: FixtureFailure.self) { try fixtureHandler("unknown", in: handlers) }
    #expect(throws: FixtureFailure.self) { try fixtureHandler("knownKey", in: handlers) }
  }

  @Test func isolatedTimeZoneWorker() throws {
    if let zone = ProcessInfo.processInfo.environment[fixtureZoneEnvironmentKey] {
      #expect(TimeZone.current == TimeZone(identifier: zone))
      print("YABAI_FIXTURE_WORKER_COMPLETED: \(zone)")
    } else {
      let original = TimeZone.current
      for zone in ["UTC", "Europe/Moscow"] {
        try runFixtureTestProcess(filter: "FixtureSupportTest/isolatedTimeZoneWorker", zone: zone)
      }
      #expect(TimeZone.current == original)
    }
  }
}
