import CoreModel
import FeatureReaderCore
import Foundation

struct EpubResourcePositions: Hashable, Sendable { var firstPosition: Int; var count: Int }
extension Array where Element == [EpubLocator] {
    func toEpubResourcePositions() -> [EpubResourcePositions] {
        map { EpubResourcePositions(firstPosition: $0.first?.locations.position ?? 0, count: $0.count) }
    }
}
struct EpubResourcePage: Hashable, Sendable { var pageIndex: Int; var totalPages: Int?; var isSecondColumnBlank = false }
func epubSecondSpreadPage(locator: EpubLocator, resourcePage: EpubResourcePage, resource: EpubResourcePositions?) -> Int? {
    guard let totalPages = resourcePage.totalPages, let progression = locator.locations.progression,
        locator.locations.position != nil, !resourcePage.isSecondColumnBlank, let resource,
        totalPages > 0, resource.count > 0, resource.firstPosition > 0 else { return nil }
    let secondProgression = clamped(progression + 0.5 / Double(totalPages), 0, 1)
    let index = clamped(kotlinInt(ceil(secondProgression * Double(resource.count - 1))), 0, resource.count - 1)
    return resource.firstPosition + index
}
extension EpubPublicationModel {
    func buildEpubPageNumbers(currentPage: Int, pageCount: Int, layoutMode: EpubReaderLayoutMode, secondSpreadPage: Int?) -> [ReaderPageNumber] {
        FeatureReaderEPUB.buildEpubPageNumbers(currentPage: currentPage, pageCount: pageCount, isSpread: isEpubReflowableSpread(layoutMode), isRightToLeft: metadata.readingProgression == .RTL, secondSpreadPage: secondSpreadPage)
    }
    func isEpubReflowableSpread(_ layoutMode: EpubReaderLayoutMode) -> Bool { layoutMode == .DoublePage && metadata.layout != .FIXED }
    func epubSecondSpreadPage(locator: EpubLocator, resourcePage: EpubResourcePage, resourcePositions: [EpubResourcePositions]) -> Int? {
        let resource = readingOrderIndexOf(locator).flatMap { resourcePositions.indices.contains($0) ? resourcePositions[$0] : nil }
        return FeatureReaderEPUB.epubSecondSpreadPage(locator: locator, resourcePage: resourcePage, resource: resource)
    }
}
func buildEpubPageNumbers(currentPage: Int, pageCount: Int, isSpread: Bool, isRightToLeft: Bool, secondSpreadPage: Int?) -> [ReaderPageNumber] {
    if currentPage <= 0 || pageCount <= 0 { return [] }
    let label = epubPageNumberLabel(currentPage, pageCount: pageCount)
    if !isSpread { return [ReaderPageNumber(label: label)] }
    let center = isRightToLeft ? RightPageCenter : LeftPageCenter
    return [ReaderPageNumber(label: label, centerFraction: center)] + (secondSpreadPage.map {
        [ReaderPageNumber(label: epubPageNumberLabel($0, pageCount: pageCount), centerFraction: 1 - center)]
    } ?? [])
}
func epubPageNumberLabel(_ page: Int, pageCount: Int) -> String { "\(min(page, pageCount)) / \(pageCount)" }
private let LeftPageCenter: Float = 0.25
private let RightPageCenter: Float = 0.75
let EpubPageNumbersTag = "epub-page-numbers"

let EpubSecondColumnBlankScript = #"""
(function() {
  if (document.getElementById('readium-virtual-page') !== null) return true;
  if (document.documentElement.scrollWidth > innerWidth + 1) return false;
  const range = document.createRange();
  range.selectNodeContents(document.body);
  const box = range.getBoundingClientRect();
  return getComputedStyle(document.documentElement).direction === 'rtl'
    ? box.left >= innerWidth / 2 : box.right <= innerWidth / 2;
})();
"""#
