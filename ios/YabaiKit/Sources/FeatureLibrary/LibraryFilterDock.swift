import Foundation

/// Pure rules of the Android dock. The phone neither draws nor persists a dock.
public struct LibraryFilterDockState: Equatable, Codable, Sendable {
    public private(set) var open = false
    public private(set) var openRequest: Int32 = 0
    public private(set) var loaded = false
    public private(set) var changed = false
    public init() {}
    public enum Event: Sendable { case loaded(Bool), show, hide }
    /// A non-nil result is the value Android writes to library_filters/docked_open.
    @discardableResult public mutating func apply(_ event: Event) -> Bool? {
        switch event {
        case .loaded(let saved): if !changed { open = saved }; loaded = true; return nil
        case .show: openRequest &+= 1; return set(true)
        case .hide: return set(false)
        }
    }
    private mutating func set(_ value: Bool) -> Bool? {
        changed = true
        guard open != value else { return nil }
        open = value; return value
    }
}
