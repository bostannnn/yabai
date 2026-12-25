internal func themeTileGroups(_ options: [ThemeMode]) -> [(String, [ThemeMode])] {
  [
    ("Device", options.filter(\.followsDevice)),
    ("Dark", options.filter(\.isDark)),
    ("Light", options.filter { !$0.isDark && !$0.followsDevice }),
  ].filter { !$0.1.isEmpty }
}
