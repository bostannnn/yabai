internal let SettingsInlineChoiceControlsBreakpointDp = 640

internal struct SettingsAdaptiveLayout: Hashable, Sendable {
  internal var useInlineChoiceControls: Bool
  internal init(useInlineChoiceControls: Bool) {
    self.useInlineChoiceControls = useInlineChoiceControls
  }
}

internal func resolveSettingsAdaptiveLayout(widthDp: Int) -> SettingsAdaptiveLayout {
  SettingsAdaptiveLayout(useInlineChoiceControls: widthDp >= SettingsInlineChoiceControlsBreakpointDp)
}
