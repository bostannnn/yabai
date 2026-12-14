import SwiftUI
import Testing
@testable import YabaiUI

struct EpubPanelExpansionAddedTest {
    @Test("Added: Contents can expand to full height, preserving default phone sizing")
    func addedExpandedPhonePanel() {
        let phone = CGSize(width: 393, height: 852)
        let collapsed = appFloatingPanelFrame(container: phone, contentHeight: 852)
        let expanded = appFloatingPanelFrame(container: phone, contentHeight: 852, expanded: true)
        #expect(abs(collapsed.height - 596.4) < 0.001)
        #expect(expanded == CGRect(origin: .zero, size: phone))
        #expect(appFloatingPanelExpanded(current: false, translation: -49))
        #expect(!appFloatingPanelExpanded(current: false, translation: -48))
        #expect(!appFloatingPanelExpanded(current: true, translation: 49))
        let landscape = appFloatingPanelFrame(container: .init(width: 852, height: 393), contentHeight: 393, topBarInset: 56, expanded: true)
        #expect(landscape == CGRect(x: 492, y: 56, width: 360, height: 337))
    }
}
