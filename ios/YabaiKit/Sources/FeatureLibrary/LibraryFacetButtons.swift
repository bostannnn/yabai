import CoreModel
import SwiftUI
import YabaiUI

struct LibraryFacetButtons: View {
    let options: [LibraryFilterChipOption]
    let state: LibraryFilterSheetState
    @Environment(\.loopColors) private var colors

    var body: some View {
        AppFlowRow {
            ForEach(options, id: \.key) { option in
                let ink = colors.filterInk(selected: option.selected)
                AppCoverButton(option.spokenLabel, action: { state.apply(option.toggled) }) {
                    HStack(spacing: AppLayout.countGap) {
                        if option.selected { AppIcon(.Check, size: AppLayout.smallIcon) }
                        Text(option.label).loopText(LoopType.caption)
                        if let count = option.count {
                            Text(appCount(Int32(clamping: count))).loopText(LoopType.caption)
                                .monospacedDigit().foregroundStyle(ink.count)
                        }
                    }
                    .foregroundStyle(ink.label)
                    .padding(.horizontal, AppLayout.controlInset)
                    .frame(minHeight: AppLayout.chipHeight)
                    .background(option.selected ? ink.background : colors.onBackground.opacity(0.07),
                                in: RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusInner))
                    .frame(minHeight: AppLayout.iconTouchSize)
                }.accessibilityAddTraits(option.selected ? .isSelected : [])
                .disabled(!option.available).opacity(option.available ? 1 : 0.38)
            }
        }.padding(.horizontal, AppLayout.inset)
    }
}

struct LibraryGenreGrid: View {
    let state: LibraryFilterSheetState
    let covers: LibraryFilterSeriesCovers?
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let options = state.options(.Genre, limit: LibraryFilterPanel.Genre.topChipLimit)
        let count = state.valueCount(.Genre)
        HStack {
            Text(LibraryFilterPanel.Genre.label).loopText(LoopType.action).accessibilityAddTraits(.isHeader)
            Spacer()
            if count > options.count {
                AppTextButton("All " + appCount(Int32(clamping: count))) { state.push(.Genre) }
            }
        }.padding(.horizontal, AppLayout.inset).frame(minHeight: AppLayout.iconTouchSize)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap),
                                 count: textSize > .large ? 1 : 2), spacing: AppLayout.smallGap) {
            ForEach(options, id: \.key) { option in
                let ink = colors.filterInk(selected: option.selected)
                AppCoverButton(option.spokenLabel, action: { state.apply(option.toggled) }) {
                    HStack(spacing: AppLayout.headingGap) {
                        if let covers, let book = covers.genreCover(option.label) {
                            ResolvedLibraryCover(item: book, coverImageUrlProvider: covers.coverImageUrlProvider,
                                                 imageVariant: .ShelfRow, showReadBadge: false)
                                .frame(width: AppLayout.icon, height: AppLayout.chipHeight).accessibilityHidden(true)
                        }
                        Text(option.label).loopText(LoopType.caption)
                            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                        if option.selected { AppIcon(.Check, size: AppLayout.smallIcon) }
                        if let count = option.count {
                            Text(appCount(Int32(clamping: count))).loopText(LoopType.caption)
                                .foregroundStyle(ink.count).monospacedDigit()
                        }
                    }
                    .padding(.horizontal, AppLayout.smallGap)
                    .frame(minHeight: AppLayout.iconTouchSize)
                    .foregroundStyle(ink.label)
                    .background(ink.background,
                                in: RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusInner))
                }.accessibilityAddTraits(option.selected ? .isSelected : [])
            }
        }.padding(.horizontal, AppLayout.inset)
    }
}

private extension LibraryFilterChipOption {
    var spokenLabel: String { label + (count.map { ", " + appCount(Int32(clamping: $0)) } ?? "") }
}
