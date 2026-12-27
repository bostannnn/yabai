import CoreModel
import FeatureLibrary
import SwiftUI

/// The app's file cache can evict a jacket, and remote fallback URLs don't
/// enter it at all. Retain the three decoded images with their visible folder.
@MainActor final class ListFolderImages {
  private var loaded: [Int: (id: [UInt16], image: CGImage)] = [:]

  func image(index: Int, id: String) -> CGImage? {
    guard let entry = loaded[index], entry.id == textKey(id) else { return nil }
    return entry.image
  }

  func record(_ image: CGImage, index: Int, id: String) {
    loaded[index] = (textKey(id), image)
  }

  struct Loader: LibraryCoverImageLoader {
    let base: any LibraryCoverImageLoader
    let images: ListFolderImages
    let index: Int
    let id: String

    func cachedImage(_ request: LibraryCoverImageRequest) -> CGImage? { base.cachedImage(request) }

    func load(_ request: LibraryCoverImageRequest) async throws -> CGImage? {
      let image = try await base.load(request)
      try Task.checkCancellation()
      if let image { await images.record(image, index: index, id: id) }
      return image
    }
  }
}
