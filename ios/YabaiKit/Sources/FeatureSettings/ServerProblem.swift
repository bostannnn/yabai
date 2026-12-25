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

/// A server that doesn't answer is said plainly: what still works when `signedIn`, what to check when not. `next` says
/// it another way where neither fits. A server that answers with a fault of its own (5xx: it is starting, or stands
/// behind a proxy that can't find it) is said the same way. Any other answer (a wrong password, say) already names its
/// cause and is shown as it is.
func serverProblem(
  _ source: SourceType, _ message: String, signedIn: Bool, unreachable: Bool? = nil, next: String? = nil
) -> ServerProblem {
  let signs = [
    "failed to connect", "unable to resolve host", "connection refused", "timeout", "timed out", "unreachable",
    "unexpected end of stream", "connection reset", "connection was lost",
  ]
  let lower = rootLower(message)
  let next = next ?? (signedIn ? "Showing what's on this device." : "Check the address, and that the server is on.")
  if unreachable ?? signs.contains(where: { lower.range(of: $0, options: .literal) != nil }) {
    return ServerProblem("Can't reach \(source.displayName()). \(next)", details: message)
  }
  if message.range(of: "\\(5[0-9][0-9]\\b", options: .regularExpression) != nil {
    return ServerProblem("\(source.displayName()) isn't working right now. \(next)", details: message)
  }
  return ServerProblem(message)
}

/// Why the uploads wait: a server that doesn't answer in plain words, any other answer as it came.
func uploadProblem(_ source: SourceType?, _ error: String) -> ServerProblem {
  guard let source else { return ServerProblem(error) }
  return serverProblem(source, error, signedIn: true, next: "Uploads wait here until it answers.")
}

struct ServerProblemText: View {
  let problem: ServerProblem
  /// On the first launch the problem is the page's own line under its headline.
  var lead = false
  @Environment(\.loopColors) private var colors
  @State private var open = false

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      if lead {
        SourceStartLead(problem.text)
      } else {
        Text(problem.text).appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(colors.alert)
      }
      if let details = problem.details {
        if open { SettingsPageLine(details, style: DesignTokens.Typography.bodySmall) }
        AppButton(open ? "Hide details" : "Details", kind: .text, horizontalPadding: .zero) { open.toggle() }.minimumTouchTarget()
      }
    }.onChange(of: problem) { open = false }
  }
}
