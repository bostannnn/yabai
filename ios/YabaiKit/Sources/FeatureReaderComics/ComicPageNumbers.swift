import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public func comicPageNumberLabel(pageIndex: Int, pageCount: Int) -> String {
  "\(pageIndex+1) / \(pageCount)"
}
extension ComicPageSpread {
  public func pageNumbers(
    pageCount: Int, containerSize: ReaderIntSize, pageFitMode: ComicPageFitMode
  ) throws -> [ReaderPageNumber] {
    if pages.isEmpty || pageCount <= 0 { return [] }
    if Set(pageIndexes).count < 2 || containerSize.width <= 0 || containerSize.height <= 0 {
      return [.init(label: comicPageNumberLabel(pageIndex: resumePageIndex, pageCount: pageCount))]
    }
    return try ComicSpreadRasterizer.layout(
      spread: self, imageSizesByPageId: [:], canvasSize: containerSize, pageFitMode: pageFitMode
    ).pages.map { p in
      .init(
        label: comicPageNumberLabel(pageIndex: p.page.pageIndex, pageCount: pageCount),
        centerFraction: (Float(p.destinationBounds.left) + Float(p.destinationBounds.width) / 2)
          / Float(containerSize.width))
    }
  }
}
