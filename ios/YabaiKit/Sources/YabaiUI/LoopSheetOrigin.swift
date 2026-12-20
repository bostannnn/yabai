import SwiftUI

/// The selected cover reports its frame once. Scrolling the grid never publishes
/// geometry for every book. Keep the last frame for the reverse transition.
@Observable @MainActor package final class LoopSheetOrigin {
    let namespace: Namespace.ID
    let key: [UInt16]
    private(set) var frame: CGRect?
    package init(namespace: Namespace.ID, key: [UInt16]) {
        self.namespace = namespace
        self.key = key
    }

    package func matches(namespace: Namespace.ID?, key: [UInt16]) -> Bool {
        self.namespace == namespace && self.key == key
    }

    func capture(_ bounds: CGRect) {
        if frame == nil, !bounds.isEmpty { frame = bounds }
    }
}

extension EnvironmentValues {
    @Entry package var loopSheetSelection: LoopSheetOrigin? = nil
    @Entry package var loopSheetOrigin: LoopSheetOrigin? = nil
}

package struct LoopSheetSource: ViewModifier {
    @Environment(\.loopSheetSelection) private var selected
    let origin: LoopSheetOrigin?
    package init(origin: LoopSheetOrigin?) { self.origin = origin }
    package func body(content: Content) -> some View {
        content.background {
            if let selected, let origin, selected.matches(namespace: origin.namespace, key: origin.key) {
                GeometryReader { proxy in
                    Color.clear.onAppear { selected.capture(proxy.frame(in: .global)) }
                }
            }
        }
    }
}
