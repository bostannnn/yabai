import Foundation
import Testing
@testable import CoreModel

struct HashingFixtureTest {
  @Test(.enabled(if: fixtureExists("Hashing")))
  func kotlinFixtures() throws {
    try runFixtures("Hashing", handlers: [
      "String.sha256Hex": { i in
        try ((i.value("text", String.self)).sha256Hex()).fixtureJSON
      },
      "ByteArray.sha256": { i in
        let signed = try i.value("bytes", [Int].self)
        let bytes = try signed.map { value -> UInt8 in
          guard let byte = Int8(exactly: value) else { throw FixtureFailure("Invalid signed byte: \(value)") }
          return UInt8(bitPattern: byte)
        }
        return bytes.sha256().map { Int(Int8(bitPattern: $0)) }.fixtureJSON
      },
      "ByteArray.toLowerHex": { i in
        let signed = try i.value("bytes", [Int].self)
        let bytes = try signed.map { value -> UInt8 in
          guard let byte = Int8(exactly: value) else { throw FixtureFailure("Invalid signed byte: \(value)") }
          return UInt8(bitPattern: byte)
        }
        return bytes.toLowerHex().fixtureJSON
      },
    ])
  }
}
