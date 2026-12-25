import SwiftUI

/// Measured in the Loop multi-select stage. The header includes its top safe-area clearance.
package enum LoopSelectionLayout {
    package static let inset: CGFloat = 19
    package static let actionGap: CGFloat = 18
    package static let footerInset: CGFloat = 13
    package static let headerHeight: CGFloat = 62
}

/// Loop’s empty Library and connection retry controls.
package enum LoopRecoveryLayout {
    package static let title = LoopControlType.style(29, AppWeight.heavy, -1.9).adjusted(lineHeight: 33)
    package static let message = LoopControlType.style(15, 570, -0.2).adjusted(lineHeight: 23)
    package static let status = LoopControlType.style(15, 780, -0.3)
    package static let statusRadius: CGFloat = 14
    package static let statusInset: CGFloat = 14
    package static let statusHeight: CGFloat = 38
    package static let primaryWidth: CGFloat = 370
    package static let secondaryWidth: CGFloat = 404
    package static let actionHeight: CGFloat = 52
    package static let actionGap: CGFloat = 24
    package static let headingGap: CGFloat = 9
}

/// The action disc is shared by the toolbar buttons and the menu.
package struct ReadingAction: ViewModifier {
    let size: CGFloat
    let active: Bool
    package init(shelf: Bool = false, active: Bool = false) {
        size = shelf ? 42 : 41
        self.active = active
    }
    package func body(content: Content) -> some View {
        content.environment(\.loopMastButton, true)
            .frame(width: AppLayout.iconTouchSize, height: AppLayout.iconTouchSize)
            .modifier(LoopReadingControl(size: size, active: active))
            .fixedSize().layoutPriority(1)
    }
}

/// In Graphite, the rendered mast uses the same face for every queue state.
/// Keep the changing count, progress and failures available to assistive technology.
package struct LoopDownloadsButton: View {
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
        let status = progress?.formatted(.percent.precision(.fractionLength(0))) ?? "In progress"
        return hasFailed ? "\(status), a download failed" : status
    }

    package var body: some View {
        AppIconButton(.Download, label: label, action: action).accessibilityValue(value)
    }
}

/// The backing ink is fixed across themes because a cover can contain any colour.
package enum LoopCoverMark: Equatable {
    case downloaded, issues(Int), rating(String, description: String)

    var label: String {
        switch self {
        case .downloaded: "Downloaded"
        case .issues(let count): "\(count) issues"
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
        let text: String = switch mark {
        case .downloaded: "↓"
        case .issues(let count): "\(count) issues"
        case .rating(let score, _): "\(score) ★"
        }
        Text(text)
            .font(DesignTokens.Typography.bodySmall.font).frame(height: 13.2)
            .lineLimit(1).minimumScaleFactor(0.75)
            .padding(.horizontal, 6).padding(.vertical, 4)
            .foregroundStyle(.white)
            .background(LoopColors.rgb(0x0E1016).opacity(opaque || strong ? 1 : 0.875), in: shape)
            .overlay { if strong { shape.strokeBorder(.white, lineWidth: AppLayout.hairline) } }
            .accessibilityElement(children: .ignore).accessibilityLabel(mark.label)
    }
}

/// Grid marks are mutually exclusive. VoiceOver gets every state from
/// LibraryCoverActionCard, including unscored reads and local downloads.
package struct LoopJacketMarks: ViewModifier {
    @Environment(\.loopColors) private var colors
    let comic: Bool
    let selection: Bool?
    let leading: LoopCoverMark?

    package init(comic: Bool, downloaded: Bool, finished: Bool, rating: LoopCoverMark?,
                 selection: Bool?, issueCount: Int? = nil) {
        self.comic = comic
        self.selection = selection
        if selection != nil { leading = nil }
        else if let issueCount, issueCount > 1 { leading = .issues(issueCount) }
        else if downloaded { leading = .downloaded }
        else if finished { leading = rating }
        else { leading = nil }
    }

    package var reserveTop: Bool { leading != nil || selection != nil }
    package func body(content: Content) -> some View {
        content
            .overlay(alignment: .topLeading) {
                if let leading { LoopCoverBadge(leading).padding(6).allowsHitTesting(false) }
            }
            .overlay(alignment: .topTrailing) {
                if let selection {
                    AppRoundCheck(checked: selection, size: 30, overCover: true)
                        .padding(9).allowsHitTesting(false)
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
