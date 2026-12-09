import Testing
@testable import YabaiUI

struct AppLayoutRuleTest {
    @Test func `the gutter is 16 on phones`() {
        // Medium/Expanded Kotlin assertions do not apply: the iPhone is always Compact.
        #expect(appGutter() == 16)
        #expect(DesignTokens.Spacing.gutter == 24)
    }
    @Test func `side sheets share one width`() {
        #expect(AppLayout.sheetWidth == DesignTokens.Spacing.sheetWidth)
        #expect(AppLayout.sheetWidth == 400)
    }
    @Test func `screens start their content at the kits content top not at a top of their own`() throws {
        #expect(try UISourceRules.violations(.layout).isEmpty)
    }
}
