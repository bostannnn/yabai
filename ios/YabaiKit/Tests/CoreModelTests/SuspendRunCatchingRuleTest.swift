import Testing

struct SuspendRunCatchingRuleTest {
  @Test(
    "no runCatching inside suspend code",
    .disabled(
      "Kotlin source-scanning rule across Android modules; Swift cancellation behavior is tested in SwiftParityTests."
    ))
  func noRunCatchingInsideSuspendCode() {}

  @Test(
    "the scanner finds runCatching in suspend functions and coroutine blocks only",
    .disabled("Tests the Kotlin syntax scanner, which has no Swift runtime equivalent."))
  func scannerFindsRunCatchingInSuspendCode() {}
}
