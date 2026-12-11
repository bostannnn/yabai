import SwiftUI

/// The reading-order number: white on black at 62%, independently of the current theme.
public struct AppListNumberBadge: View {
  let number: Int
  public init(_ number: Int) { self.number = number }
  public var body: some View {
    Text(String(number)).appTextStyle(DesignTokens.Typography.labelMedium).monospacedDigit()
      .foregroundStyle(Color.white).padding(.horizontal, 7).padding(.vertical, 2)
      .background(Color.black.opacity(0.62), in: Capsule())
  }
}
