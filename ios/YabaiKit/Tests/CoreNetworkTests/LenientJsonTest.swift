import Foundation
import Testing
import CoreNetwork

struct LenientJsonTest {
  private struct Payload: Codable, Equatable {
    var title: String
    var subtitle: String?
  }

  @Test func skipsUnknownKeys() throws {
    let value = try LenientJson.decoder().decode(Payload.self, from: Data(
      #"{"title":"Book","subtitle":"Volume 1","unknown":{"nested":[1,2]}}"#.utf8))
    #expect(value == Payload(title: "Book", subtitle: "Volume 1"))
  }

  @Test func missingNullableFieldReadsAsNull() throws {
    let value = try LenientJson.decoder().decode(Payload.self, from: Data(#"{"title":"Book"}"#.utf8))
    #expect(value == Payload(title: "Book", subtitle: nil))
  }

  @Test func nullFieldIsOmittedWhenEncoding() throws {
    let bytes = try LenientJson.encoder().encode(Payload(title: "Book", subtitle: nil))
    let object = try #require(JSONSerialization.jsonObject(with: bytes) as? [String: String])
    #expect(object == ["title": "Book"])
  }

  @Test func explicitNullAndPresentValues() throws {
    let decoder = LenientJson.decoder()
    #expect(try decoder.decode(Payload.self, from: Data(#"{"title":"Book","subtitle":null}"#.utf8)).subtitle == nil)
    let original = Payload(title: "Книга", subtitle: "Notes")
    #expect(try decoder.decode(Payload.self, from: LenientJson.encoder().encode(original)) == original)
  }

  @Test func defaultsRequireDTOImplementation() throws {
    struct Defaults: Codable { var count = 7 }
    #expect(throws: DecodingError.self) {
      try LenientJson.decoder().decode(Defaults.self, from: Data("{}".utf8))
    }
    let encoded = try LenientJson.encoder().encode(Defaults())
    #expect(try JSONSerialization.jsonObject(with: encoded) as? [String: Int] == ["count": 7])
  }

  @Test func quotedIntegerIsRejected() {
    #expect(throws: DecodingError.self) {
      try LenientJson.decoder().decode([String: Int].self, from: Data(#"{"count":"7"}"#.utf8))
    }
  }

  @Test func factoriesReturnIndependentCoders() {
    let decoder = LenientJson.decoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    #expect(decoder !== LenientJson.decoder())
    let encoder = LenientJson.encoder()
    encoder.outputFormatting = .prettyPrinted
    #expect(LenientJson.encoder().outputFormatting.isEmpty)
  }
}
