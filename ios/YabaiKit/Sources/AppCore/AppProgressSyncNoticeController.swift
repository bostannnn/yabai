public func progressPushWarningMessage(sourceLabel: String, failures: [any Error]) -> String? {
  guard let first = failures.first else { return nil }
  // The sync itself worked; what didn't upload stays queued for the next one.
  return "Some changes didn't upload to \(sourceLabel) and will go with the next sync "
    + "(\(first.userFacingMessage()))."
}
