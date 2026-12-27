import CoreModel

package struct ReaderZoomWindow: Hashable, Sendable {
    package let pageAspect, left, top, right, bottom: Float

    package init(pageAspect: Float, left: Float, top: Float, right: Float, bottom: Float) {
        self.pageAspect = pageAspect
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
    }

    package static let whole = Self(pageAspect: 1, left: 0, top: 0, right: 1, bottom: 1)
}

package func readerZoomWindow(viewportSize: ReaderIntSize, contentSize: ReaderSize, scale: Float, offset: ReaderOffset) -> ReaderZoomWindow {
    guard ReaderZoomLayout(viewportSize: viewportSize, contentSize: contentSize).isReady, scale > 0 else { return .whole }
    let width = contentSize.width * scale, height = contentSize.height * scale
    let x = (width - Float(viewportSize.width)) / 2 - offset.x
    let y = (height - Float(viewportSize.height)) / 2 - offset.y
    return .init(pageAspect: contentSize.width / contentSize.height,
                 left: clamped(x / width, 0, 1), top: clamped(y / height, 0, 1),
                 right: clamped((x + Float(viewportSize.width)) / width, 0, 1),
                 bottom: clamped((y + Float(viewportSize.height)) / height, 0, 1))
}
