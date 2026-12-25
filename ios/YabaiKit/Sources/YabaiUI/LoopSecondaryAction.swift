import SwiftUI

/// The quiet action under a page's primary one: words alone, over the same width.
public struct LoopSecondaryAction: View {
  let label: String
  let destructive: Bool
  let action: () -> Void
  @Environment(\.loopColors) private var colors

  public init(_ label: String, destructive: Bool = false, action: @escaping () -> Void) {
    self.label = label
    self.destructive = destructive
    self.action = action
  }

  public var body: some View {
    AppTextButton(label, destructive: destructive, contentColor: destructive ? colors.danger : nil, action: action)
      .environment(\.appButtonFullWidth, true)
      .frame(minHeight: AppLayout.minimumTouch)
  }
}
