internal func librarySearchReadState(progress: ItemProgressSummary?) throws -> String? {
  guard let progress else { return nil }
  if progress.isComplete { return "Finished" }
  if progress.isJustStarted { return nil }
  return try progress.percentLabel + " read"
}
