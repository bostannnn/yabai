import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

func epubFootnoteType(_ preferences: EpubReaderPreferences) -> EpubFootnoteType {
    preferences.typographyMode == .Original ? .init(fontFamily: .Serif, fontSize: 1, lineHeight: 1.5)
        : .init(fontFamily: preferences.fontFamily, fontSize: preferences.fontSize, lineHeight: preferences.lineHeight)
}
struct EpubFootnoteCard: View {
    let footnote: EpubFootnoteContent?; let pageColor: ReaderPageColor; let type: EpubFootnoteType; let fontsDirectory: URL?
    let onDismiss: () -> Void; let onGoToNote: (EpubLink) -> Void
    @State private var offset: CGFloat = 0
    var body: some View {
        ZStack {
            if let note = footnote {
                pageColor.colors.text.color.opacity(Double(EpubFootnoteScrimAlpha)).ignoresSafeArea()
                    .contentShape(Rectangle()).onTapGesture(perform: onDismiss).transition(.opacity)
                AppReaderBottomCard(maximumWidth: CGFloat(EpubFootnoteMaxWidth), heightFraction: CGFloat(EpubFootnoteMaxHeightFraction),
                    background: pageColor.colors.raised.color, handle: pageColor.colors.number.color, offset: $offset, onRelease: { velocity in
                        let drag = EpubFootnoteDrag(); drag.scroll(unconsumedY: Float(offset))
                        if drag.release(velocity: Float(velocity)) { onDismiss() }
                        withAnimation(AppMotion.spatial) { offset = 0 }
                    }) {
                    EpubFootnoteCardBody(note: note, pageColor: pageColor, type: type, fontsDirectory: fontsDirectory,
                                         onDismiss: onDismiss, onGoToNote: onGoToNote)
                }.transition(.move(edge: .bottom)).accessibilityIdentifier(EpubFootnoteSheetTag)
                    .accessibilityAction(named: Text("Close note"), onDismiss)
            }
        }.animation(AppMotion.spatial, value: footnote != nil)
            .onChange(of: footnote) { _, _ in offset = 0 }
            .accessibilityAction(.escape, onDismiss)
    }
}
struct EpubFootnoteCardBody: View {
    let note: EpubFootnoteContent; let pageColor: ReaderPageColor; let type: EpubFootnoteType; let fontsDirectory: URL?
    let onDismiss: () -> Void; let onGoToNote: (EpubLink) -> Void
    @Environment(\.loopColors) private var accent
    var body: some View {
        let heading = epubFootnoteHeading(note.body)
        let size = EpubBaseTextSize * type.fontSize
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            HStack {
                Text(heading.title).loopText(LoopType.section)
                    .accessibilityAddTraits(.isHeader).foregroundStyle(pageColor.colors.text.color)
                Spacer()
                AppIconButton(.Close, label: "Close note", contentColor: pageColor.colors.text.color, action: onDismiss)
            }
            Text(trimmed(heading.text).isEmpty ? "This note has no text." : heading.text)
                .font(EpubFontPreview.font(type.fontFamily, directory: fontsDirectory, size: size) ?? AppReaderFont.serif(size: size))
                .lineSpacing(size * max(0, type.lineHeight - 1)).foregroundStyle(pageColor.colors.text.color)
            if let link = note.endnoteLink {
                AppButton("Go to note", containerColor: accent.action, contentColor: accent.onAction) { onGoToNote(link) }
                    .environment(\.appButtonFullWidth, true)
                    .padding(.top, AppLayout.headingGap)
            }
        }
    }
}
