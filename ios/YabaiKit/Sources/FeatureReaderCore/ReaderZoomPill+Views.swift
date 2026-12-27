import SwiftUI
import YabaiUI

package struct ReaderZoomPill: View {
    private let position: String
    private let window: @MainActor () -> ReaderZoomWindow
    private let onWholePage: () -> Void

    package init(position: String, window: @escaping @MainActor () -> ReaderZoomWindow, onWholePage: @escaping () -> Void) {
        self.position = position
        self.window = window
        self.onWholePage = onWholePage
    }

    package var body: some View {
        let map = LoopReaderZoomMap {
            let part = window()
            return (CGFloat(part.pageAspect), CGRect(x: CGFloat(part.left), y: CGFloat(part.top),
                width: CGFloat(part.right - part.left), height: CGFloat(part.bottom - part.top)))
        }
        LoopReaderZoomPillBody(position: position, map: map, onWholePage: onWholePage).readerBarHitArea()
    }
}
