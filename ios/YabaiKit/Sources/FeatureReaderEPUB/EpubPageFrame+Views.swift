import FeatureReaderCore
import SwiftUI
import YabaiUI
struct EpubPageHeads: View {
    let heads: [String]; let color: AppRGBA; let height: CGFloat; let sideInset: CGFloat; let isRightToLeft: Bool
    var body: some View {
        HStack(spacing: ReaderChromeDefaults.noGap) {
            ForEach(Array((isRightToLeft ? Array(heads.reversed()) : heads).enumerated()), id: \.offset) { _, head in
                Text(head).appTextStyle(DesignTokens.Typography.labelMedium).foregroundStyle(color.color)
                    .lineLimit(1).frame(maxWidth: .infinity).padding(.horizontal, CGFloat(EpubPageHeadSideInset))
            }
        }.padding(.horizontal, sideInset).frame(height: height).environment(\.layoutDirection, .leftToRight)
            .accessibilityIdentifier(EpubPageHeadsTag)
    }
}
struct EpubPageFrameLabels: View {
    let publication: EpubPublicationModel; let bookTitle: String; let progress: EpubBookProgress
    let location: EpubFrameLocation; let layoutMode: EpubReaderLayoutMode; let pageColor: ReaderPageColor
    let stripHeight: CGFloat; let sideStrip: CGFloat
    private var rtl: Bool { publication.metadata.readingProgression == .RTL }
    var body: some View {
        if publication.metadata.layout == .FIXED {
            fixedLabels
        } else if layoutMode != .Scroll {
            let spread = layoutMode == .DoublePage && !location.resourcePage.isSecondColumnBlank
            if let label = epubFolioLabel(location.currentPage, total: location.pageCount,
                                         second: spread ? location.secondSpreadPage : nil) {
                Text(label)
                    .loopText(LoopReaderLayout.folio, relativeTo: .caption)
                    .foregroundStyle(pageColor.colors.text.color)
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    .frame(height: stripHeight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .accessibilityIdentifier(EpubPageNumbersTag)
                    .allowsHitTesting(false)
            }
        }
    }

    private var fixedLabels: some View {
        VStack(spacing: ReaderChromeDefaults.noGap) {
            EpubPageHeads(heads: buildEpubPageHeads(bookTitle,
                progress.tocEntries.currentEpubChapterTitle(currentProgress: location.currentProgress, currentHref: location.currentHref),
                isSpread: publication.isEpubReflowableSpread(layoutMode), isChapterStart: layoutMode != .Scroll && location.resourcePage.pageIndex == 0),
                color: pageColor.colors.number, height: stripHeight, sideInset: sideStrip, isRightToLeft: rtl)
            Spacer(minLength: ReaderChromeDefaults.noGap)
            ZStack {
                EpubPageNumbers(numbers: publication.buildEpubPageNumbers(currentPage: location.currentPage, pageCount: location.pageCount,
                    layoutMode: layoutMode, secondSpreadPage: location.secondSpreadPage), color: pageColor.colors.number, height: stripHeight, sideInset: sideStrip)
                if layoutMode != .Scroll, let left = try? epubChapterPagesLeft(resourcePage: location.resourcePage,
                    resource: progress.resourcePositions.epubResourceAt(location.currentPage), currentPosition: location.currentPage,
                    chapterEndPosition: progress.tocEntries.epubChapterEndPosition(currentProgress: location.currentProgress, currentHref: location.currentHref, pageCount: location.pageCount)) {
                    EpubChapterPagesLeft(pagesLeft: left, short: true, color: pageColor.colors.number, height: stripHeight, isRightToLeft: rtl)
                }
            }.frame(height: stripHeight)
        }.allowsHitTesting(false)
    }
}
