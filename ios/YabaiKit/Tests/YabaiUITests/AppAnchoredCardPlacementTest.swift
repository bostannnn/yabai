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
    @Test func selectionClearanceAppliesBeforeChoosingASide() {
        let clearance = AppAnchoredCardClearance(above: 56, below: 24)
        func position(_ y: CGFloat) -> CGFloat {
            placeAnchoredCard(anchor: CGRect(x: 500, y: y, width: 100, height: 30),
                              card: card, window: window, gutter: 24, gap: 12, clearance: clearance).y
        }
        #expect(position(300) == 366)
        #expect(position(1700) == 1232)
        // The card would fit below the words alone, but would cover the handles.
        #expect(position(1420) == 952)
    }
    @Test func aPhoneOnItsSidePutsTheCardBesideTheWord() {
        let phone = CGSize(width: 750, height: 380)
        let card = CGSize(width: 380, height: 200)
        let left = CGRect(x: 100, y: 180, width: 60, height: 20)
        let after = anchoredCardSide(anchor: left, window: phone, gutter: 16, gap: 12)
        #expect(after == AnchoredCardSide(after: true, room: 562))
        #expect(after?.place(anchor: left, card: card, window: phone, gutter: 16, gap: 12) == CGPoint(x: 172, y: 90))
        let right = CGRect(x: 600, y: 120, width: 60, height: 20)
        let before = anchoredCardSide(anchor: right, window: phone, gutter: 16, gap: 12)
        #expect(before == AnchoredCardSide(after: false, room: 572))
        #expect(before?.place(anchor: right, card: CGSize(width: 380, height: 260), window: phone, gutter: 16, gap: 12) == CGPoint(x: 208, y: 16))
        // A line of words leaves no side free, and a tall window has room under or over any word.
        #expect(anchoredCardSide(anchor: CGRect(x: 40, y: 180, width: 660, height: 20), window: phone, gutter: 16, gap: 12) == nil)
        #expect(anchoredCardSide(anchor: left, window: window, gutter: 24, gap: 12) == nil)
    }
    @Test func crampedWindowAndKotlinHalfRounding() {
        #expect(placeAnchoredCard(anchor: CGRect(x: 180, y: 200, width: 40, height: 20), card: card, window: CGSize(width: 400, height: 700), gutter: 16, gap: 12) == CGPoint(x: 16, y: 232))
        #expect(placeAnchoredCard(anchor: CGRect(x: 200, y: 0, width: 1, height: 0.5), card: CGSize(width: 100, height: 100), window: window, gutter: 16, gap: 12) == CGPoint(x: 151, y: 16))
        #expect(placeAnchoredCard(anchor: nil, card: CGSize(width: 101, height: 101), window: CGSize(width: 400, height: 700), gutter: 16, gap: 12) == CGPoint(x: 149, y: 299))
    }
}
