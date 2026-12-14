import CoreModel
import CryptoKit
import Foundation
import Synchronization
import YabaiUI

public protocol LibraryCoverPixelSource: Sendable {
  func smallCoverPixels(imageUrl: String, width: Int, height: Int) async -> [Int32]?
}
public final class LibraryCoverPalettes: Sendable {
  private struct Entry: Sendable { let swatches: AppCoverSwatches? }
  private let memory = Mutex(LibraryLRU<[UInt16], Entry>(limit: 256))
  private let cacheDirectory: URL
  private let pixelSource: any LibraryCoverPixelSource
  public init(cacheDirectory: URL, pixelSource: any LibraryCoverPixelSource) {
    self.cacheDirectory = cacheDirectory
    self.pixelSource = pixelSource
  }
  public func inMemory(_ imageUrl: String?) -> AppCoverSwatches? {
    guard let imageUrl else { return nil }
    return memory.withLock { $0.get(textKey(imageUrl))?.swatches }
  }
  public func swatches(_ imageUrl: String) async -> AppCoverSwatches? {
    let key = textKey(imageUrl)
    if let entry = memory.withLock({ $0.get(key) }) { return entry.swatches }
    if let entry = readStored(imageUrl) {
      memory.withLock { $0.put(key, entry) }
      return entry.swatches
    }
    let start = LibraryPerfLog.startNanos()
    guard let pixels = await pixelSource.smallCoverPixels(imageUrl: imageUrl, width: 60, height: 90)
    else { return nil }
    let swatches = coverSwatches(pixels)
    LibraryPerfLog.logSince("cover.palette extract [\(pixels.count) px]", start)
    let entry = Entry(swatches: swatches)
    memory.withLock { $0.put(key, entry) }
    writeStored(imageUrl, entry)
    return swatches
  }
  private func storedFile(_ imageUrl: String) -> URL {
    let digest = Insecure.SHA1.hash(data: Data(imageUrl.utf8))
    let name = digest.map { String(format: "%02x", $0) }.joined()
    return cacheDirectory.appendingPathComponent("cover_palettes", isDirectory: true)
      .appendingPathComponent(name)
  }
  private func readStored(_ imageUrl: String) -> Entry? {
    guard let data = try? String(contentsOf: storedFile(imageUrl), encoding: .utf8) else {
      return nil
    }
    let text = trimmed(data)
    if textEquals(text, "none") { return Entry(swatches: nil) }
    let parts = text.split(separator: ",", omittingEmptySubsequences: false)
    guard parts.count >= 2, let first = Int64(parts[0], radix: 16),
      let second = Int64(parts[1], radix: 16)
    else { return nil }
    var accent: Int32?
    if parts.count > 2 && !parts[2].isEmpty {
      guard let value = Int64(parts[2], radix: 16) else { return nil }
      accent = Int32(truncatingIfNeeded: value)
    }
    return Entry(
      swatches: AppCoverSwatches(
        ambient: Int32(truncatingIfNeeded: first), ambientSecond: Int32(truncatingIfNeeded: second),
        accent: accent))
  }
  private func writeStored(_ imageUrl: String, _ entry: Entry) {
    let file = storedFile(imageUrl)
    let text =
      entry.swatches.map { swatches in
        [Optional(swatches.ambient), Optional(swatches.ambientSecond), swatches.accent].map {
          $0.map { String(UInt32(bitPattern: $0), radix: 16) } ?? ""
        }.joined(separator: ",")
      } ?? "none"
    do {
      try FileManager.default.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try text.write(to: file, atomically: false, encoding: .utf8)
    } catch { /* Kotlin runCatching deliberately ignores cache I/O failures. */  }
  }
}
internal func coverSwatches(_ pixels: [Int32]) -> AppCoverSwatches? {
  var counts = [Int](repeating: 0, count: 4096)
  var red = [Int64](repeating: 0, count: 4096)
  var green = red
  var blue = red
  var total = 0
  for pixel in pixels {
    if UInt32(bitPattern: pixel) >> 24 < 128 { continue }
    let r = Int((pixel >> 16) & 255)
    let g = Int((pixel >> 8) & 255)
    let b = Int(pixel & 255)
    let bucket = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4)
    counts[bucket] += 1
    red[bucket] += Int64(r)
    green[bucket] += Int64(g)
    blue[bucket] += Int64(b)
    total += 1
  }
  if total == 0 { return nil }
  var clusters: [CoverCluster] = []
  for bucket in counts.indices.filter({ counts[$0] > 0 }).sorted(by: { counts[$0] > counts[$1] }) {
    let count = counts[bucket]
    let r = Float(red[bucket] / Int64(count))
    let g = Float(green[bucket] / Int64(count))
    let b = Float(blue[bucket] / Int64(count))
    var near = clusters.firstIndex { $0.distanceSquared(r, g, b) <= 1600 }
    if near == nil && clusters.count >= 16 {
      near = clusters.indices.min {
        clusters[$0].distanceSquared(r, g, b) < clusters[$1].distanceSquared(r, g, b)
      }
    }
    if let near {
      clusters[near].add(r, g, b, count)
    } else {
      clusters.append(CoverCluster(r: r, g: g, b: b, count: count))
    }
  }
  clusters.sort { $0.count > $1.count }
  guard let first = clusters.first else { return nil }
  let ambient = first.argb()
  let second = clusters.dropFirst().first?.argb() ?? ambient
  var accent: Int32?
  var best: Float?
  for cluster in clusters where Float(cluster.count) >= Float(total) * 0.01 {
    let hsl = Hsl.of(cluster.argb())
    if hsl.l < 0.22 || hsl.l > 0.78 || hsl.s < 0.25 { continue }
    let score = hsl.s * hsl.s * sqrt(sqrt(Float(cluster.count) / Float(total)))
    if best == nil || score > (best ?? 0) {
      best = score
      accent = cluster.argb()
    }
  }
  return AppCoverSwatches(ambient: ambient, ambientSecond: second, accent: accent)
}
private struct CoverCluster {
  var r: Float
  var g: Float
  var b: Float
  var count: Int
  mutating func add(_ r2: Float, _ g2: Float, _ b2: Float, _ count2: Int) {
    let sum = count + count2
    r = (r * Float(count) + r2 * Float(count2)) / Float(sum)
    g = (g * Float(count) + g2 * Float(count2)) / Float(sum)
    b = (b * Float(count) + b2 * Float(count2)) / Float(sum)
    count = sum
  }
  func distanceSquared(_ r2: Float, _ g2: Float, _ b2: Float) -> Float {
    (r - r2) * (r - r2) + (g - g2) * (g - g2) + (b - b2) * (b - b2)
  }
  func argb() -> Int32 {
    Int32(
      bitPattern: 0xFF00_0000 | UInt32(clamped(kotlinInt(Double(r)), 0, 255)) << 16 | UInt32(
        clamped(kotlinInt(Double(g)), 0, 255)) << 8 | UInt32(clamped(kotlinInt(Double(b)), 0, 255)))
  }
}
