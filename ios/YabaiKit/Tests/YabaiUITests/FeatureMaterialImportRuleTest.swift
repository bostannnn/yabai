import Testing

struct FeatureMaterialImportRuleTest {
    @Test func `feature and app main sources use the component kit instead of raw controls`() throws {
        #expect(try UISourceRules.violations(.components).isEmpty)
    }
}
