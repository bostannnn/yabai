import FeatureReaderCore
import SwiftUI

struct ReadiumEpubNavigatorHost: View {
    let screen: EpubReaderScreenState
    var body: some View {
        Group {
            #if canImport(ReadiumNavigator)
            if let driver = screen.navigator as? ReadiumEpubNavigatorDriver {
                EpubNavigatorRepresentable(driver: driver)
                    .task(id: ObjectIdentifier(driver)) {
                        do { try await screen.observeLocations(driver) } catch { screen.report(error) }
                    }
            }
            #endif
        }.accessibilityIdentifier(EpubReaderSurfaceTag)
    }
}
