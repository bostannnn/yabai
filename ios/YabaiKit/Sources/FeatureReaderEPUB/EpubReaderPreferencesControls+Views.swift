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
    @Environment(\.appTheme) private var theme
    var body: some View {
        let colors = readerOverlayTokens(theme: theme).colors
        VStack(spacing: ReaderChromeDefaults.noGap) {
            ForEach(EpubReaderFontFamily.allCases, id: \.self) { family in
                let selected = screen.preferences.fontFamily == family
                AppDivider()
                AppCoverButton(family.label, action: {
                    screen.editPreferences { $0.fontFamily = family }
                    screen.panels.fontPickerOpen = false
                }) {
                    HStack(spacing: AppLayout.controlInset) {
                        Text("Aa")
                            .font(EpubFontPreview.font(family, directory: screen.fontsDirectory,
                                                       size: LoopType.compactTitle.size)
                                ?? AppReaderFont.serif(size: LoopType.compactTitle.size))
                            .foregroundStyle((selected ? colors.accent : colors.secondaryText).color)
                            .frame(minWidth: AppLayout.iconButtonSize, alignment: .leading)
                        Text(family.label).loopText(LoopType.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if selected { AppIcon(.Check, size: AppLayout.smallIcon) }
                    }.frame(minHeight: AppLayout.rowHeight)
                        .padding(.horizontal, AppLayout.headingGap)
                        .foregroundStyle((selected ? colors.accent : colors.primaryText).color)
                }.accessibilityAddTraits(selected ? .isSelected : [])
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
