internal let SettingsServerFormTwoColumnBreakpointDp = 560
internal let SettingsInlineChoiceControlsBreakpointDp = 640

internal struct SettingsAdaptiveLayout: Hashable, Sendable {
  internal var useTwoColumnServerForm: Bool
  internal var useInlineChoiceControls: Bool
  internal init(
    useTwoColumnServerForm: Bool,
    useInlineChoiceControls: Bool
  ) {
    self.useTwoColumnServerForm = useTwoColumnServerForm
    self.useInlineChoiceControls = useInlineChoiceControls
  }
}

internal func resolveSettingsAdaptiveLayout(widthDp: Int) -> SettingsAdaptiveLayout {
  SettingsAdaptiveLayout(
    useTwoColumnServerForm: widthDp >= SettingsServerFormTwoColumnBreakpointDp,
    useInlineChoiceControls: widthDp >= SettingsInlineChoiceControlsBreakpointDp)
}
