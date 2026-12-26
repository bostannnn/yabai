import SwiftUI

private enum EmptyMessageDefaults {
    static let width: CGFloat = 370
    static let title = LoopControlType.style(29, 800, -1.9).adjusted(lineHeight: 34)
    static let sentence = LoopControlType.style(15, 570, -0.2).adjusted(lineHeight: 23)
}

/// An empty result with a way back. First-use pages keep AppEmptyState.
public struct LoopEmptyMessage<Action: View>: View {
    @Environment(\.loopColors) private var colors
    private let title, sentence: String
    private let action: Action

    public init(_ title: String, body: String, @ViewBuilder action: () -> Action = { EmptyView() }) {
        self.title = title
        sentence = body
        self.action = action()
    }

    public var body: some View {
        VStack(spacing: AppLayout.headingGap) {
            Text(title).loopText(EmptyMessageDefaults.title, relativeTo: .title)
                .foregroundStyle(colors.onBackground).accessibilityAddTraits(.isHeader)
                .onAppear {
                    #if os(iOS)
                    AccessibilityNotification.Announcement(title).post()
                    #endif
                }
            Text(sentence).loopText(EmptyMessageDefaults.sentence).foregroundStyle(colors.muted)
            action
        }
        .multilineTextAlignment(.center).frame(maxWidth: EmptyMessageDefaults.width)
    }
}
