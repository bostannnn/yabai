import Testing

struct DesignSystemRuleTest {
    @Test func `only content titles use AppScreenTitle`() throws {
        #expect(try UISourceRules.violations(.design).filter { $0.contains("title") }.isEmpty)
    }
    @Test func `no literal paddings or spacing in screen code`() throws {
        #expect(try UISourceRules.violations(.design).filter { $0.contains("padding") || $0.contains("spacing") }.isEmpty)
    }
    @Test func `no literal corner radii in screen code`() throws {
        #expect(try UISourceRules.violations(.design).filter { $0.contains("radius") }.isEmpty)
    }
    @Test func `literal counting reads whole calls across lines`() {
        let source = """
        view.padding(
            .leading, 20 + AppLayout.inset - 8
        ).padding(.horizontal, gutter)
        EdgeInsets(top: 12, leading: inset, bottom: inset, trailing: inset)
        RoundedRectangle(cornerRadius: 6)
        view.safeAreaInset(edge: .bottom) { content }.frame(width: 40)
        """
        #expect(UISourceRules.literalCount(in: source, calls: #"\b(?:padding|EdgeInsets)\s*\("#) == 3)
        #expect(UISourceRules.literalCount(in: source, calls: #"\bRoundedRectangle\s*\("#) == 1)
    }
    @Test func noLiteralColorsOrSystemFonts() throws {
        #expect(try UISourceRules.violations(.design).filter { $0.contains("color") || $0.contains("font") }.isEmpty)
    }
}
