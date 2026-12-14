import CoreModel
import Foundation

public typealias EpubExternalURLOpener = @MainActor (URL) async -> Bool
@MainActor func openEpubExternalLink(_ text: String, opener: EpubExternalURLOpener) async -> Bool {
    guard let url = URL(string: text), let scheme = url.scheme,
          ["http", "https", "mailto"].contains(where: { textEquals($0, rootLower(scheme)) }) else { return false }
    return await opener(url)
}
@MainActor public func epubSystemURLOpener(_ url: URL) async -> Bool {
    #if os(iOS)
    return await UIApplication.shared.open(url)
    #else
    return false
    #endif
}
#if os(iOS)
import UIKit
#endif
