import Foundation
import Testing
@testable import YabaiUI

struct AppAnchoredCardPlacementTest {
    private let window = CGSize(width: 1200, height: 1900)
    private let card = CGSize(width: 380, height: 400)
    @Test("sits under the word, centred on it") func sitsUnderTheWordCentredOnIt() {
        #expect(placeAnchoredCard(anchor: CGRect(x: 500, y: 300, width: 100, height: 30), card: card, window: window, gutter: 24, gap: 12) == CGPoint(x: 360, y: 342))
    }
    @Test("goes over the word near the bottom of the page") func goesOverTheWordNearTheBottomOfThePage() {
        #expect(placeAnchoredCard(anchor: CGRect(x: 500, y: 1700, width: 100, height: 30), card: card, window: window, gutter: 24, gap: 12) == CGPoint(x: 360, y: 1288))
    }
    @Test("stays inside the gutter at the page edge") func staysInsideTheGutterAtThePageEdge() {
        #expect(placeAnchoredCard(anchor: CGRect(x: 0, y: 300, width: 40, height: 30), card: card, window: window, gutter: 24, gap: 12).x == 24)
    }
    @Test("centres without an anchor") func centresWithoutAnAnchor() {
        #expect(placeAnchoredCard(anchor: nil, card: card, window: window, gutter: 24, gap: 12) == CGPoint(x: 410, y: 750))
    }
    @Test func crampedWindowAndKotlinHalfRounding() {
        #expect(placeAnchoredCard(anchor: CGRect(x: 180, y: 200, width: 40, height: 20), card: card, window: CGSize(width: 400, height: 700), gutter: 16, gap: 12) == CGPoint(x: 16, y: 232))
        #expect(placeAnchoredCard(anchor: CGRect(x: 200, y: 0, width: 1, height: 0.5), card: CGSize(width: 100, height: 100), window: window, gutter: 16, gap: 12) == CGPoint(x: 151, y: 16))
        #expect(placeAnchoredCard(anchor: nil, card: CGSize(width: 101, height: 101), window: CGSize(width: 400, height: 700), gutter: 16, gap: 12) == CGPoint(x: 149, y: 299))
    }
}
