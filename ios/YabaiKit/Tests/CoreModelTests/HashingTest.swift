import Foundation
import Testing

@testable import CoreModel

struct HashingTest {

  @Test("sha256HexIsLowercaseHexOfTheUtf8Bytes")
  func sha256HexIsLowercaseHexOfTheUtf8Bytes() throws {
    #expect("abc".sha256Hex() == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    #expect("".sha256Hex() == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
  }
  @Test("toLowerHexKeepsLeadingZeros")
  func toLowerHexKeepsLeadingZeros() throws {
    #expect([UInt8(0), 0x0f, 0xa0, 0xff].toLowerHex() == "000fa0ff")
  }
}
