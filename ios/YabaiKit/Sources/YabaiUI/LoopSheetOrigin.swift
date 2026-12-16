import SwiftUI
#if os(iOS)
import UIKit
#endif

package struct LoopSheetOrigin: Sendable {
    let namespace: Namespace.ID
    let key: [UInt16]
    package init(namespace: Namespace.ID, key: [UInt16]) {
        self.namespace = namespace
        self.key = key
    }
}

extension EnvironmentValues {
    @Entry package var loopSheetOrigin: LoopSheetOrigin? = nil
}

package struct LoopSheetSource: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let origin: LoopSheetOrigin?
    package init(origin: LoopSheetOrigin?) { self.origin = origin }
    @ViewBuilder package func body(content: Content) -> some View {
        #if os(iOS)
        if let origin, !reduced, UIDevice.current.userInterfaceIdiom == .phone {
            content.matchedTransitionSource(id: origin.key, in: origin.namespace)
        } else { content }
        #else
        content
        #endif
    }
}

struct LoopSheetZoom: ViewModifier {
    @Environment(\.loopSheetOrigin) private var origin
    @Environment(\.accessibilityReduceMotion) private var reduced
    @ViewBuilder func body(content: Content) -> some View {
        #if os(iOS)
        if let origin, !reduced, UIDevice.current.userInterfaceIdiom == .phone {
            content.environment(\.loopSheetOrigin, nil)
                .navigationTransition(.zoom(sourceID: origin.key, in: origin.namespace))
        } else { content }
        #else
        content
        #endif
    }
}
