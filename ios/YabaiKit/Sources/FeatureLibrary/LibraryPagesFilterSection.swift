import CoreModel
import Observation

@MainActor @Observable public final class LibraryPagesFilterState {
    public private(set) var range: LibraryPageRange?
    public private(set) var histogram: LibraryPageHistogram
    public private(set) var dragPositions: ClosedRange<Float>?
    public private(set) var fromText: String
    public private(set) var toText: String
    public private(set) var fromFocused = false
    public private(set) var toFocused = false
    @ObservationIgnored public var onRangeChanged: (LibraryPageRange?) -> Void
    public init(range: LibraryPageRange? = nil, histogram: LibraryPageHistogram = .init(), onRangeChanged: @escaping (LibraryPageRange?) -> Void = { _ in }) {
        self.range = range; self.histogram = histogram; fromText = range?.min.map(String.init) ?? ""; toText = range?.max.map(String.init) ?? ""
        self.onRangeChanged = onRangeChanged
    }
    public var positions: ClosedRange<Float> { dragPositions ?? libraryPageSliderPositions(range: range) }
    public var shownRange: LibraryPageRange? { dragPositions.flatMap { try? libraryPageRangeAt(positions: $0, current: range) } ?? range }
    public var label: String { libraryPageRangeText(range: shownRange) }
    var highlighted: LibraryPageBarRange { libraryPageHighlightedBars(positions: positions) }
    public var showUnknown: Bool { histogram.unknown > 0 || range?.includeUnknown == true }
    public func update(range: LibraryPageRange?, histogram: LibraryPageHistogram) {
        if self.range != range {
            let previous = shownRange
            self.range = range; dragPositions = nil; syncText(previous: previous)
        }
        self.histogram = histogram
    }
    private func syncText(previous: LibraryPageRange?) {
        // Each Kotlin field remembers its own bound, so changing the other bound keeps its draft.
        if previous?.min != shownRange?.min { fromText = shownRange?.min.map(String.init) ?? "" }
        if previous?.max != shownRange?.max { toText = shownRange?.max.map(String.init) ?? "" }
    }
    public func drag(_ moved: ClosedRange<Float>) throws {
        let previous = shownRange
        dragPositions = try snapLibraryPagePositions(current: positions, moved: moved); syncText(previous: previous)
    }
    public func cancelDrag() {
        guard dragPositions != nil else { return }
        let previous = shownRange
        dragPositions = nil
        syncText(previous: previous)
    }
    var typing: Bool { fromFocused || toFocused }
    var unknownLabel: String { "Include unknown length, " + libraryUnknownLengthText(count: histogram.unknown) }
    public func finishDrag() throws {
        guard let dragPositions else { return }
        let picked = try libraryPageRangeAt(positions: dragPositions, current: range)
        if picked != range { onRangeChanged(picked) } else { cancelDrag() }
    }
    public func setText(_ text: String, upper: Bool) { if upper { toText = libraryPageBoundInput(text: text) } else { fromText = libraryPageBoundInput(text: text) } }
    public func focus(_ value: Bool, upper: Bool) {
        let was = upper ? toFocused : fromFocused
        if upper { toFocused = value } else { fromFocused = value }
        if was && !value { commit(upper: upper) }
    }
    public func commit(upper: Bool) {
        let typed = parseLibraryPageBound(text: upper ? toText : fromText)
        guard typed != (upper ? shownRange?.max : shownRange?.min) else { return }
        onRangeChanged(libraryPageRange(min: upper ? range?.min : typed, max: upper ? typed : range?.max, includeUnknown: range?.includeUnknown ?? false))
    }
    public func setIncludeUnknown(_ value: Bool) {
        guard let range else { return }
        let next = range.copy { $0.includeUnknown = value }
        onRangeChanged(next.keepsEverything ? nil : next)
    }
}
