import Testing
@testable import YabaiUI

struct AppTabBarTintTests {
    @Test func loopTabMatchesActiveSourceOutsidePaper() {
        for theme in DesignTokens.themes {
            if theme.id == .paper { continue }
            #expect(theme.loopTabTint == LoopColors.palettes[theme.id]?.action)
        }
    }

    @Test func tintUsesSelectedNavigationContent() {
        for theme in DesignTokens.themes {
            let expected = theme.kind == .character ? theme.colors.onPrimary : theme.colors.onPrimaryContainer
            #expect(theme.tabBarTint == expected, "\(theme.name)")
        }
    }
}
