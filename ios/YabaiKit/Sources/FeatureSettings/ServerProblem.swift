import CoreModel
import SwiftUI
import YabaiUI

struct ServerProblem: Hashable, Sendable {
  let text: String
  let details: String?

  init(_ text: String, details: String? = nil) {
    self.text = text
    self.details = details
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.text, rhs.text) && lhs.details.map(textKey) == rhs.details.map(textKey)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(text))
    hasher.combine(details.map(textKey))
  }
}

func serverProblem(_ source: SourceType, _ message: String, signedIn: Bool, unreachable: Bool? = nil) -> ServerProblem {
  let signs = ["failed to connect", "unable to resolve host", "connection refused", "timeout", "timed out", "unreachable"]
  let lower = rootLower(message)
  guard unreachable ?? signs.contains(where: { lower.range(of: $0, options: .literal) != nil }) else {
    return ServerProblem(message)
  }
  let next = signedIn ? "Showing what's on this device." : "Check the address, and that the server is on."
  return ServerProblem("Can't reach \(source.displayName()). \(next)", details: message)
}

struct ServerProblemText: View {
  let problem: ServerProblem
  @Environment(\.loopColors) private var colors
  @State private var open = false

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text(problem.text).appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(colors.alert)
      if let details = problem.details {
        if open { SettingsPageLine(details, style: DesignTokens.Typography.bodySmall) }
        AppButton(open ? "Hide details" : "Details", kind: .text, horizontalPadding: .zero) { open.toggle() }.minimumTouchTarget()
      }
    }.onChange(of: problem) { open = false }
  }
}
