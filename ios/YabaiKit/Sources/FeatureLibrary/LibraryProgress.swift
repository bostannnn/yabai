extension ItemProgressSummary {
  internal var isComplete: Bool { isFinished || fraction >= 0.999 }
  internal var hasStarted: Bool { fraction > 0 }
}
