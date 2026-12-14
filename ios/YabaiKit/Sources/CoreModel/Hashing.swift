import CryptoKit
// Port of Hashing.kt. Keep behavior aligned with Android.
import Foundation

extension String { public func sha256Hex() -> String { Array(utf8).sha256().toLowerHex() } }
extension Array where Element == UInt8 {
  public func sha256() -> [UInt8] { Array(SHA256.hash(data: self)) }
  public func toLowerHex() -> String { map { String(format: "%02x", $0) }.joined() }
}
