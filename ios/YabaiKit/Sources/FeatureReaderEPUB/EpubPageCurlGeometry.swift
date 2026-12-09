import FeatureReaderCore

func resolveEpubPageCurlTurn(_ viewBounds: ReaderIntRect, twoPageSpread: Bool, rightToLeft: Bool, target: PageCurlTarget) -> PageCurlTurn? {
    if viewBounds.isEmpty { return nil }
    if !twoPageSpread {
        return buildPageCurlTurn(target: target, paperBounds: viewBounds, bookBounds: viewBounds, outward: rightToLeft ? -1 : 1, follow: target == .Next ? .Edge : .Fold, backIsFacingPage: false)
    }
    let middle = viewBounds.left + viewBounds.width / 2
    let turnsRightHalf = (target == .Next) != rightToLeft
    let paper = ReaderIntRect(left: turnsRightHalf ? middle : viewBounds.left, top: viewBounds.top, right: turnsRightHalf ? viewBounds.right : middle, bottom: viewBounds.bottom)
    return buildPageCurlTurn(target: target, paperBounds: paper, bookBounds: viewBounds, outward: turnsRightHalf ? 1 : -1, follow: .Edge, backIsFacingPage: true)
}
