import FeatureReaderCore
import SwiftUI
import YabaiUI
struct EpubPageCurlLayer<Content: View>: View {
    let host: EpubPageCurlHost; let backTint: AppRGBA; let onTouch: ([ReaderPointerSample]) -> Void; let onTouchCancel: () -> Void; let content: Content
    init(host: EpubPageCurlHost, backTint: AppRGBA, onTouch: @escaping ([ReaderPointerSample]) -> Void,
         onTouchCancel: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.host = host; self.backTint = backTint; self.onTouch = onTouch; self.onTouchCancel = onTouchCancel; self.content = content()
    }
    var body: some View {
        ZStack {
            content
            if let session = host.session {
                if let frames = session.frames {
                    PageCurlSurface(turn: session.turn, grab: session.grab, frames: frames, state: host.state, backTint: ReaderColor(backTint))
                        .accessibilityIdentifier(EpubPageCurlSurfaceTag).allowsHitTesting(false)
                } else { Image(decorative: session.current, scale: 1).resizable().allowsHitTesting(false) }
            }
        }.modifier(ReaderTouchSource(onSamples: { samples in
            onTouch(samples); return host.receive(samples)
        }, onCancel: { onTouchCancel(); host.cancel() }))
    }
}
