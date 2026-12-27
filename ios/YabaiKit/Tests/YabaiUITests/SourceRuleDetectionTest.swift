import Foundation
import Testing

struct SourceRuleDetectionTest {
    @Test(arguments: ["FeatureProbe", "FeatureDownloads", "FeatureTranslation"])
    func plantedFilesAreDetectedAndRemoved(targetName: String) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let target = root.appendingPathComponent(targetName)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = target.appendingPathComponent("Probe.swift")
        let samples: [(UISourceRules.Rule, String)] = [
            (.layout, "let top = AppLayout.contentTop + 4"),
            (.design, "Text(\"Hello\").padding(20)"),
            (.components, "Image(systemName: \"star\")")
        ]
        for (rule, source) in samples {
            try source.write(to: file, atomically: true, encoding: .utf8)
            #expect(try UISourceRules.violations(rule, root: root).count == 1)
            try FileManager.default.removeItem(at: file)
            #expect(try UISourceRules.violations(rule, root: root).isEmpty)
        }
    }
    @Test func allRulesScanTheAppAlongsidePackageFeatures() throws {
        let ios = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sources = ios.appendingPathComponent("YabaiKit/Sources")
        let app = ios.appendingPathComponent("Yabai")
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: ios) }
        // A checkout without an app target is valid.
        for rule in UISourceRules.Rule.allCases { #expect(try UISourceRules.violations(rule, root: sources).isEmpty) }
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        let file = app.appendingPathComponent("Probe.swift")
        for (rule, source) in [(UISourceRules.Rule.layout, "let top = AppLayout.contentTop + 4"),
                               (.design, "Text(\"x\").padding(20)"),
                               (.components, "Image(systemName: \"star\")")] {
            try source.write(to: file, atomically: true, encoding: .utf8)
            #expect(try UISourceRules.violations(rule, root: sources).count == 1)
            try FileManager.default.removeItem(at: file)
            #expect(try UISourceRules.violations(rule, root: sources).isEmpty)
        }
    }
    @Test func ruleVariantsCannotHideInMultilineCalls() {
        let samples: [(UISourceRules.Rule, String)] = [
            (.layout, "let top = 4 + AppLayout.contentTop"),
            (.design, "Text(\"x\").padding(\n .top, 12\n)"),
            (.design, "HStack(spacing: 8) { content }"),
            (.design, "RoundedRectangle(cornerRadius: 8)"),
            (.design, "Text(\"x\").font(.system(size: 12))"),
            (.design, "Text(\"x\").foregroundStyle(.red)"),
            (.components, "content.navigationDestination(\n isPresented: open\n) { Page() }"),
            (.components, "view\n  .task(\n id: state.revision) { load() }"),
            (.design, "AppScreenTitle(\"Settings\")"),
            (.components, "SwiftUI.Button { save() } label: { Text(\"Save\") }"),
            (.components, "Image(\n systemName: \"star\")"),
            (.components, "view.sheet(isPresented: $show) { body }")
        ]
        for (rule, source) in samples { #expect(!UISourceRules.inspect(rule, source: source, path: "FeatureProbe/Probe.swift").isEmpty) }
        #expect(UISourceRules.inspect(.design, source: "// .padding(20)\nText(\".padding(20)\").padding(AppLayout.inset)", path: "FeatureProbe/Probe.swift").isEmpty)
        #expect(UISourceRules.inspect(.design, source: "AppScreenTitle(title)", path: "FeatureLibrary/LibraryHeader.swift").isEmpty)
    }
}
