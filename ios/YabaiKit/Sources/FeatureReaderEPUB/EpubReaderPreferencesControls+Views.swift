import CoreText
import Foundation
import SwiftUI
import YabaiUI

/// Font registration is demand-driven by the preview; assets remain owned by the app target.
@MainActor enum EpubFontPreview {
    private static var names: [URL: String] = [:]
    static func font(_ family: EpubReaderFontFamily, directory: URL?, size: CGFloat) -> Font? {
        switch family {
        case .Serif: return AppReaderFont.serif(size: size)
        case .Sans: return AppReaderFont.sans(size: size)
        case .Monospace: return AppReaderFont.monospace(size: size)
        default: break
        }
        guard let directory, let asset = family.previewAssetPath else { return nil }
        let file = directory.appendingPathComponent(String(asset.dropFirst("fonts/".count)))
        if let name = names[file] { return .custom(name, size: size) }
        guard FileManager.default.fileExists(atPath: file.path),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor],
              let descriptor = descriptors.first,
              let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String else { return nil }
        CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        names[file] = name
        return .custom(name, size: size)
    }
}
struct EpubFontPicker: View {
    let screen: EpubReaderScreenState
    var body: some View {
        VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
            ForEach(EpubReaderFontCategory.allCases, id: \.self) { category in
                VStack(alignment: .leading, spacing: AppLayout.controlInset) {
                    AppSheetLabel(category.sectionLabel, horizontalInset: ReaderChromeDefaults.noGap)
                    ForEach(EpubReaderFontFamily.allCases.filter { $0.category == category }, id: \.self) { family in
                        AppReaderChoiceRow(selected: screen.preferences.fontFamily == family, action: {
                            screen.editPreferences { $0.fontFamily = family }; screen.panels.fontPickerOpen = false
                        }) {
                            Text(family.label).appTextStyle(DesignTokens.Typography.bodyMedium)
                                .font(EpubFontPreview.font(family, directory: screen.fontsDirectory, size: DesignTokens.Typography.bodyMedium.size))
                        }
                    }
                }
            }
        }
    }
}
struct EpubPublisherSummary: View {
    let labels: [String]
    var body: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            ForEach(labels, id: \.self) { label in
                AppFormRow(label) { Text("From book").appTextStyle(DesignTokens.Typography.bodyMedium) }
            }
        }
    }
}
import FeatureReaderCore
