import CoreGraphics
import CoreModel
import Observation
import SwiftUI

public struct LibraryCoverImageRequest: Hashable, Sendable {
  public let imageURL: String
  public let size: IntSize
  public let decodePolicy: LibraryCoverImageDecodePolicy
  init(previewURL: String, drawn: CGSize, scale: CGFloat) {
    imageURL = previewURL
    size = IntSize(width: max(1, kotlinInt(Double(ceil(drawn.width * scale)))),
                   height: max(1, kotlinInt(Double(ceil(drawn.height * scale)))))
    decodePolicy = libraryCoverImageDecodePolicy(.ShelfPreview)
  }
  public init(imageURL: String, variant: LibraryCoverImageVariant, density: Float = 1) {
    self.imageURL = imageURL
    size = libraryCoverImageRequestSize(variant, density: density)
    decodePolicy = libraryCoverImageDecodePolicy(variant)
  }
}
extension LibraryCoverImageRequest {
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.imageURL, b.imageURL) && a.size == b.size && a.decodePolicy == b.decodePolicy
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(imageURL))
    hasher.combine(size)
    hasher.combine(decodePolicy)
  }
}

public protocol LibraryCoverImageLoader: Sendable {
  /// Memory only. Called during view construction for remote covers.
  func cachedImage(_ request: LibraryCoverImageRequest) -> CGImage?
  func load(_ request: LibraryCoverImageRequest) async throws -> CGImage?
}
extension LibraryCoverImageLoader {
  public func cachedImage(_ request: LibraryCoverImageRequest) -> CGImage? { nil }
}
public struct EmptyLibraryCoverImageLoader: LibraryCoverImageLoader {
  public init() {}
  public func load(_ request: LibraryCoverImageRequest) async throws -> CGImage? { nil }
}
private struct CoverLoaderKey: EnvironmentKey {
  static let defaultValue: any LibraryCoverImageLoader = EmptyLibraryCoverImageLoader()
}
private struct CoverAsPrintedKey: EnvironmentKey { static let defaultValue = false }
private struct CoverGenerationKey: EnvironmentKey { static let defaultValue: Int64 = 0 }
private struct TagSortingKey: EnvironmentKey {
  static let defaultValue = LibraryTagSortingContext.Empty
}
extension EnvironmentValues {
  public var libraryCoverImageLoader: any LibraryCoverImageLoader {
    get { self[CoverLoaderKey.self] }
    set { self[CoverLoaderKey.self] = newValue }
  }
  public var libraryCoverAsPrinted: Bool {
    get { self[CoverAsPrintedKey.self] }
    set { self[CoverAsPrintedKey.self] = newValue }
  }
  public var libraryCoverGeneration: Int64 {
    get { self[CoverGenerationKey.self] }
    set { self[CoverGenerationKey.self] = newValue }
  }
  public var libraryTagSorting: LibraryTagSortingContext {
    get { self[TagSortingKey.self] }
    set { self[TagSortingKey.self] = newValue }
  }
}
public typealias LibraryCoverURLProvider =
  @MainActor (ReadableItem, LibraryCoverImageVariant) -> String?
public typealias LibraryCoverVisibleAction =
  @MainActor (ReadableItem, LibraryCoverImageVariant) -> Void
public typealias LibraryScreenSleep = @Sendable (Int64) async throws -> Void
public func libraryScreenSleep(_ milliseconds: Int64) async throws {
  try await Task.sleep(for: .milliseconds(milliseconds))
}
@MainActor @Observable public final class LibraryCoverImageState {
  public private(set) var image: CGImage?
  public private(set) var aspect: Float?
  private var identity: [UInt16]?
  @ObservationIgnored private var drawnArtwork: [UInt16]?
  @ObservationIgnored private var revision = 0
  private static var aspects = ModelStringMap<Float>()
  public init() {}
  func matches(_ id: String) -> Bool { identity == textKey(id) }
  /// `artwork` is the server's address of the picture. It tells a new cover from one that is only looked up again.
  public func load(
    identity: String, artwork: String? = nil, request: LibraryCoverImageRequest?,
    loader: any LibraryCoverImageLoader, waitingForFront: Bool = false
  ) async throws {
    revision += 1
    let ticket = revision
    if self.identity != textKey(identity) {
      self.identity = textKey(identity)
      image = nil
    }
    // The series fallback can fill an empty tile, but must never displace an issue.
    if waitingForFront && image != nil { return }
    aspect = request.flatMap { Self.aspects[$0.imageURL] }
    // Where a cover is saved is unknown for a moment, after a sync for example. The book keeps the picture it has.
    guard let request else {
      if drawnArtwork != artwork.map(textKey) { image = nil }
      return
    }
    do {
      let loaded = try await loader.load(request)
      try Task.checkCancellation()
      guard ticket == revision, let loaded else { return }
      image = loaded
      drawnArtwork = artwork.map(textKey)
      if loaded.width > 0, loaded.height > 0 {
        let ratio = min(1, max(0.5, Float(loaded.width) / Float(loaded.height)))
        aspect = ratio
        Self.aspects[request.imageURL] = ratio
      }
    } catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      // Coil retains the previous successful painter for this item on a failed replacement.
    }
  }
}
