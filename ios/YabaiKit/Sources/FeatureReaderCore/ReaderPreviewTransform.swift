import Foundation
import YabaiUI

/// The page is centred in the original window. Its letterboxing does not count towards the fit.
package func readerPreviewTransform(window: CGSize, safeArea: ReaderFrameInsets, landscape: Bool,
                                    sheet: CGFloat, page: CGSize) -> (scale: CGFloat, center: CGPoint) {
    guard window.width > 0, window.height > 0, page.width > 0, page.height > 0 else {
        return (1, CGPoint(x: window.width / 2, y: window.height / 2))
    }
    let margin = LoopPageLayout.previewMargin
    let width = max(0, window.width - safeArea.leading - safeArea.trailing - (landscape ? ReaderChromeDefaults.contentsWidth : 0))
    let height = max(0, window.height - safeArea.top - (landscape ? safeArea.bottom : sheet))
    let scale = min(1, (width - 2 * margin) / page.width, (height - 2 * margin) / page.height)
    return (max(0, scale), CGPoint(x: safeArea.leading + width / 2, y: safeArea.top + height / 2))
}
