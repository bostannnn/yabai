import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct SettingsLayoutTest {
  @Test(
    "only expanded windows keep the hub beside the page",
    .disabled("No window size classes on the phone; pages always push over the hub."))
  func test1() {

  }
  @Test(
    "tablet portrait on the emulator stacks and landscape keeps the side pane",
    .disabled("No window size classes on the phone; pages always push over the hub."))
  func test2() {

  }
  @Test("wide forms use two columns and inline choice controls")
  func test3() {
    let layout = resolveSettingsAdaptiveLayout(widthDp: 760)
    #expect(layout.useTwoColumnServerForm)
    #expect(layout.useInlineChoiceControls)
  }
  @Test("narrow forms stack their fields and choices")
  func test4() {
    let layout = resolveSettingsAdaptiveLayout(widthDp: 419)
    #expect(!layout.useTwoColumnServerForm)
    #expect(!layout.useInlineChoiceControls)
  }
  @Test("a column too narrow for both choices in words stacks them")
  func test5() {
    #expect(!resolveSettingsAdaptiveLayout(widthDp: 600).useInlineChoiceControls)
    #expect(resolveSettingsAdaptiveLayout(widthDp: 640).useInlineChoiceControls)
  }
}
