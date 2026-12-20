import CoreText
import Foundation
import SwiftUI
import YabaiUI

/// The preview uses the same book assets as WebKit, including Readium's accessibility faces.
@MainActor enum EpubFontPreview {
    private static var names: [URL: String] = [:]

    private static func asset(_ family: EpubReaderFontFamily, directory: URL?) -> URL? {
        if let file = family.previewAssetPath {
            return directory?.appendingPathComponent(String(file.dropFirst("fonts/".count)))
        }
        let path: String
        switch family {
        case .OpenDyslexic: path = "fonts/OpenDyslexic-Regular.otf"
        case .AccessibleDfa: path = "readium-css/fonts/AccessibleDfA.otf"
        case .IaWriterDuospace: path = "readium-css/fonts/iAWriterDuospace-Regular.ttf"
        default: return nil
        }
        return Bundle.main.url(forResource: "Readium_ReadiumNavigator", withExtension: "bundle")?
            .appendingPathComponent("Assets/Static/").appendingPathComponent(path)
    }

    static func font(_ family: EpubReaderFontFamily, directory: URL?, size: CGFloat) -> Font? {
        switch family {
        case .Serif: return .custom("Georgia", size: size)
        case .Sans: return LoopReaderTypography.row.adjusted(size: size, weight: 500).font
        case .Monospace: return AppReaderFont.monospace(size: size)
        default: break
        }
        guard let file = asset(family, directory: directory) else { return nil }
        if names[file] == nil {
            guard FileManager.default.fileExists(atPath: file.path),
                  let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor],
                  let descriptor = descriptors.first,
                  let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String else { return nil }
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
            names[file] = name
        }
        guard let name = names[file] else { return nil }
        let attributes: [String: Any] = [
            kCTFontNameAttribute as String: name,
            kCTFontVariationAttribute as String: [NSNumber(value: 0x77676874): NSNumber(value: 500)]
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
        return Font(CTFontCreateWithFontDescriptor(descriptor, size, nil))
    }
}

struct EpubFontPicker: View {
    let screen: EpubReaderScreenState
    @Environment(\.loopColors) private var colors
    var body: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            ForEach(EpubReaderFontFamily.allCases, id: \.self) { family in
                let selected = screen.preferences.fontFamily == family
                let size = LoopReaderTypography.fontPreview
                AppCoverButton(family.label, action: {
                    screen.editPreferences { $0.fontFamily = family; $0.typographyMode = .Custom }
                    screen.panels.fontPickerOpen = false
                }) {
                    HStack(spacing: LoopReaderTypography.sectionGap) {
                        Text("Aa")
                            .font(EpubFontPreview.font(family, directory: screen.fontsDirectory, size: size)
                                ?? AppReaderFont.serif(size: size))
                            .foregroundStyle(selected ? colors.action : colors.muted)
                            .frame(minWidth: LoopReaderTypography.sampleWidth, alignment: .leading)
                        Text(family.label).loopText(LoopReaderTypography.row)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if selected { LoopGlyph("check", size: AppLayout.smallIcon) }
                    }.frame(minHeight: LoopReaderLayout.rowHeight)
                        .foregroundStyle(selected ? colors.action : colors.onBackground)
                        .overlay(alignment: .top) { AppDivider() }
                }.accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

import FeatureReaderCore
