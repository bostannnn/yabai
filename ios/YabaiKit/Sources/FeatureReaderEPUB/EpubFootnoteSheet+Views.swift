import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

func epubFootnoteType(_ preferences: EpubReaderPreferences) -> EpubFootnoteType {
    preferences.typographyMode == .Original ? .init(fontFamily: .Serif, fontSize: 1, lineHeight: 1.5)
        : .init(fontFamily: preferences.fontFamily, fontSize: preferences.fontSize, lineHeight: preferences.lineHeight)
}
struct EpubFootnoteCard: View {
    @Environment(\.loopColors) private var colors
    let footnote: EpubFootnoteContent?; let type: EpubFootnoteType; let fontsDirectory: URL?
    let onDismiss: () -> Void; let onGoToNote: (EpubLink) -> Void
    var body: some View {
        AppFloatingPanel(visible: footnote != nil, onDismissRequest: onDismiss,
                         testTag: EpubFootnoteSheetTag, height: .contentToFull) {
            if let note = footnote {
                let heading = epubFootnoteHeading(note.body)
                AppSheetLayout(title: nil, height: .contentToFull, headerContent: AnyView(
                    AppPanelHeader(heading.title, onClose: onDismiss, closeContentDescription: "Close note",
                                   closeIdentifier: EpubFootnoteSheetTag + "-close")
                )) {
                    let size = EpubBaseTextSize * type.fontSize
                    Text(trimmed(heading.text).isEmpty ? "This note has no text." : heading.text)
                        .font(EpubFontPreview.font(type.fontFamily, directory: fontsDirectory, size: size)
                              ?? AppReaderFont.serif(size: size))
                        .lineSpacing(size * max(0, type.lineHeight - 1))
                        .foregroundStyle(colors.onBackground)
                        .padding(.horizontal, LoopControlType.inset)
                } primaryAction: {
                    if let link = note.endnoteLink {
                        LoopPrimaryAction("Go to note", icon: .ArrowForward) { onGoToNote(link) }
                    }
                }
                .id(note)
                .accessibilityAction(named: Text("Close note"), onDismiss)
            }
        }
    }
}
