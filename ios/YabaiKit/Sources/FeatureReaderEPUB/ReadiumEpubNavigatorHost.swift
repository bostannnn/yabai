import FeatureReaderCore
import SwiftUI

struct ReadiumEpubNavigatorHost: View {
    let screen: EpubReaderScreenState
    var body: some View {
        Group {
            #if canImport(ReadiumNavigator)
            if let driver = screen.navigator as? ReadiumEpubNavigatorDriver {
                EpubNavigatorRepresentable(driver: driver)
            }
            #endif
        }.accessibilityIdentifier(EpubReaderSurfaceTag)
    }
}
