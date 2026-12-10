import CoreModel
import Foundation
import SwiftUI
import Synchronization
import Testing

@testable import FeatureLibrary

func screenItem(
  _ id: String = "1", title: String = "Akira 1", source: SourceType = .KAVITA,
  format: FormatType = .CBZ, issues: Int? = nil
) -> ReadableItem {
  ReadableItem(
    id: "\(source == .LOCAL ? "local" : "kavita:item"):\(id)", sourceType: source,
    libraryId: "library", title: title, format: format, issueCount: issues)
}
final class ScreenTestClock: Sendable {
  private let value = Mutex<Int64>(0)
  var now: Int64 { value.withLock { $0 } }
  func sleep(_ milliseconds: Int64) async throws {
    try Task.checkCancellation()
    value.withLock { $0 += milliseconds }
    await Task.yield()
  }
}
@MainActor func screenPixels<V: View>(_ view: V) throws -> Data {
  let image = try #require(ImageRenderer(content: view).cgImage)
  return try #require(image.dataProvider?.data) as Data
}
func screenPixelDifference(_ a: Data, _ b: Data) -> Int {
  a.count == b.count ? zip(a, b).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) } : Int.max
}

#if os(macOS)
import AppKit

@MainActor func screenImagePixels(_ image: CGImage) throws -> Data {
  let bitmap = NSBitmapImageRep(cgImage: image)
  return Data(bytes: try #require(bitmap.bitmapData), count: bitmap.bytesPerRow * bitmap.pixelsHigh)
}

/// Keeps the same SwiftUI graph alive: its tasks, environment and geometry drive the assertions.
@MainActor final class ScreenTestMount<Content: View> {
  let host: NSHostingView<Content>
  let window: NSWindow
  init(_ content: Content) {
    host = NSHostingView(rootView: content)
    host.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
    window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    host.layoutSubtreeIfNeeded()
  }
  func close() { window.orderOut(nil); window.contentView = nil }
  func settle(until condition: () -> Bool) async throws {
    for _ in 0..<200 {
      host.layoutSubtreeIfNeeded()
      if condition() { return }
      try await Task.sleep(for: .milliseconds(10))
    }
    #expect(condition())
  }
  func pixels() throws -> Data {
    host.layoutSubtreeIfNeeded()
    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: bitmap)
    let bytes = try #require(bitmap.bitmapData)
    return Data(bytes: bytes, count: bitmap.bytesPerRow * bitmap.pixelsHigh)
  }
}
#endif
