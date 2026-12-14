internal func themeTileGroups(_ options: [ThemeMode]) -> [(String, [ThemeMode])] {
  [
    ("Device", options.filter(\.followsDevice)),
    ("Light", options.filter { !$0.isDark && !$0.followsDevice }),
    ("Dark", options.filter(\.isDark)),
  ].filter { !$0.1.isEmpty }
}
