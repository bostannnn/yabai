import Testing
@testable import FeatureReaderCore

struct ReaderZoomWindowTest {
    private let viewport = ReaderIntSize(width: 400, height: 800)
    private let page = ReaderSize(width: 400, height: 800)

    @Test func centeredZoomShowsTheMiddleOfThePage() {
        #expect(readerZoomWindow(viewportSize: viewport, contentSize: page, scale: 2, offset: .zero)
            == ReaderZoomWindow(pageAspect: 0.5, left: 0.25, top: 0.25, right: 0.75, bottom: 0.75))
    }

    @MainActor @Test func viewportPanIsInPixelsAfterScaling() throws {
        let state = try ReaderZoomViewportState(initialScale: 2)
        #expect(state.window == .whole)
        state.updateLayout(newLayout: .init(viewportSize: viewport, contentSize: page))
        state.onPan(panChange: .init(x: 1000, y: -1000))
        #expect(state.window == .init(pageAspect: 0.5, left: 0, top: 0.5, right: 0.5, bottom: 1))
        state.onPan(panChange: .init(x: -1000, y: 1000))
        #expect(state.window == .init(pageAspect: 0.5, left: 0.5, top: 0, right: 1, bottom: 0.5))
    }

    @Test func letterboxingDoesNotAddSpaceToTheMap() {
        #expect(readerZoomWindow(viewportSize: viewport, contentSize: .init(width: 400, height: 200), scale: 2, offset: .zero)
            == ReaderZoomWindow(pageAspect: 2, left: 0.25, top: 0, right: 0.75, bottom: 1))
        #expect(readerZoomWindow(viewportSize: .init(width: 800, height: 400), contentSize: .init(width: 200, height: 400),
                                 scale: 2, offset: .zero)
            == ReaderZoomWindow(pageAspect: 0.5, left: 0, top: 0.25, right: 1, bottom: 0.75))
    }

    @Test func beforeMeasurementTheMapShowsAWholePage() {
        let square = ReaderIntSize(width: 100, height: 100)
        let whole = ReaderZoomWindow(pageAspect: 1, left: 0, top: 0, right: 1, bottom: 1)
        #expect(readerZoomWindow(viewportSize: .zero, contentSize: .zero, scale: 1, offset: .zero) == whole)
        #expect(readerZoomWindow(viewportSize: square, contentSize: .zero, scale: 2, offset: .zero) == whole)
        #expect(readerZoomWindow(viewportSize: square, contentSize: .init(width: 100, height: 100), scale: 0, offset: .zero) == whole)
    }
}
