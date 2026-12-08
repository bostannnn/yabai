import SwiftUI

/// Character is derived from the generated theme, never from a second list of theme names.
public struct UnifiedReaderThemeCharacter: Equatable, Hashable, Sendable {
    public let groundPattern: AppGroundPattern
    public let labelColor: AppRGBA
    public let barEdgeColor: AppRGBA
    public let accentSelection: Bool
    public init(theme: AppTheme) {
        groundPattern = theme.groundPattern
        labelColor = theme.colors[.labelAccent]
        barEdgeColor = theme.colors[.barEdge]
        accentSelection = theme.kind == .character
    }
}
public extension AppTheme {
    var character: UnifiedReaderThemeCharacter { .init(theme: self) }
    var navigationSelectedToken: AppColorToken { kind == .character ? .primary : .primaryContainer }
    var navigationSelectedContentToken: AppColorToken { kind == .character ? .onPrimary : .onPrimaryContainer }
}
#Preview { KitPreview { AppSectionHeading("A character's accent", count: "8") } }
