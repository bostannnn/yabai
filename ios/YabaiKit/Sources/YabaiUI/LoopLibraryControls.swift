import SwiftUI

/// The action disc is shared by the toolbar buttons and the menu.
package struct ReadingAction: ViewModifier {
    package init() {}
    package func body(content: Content) -> some View {
        content.frame(width: AppLayout.iconTouchSize, height: AppLayout.iconTouchSize)
            .modifier(LoopReadingControl())
    }
}

/// A full ring communicates queue state. Exact progress is announced even when
/// several jobs share the same button. A failed queue gets a distinct glyph.
package struct LoopDownloadsButton: View {
    @Environment(\.loopColors) private var colors
    let activeCount: Int
    let progress: Float?
    let hasFailed: Bool
    let action: () -> Void

    package init(activeCount: Int, progress: Float?, hasFailed: Bool, action: @escaping () -> Void) {
        self.activeCount = activeCount
        self.progress = progress
        self.hasFailed = hasFailed
        self.action = action
    }

    var busy: Bool { activeCount > 0 }
    var failed: Bool { !busy && hasFailed }
    package var label: String {
        if busy { return "Downloads, \(activeCount) downloading" }
        return failed ? "Downloads, a download failed" : "Downloads"
    }
    var value: String {
        guard busy else { return "" }
        return progress?.formatted(.percent.precision(.fractionLength(0))) ?? "In progress"
    }

    package var body: some View {
        AppIconButton(failed ? .ErrorOutline : .Download, label: label, action: action)
            .overlay {
                if busy || failed {
                    Circle().strokeBorder(failed ? colors.danger : colors.action, lineWidth: 2)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .accessibilityValue(value)
    }
}

/// The backing ink is fixed across themes because a cover can contain any colour.
package enum LoopCoverMark: Equatable {
    case downloaded, finished, rating(String, description: String)

    var label: String {
        switch self {
        case .downloaded: "Downloaded"
        case .finished: "Read"
        case .rating(_, let description): description
        }
    }
}

package struct LoopCoverBadge: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    let mark: LoopCoverMark
    package init(_ mark: LoopCoverMark) { self.mark = mark }

    package var body: some View {
        let strong = colors.highContrast || contrast == .increased
        let shape = RoundedRectangle(cornerRadius: 6)
        HStack(spacing: 3) {
            switch mark {
            case .downloaded: AppIcon(.Download, size: 14)
            case .finished: AppIcon(.Check, size: 14)
            case .rating(let score, _):
                Text(score).font(.system(size: 12, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
                AppIcon(.Star, size: 12)
            }
        }
        .padding(.horizontal, 6).frame(height: 22)
        .foregroundStyle(.white)
        .background(LoopColors.rgb(0x0E1016).opacity(opaque || strong ? 1 : 0.875), in: shape)
        .overlay { if strong { shape.strokeBorder(.white, lineWidth: AppLayout.hairline) } }
        .accessibilityElement(children: .ignore).accessibilityLabel(mark.label)
    }
}

/// Keep additional native metadata opposite the leading mark. During selection
/// even the smallest grid then has independent space for a score and the check.
package struct LoopJacketMarks: ViewModifier {
    @Environment(\.loopColors) private var colors
    let comic: Bool
    let downloaded: Bool
    let finished: Bool
    let rating: LoopCoverMark?
    let selection: Bool?
    let bottomInset: CGFloat

    package init(comic: Bool, downloaded: Bool, finished: Bool, rating: LoopCoverMark?,
                 selection: Bool?, bottomInset: CGFloat = 0) {
        self.comic = comic
        self.downloaded = downloaded
        self.finished = finished
        self.rating = rating
        self.selection = selection
        self.bottomInset = bottomInset
    }

    package var reserveTop: Bool { leading != nil || selection != nil }
    package var reserveBottom: Bool { lower != nil }
    var leading: LoopCoverMark? {
        if downloaded { return .downloaded }
        if selection == nil, let rating { return rating }
        return finished ? .finished : nil
    }
    var lower: LoopCoverMark? {
        if downloaded || selection != nil {
            return rating ?? (downloaded && finished ? .finished : nil)
        }
        return nil
    }

    package func body(content: Content) -> some View {
        content.overlay {
            if leading != nil || lower != nil || selection != nil {
                GeometryReader { proxy in
                    let compact = proxy.size.width < 84
                    let small = proxy.size.width < 72
                    let gap: CGFloat = small ? 3 : 6
                    let offset: CGFloat = compact ? gap : 9
                    let diameter: CGFloat = small ? 22 : (compact ? 26 : 30)
                    ZStack {
                        if let leading {
                            LoopCoverBadge(leading)
                                .padding(gap)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        }
                        if let selection {
                            AppRoundCheck(checked: selection, size: diameter,
                                          ringColor: .onSurfaceSelected, ringBackdrop: .scrim)
                                .padding(offset)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        }
                        if let lower {
                            LoopCoverBadge(lower).padding(gap).padding(.bottom, bottomInset)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        }
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .modifier(LoopJacket(comic: comic))
        .overlay {
            if selection == true {
                AppCoverShape(comic: comic).stroke(colors.action, lineWidth: 3)
                    .padding(1.5).allowsHitTesting(false)
            }
        }
    }
}
