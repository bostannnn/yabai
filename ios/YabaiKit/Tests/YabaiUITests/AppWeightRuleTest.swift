import Testing
@testable import YabaiUI

struct AppWeightRuleTest {
    @Test func chromeUsesLoopWeights() throws {
        let violations = try UISourceRules.violations(.weights)
        #expect(violations.isEmpty, "\(violations.joined(separator: "\n"))")
        #expect([AppWeight.supporting, AppWeight.caption, AppWeight.strong, AppWeight.heading, AppWeight.heavy]
            == [510, 560, 690, 780, 800])
    }

    @Test func bookExceptionsDoNotExemptReaderChrome() {
        let path = "FeatureReaderEPUB/EpubNavigatorConfiguration+Readium.swift"
        let face = "weight: face.weight.lowerBound == face.weight.upperBound ? .standard(face.weight.lowerBound == 700 ? .bold : .normal) : .variable(face.weight)"
        #expect(UISourceRules.inspect(.weights, source: "CSSFontFace(\(face))", path: path).isEmpty)
        for file in [path, "YabaiUI/LoopReaderContents.swift", "FeatureReaderEPUB/EpubReaderPreferencesControls+Views.swift"] {
            let code = "Text(title).loopText(LoopReaderType.style(size, height, 700))"
            #expect(!UISourceRules.inspect(.weights, source: code, path: file).isEmpty)
        }
    }

    @Test func detectsOverridesInKitFeaturesAndApp() {
        for path in ["YabaiUI/Probe.swift", "FeatureReaderCore/Probe.swift", "Yabai/Probe.swift"] {
            for source in ["style(size, 600, -0.3)", "style(12.5, height, 700)",
                           "LoopControlType.style(12.5, 600, -0.3)", "LoopReaderType.style(size, 18, 700)",
                           "LoopReaderType.style(12.5, height, active() ? 510 : 400)",
                           "LoopControlType.style(size, (isActive() ? 600 : 510), -0.3)",
                           "style.adjusted(weight: isActive() ? 600 : 510)",
                           "style.adjusted(weight: 400)", "style.adjusted(weight:\n500)",
                           "style.adjusted(weight: selected ? 600 : 510)", "LoopReaderType.style(12, 16, 700)",
                           "Text(title).fontWeight(.semibold)", "Text(t).fontWeight(isNew ? .bold : .regular)", "Text(title).bold()", ".system(size: 12, weight: .regular)"] {
                #expect(!UISourceRules.inspect(.weights, source: source, path: path).isEmpty, "\(source)")
            }
            for source in ["LoopControlType.style(12.5, 650, -0.3)", "LoopReaderType.style(size, 18, AppWeight.strong)",
                           "style.adjusted(weight: isActive() ? 690 : 510).frame(width: 600)",
                           "style.adjusted(weight: 650)", "style.adjusted(weight: AppWeight.strong)",
                           "// weight: 500\nText(\"weight: 600\")", ".frame(width: 400)"] {
                #expect(UISourceRules.inspect(.weights, source: source, path: path).isEmpty)
            }
        }
    }
}
