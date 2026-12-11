import SwiftUI
import YabaiUI

public let LibraryBrowseTopBarSearchFieldTag = "library-search-field"
/// No top-bar container on iPhone. The search screen and shelf browser may host this field.
public struct LibraryBrowseTopBarSearchField<Trailing: View>: View {
    @Binding var query: String
    let autoFocus: Bool; let queryContentDescription: String; let placeholder: String
    let onClick: (() -> Void)?; let onSearch: (() -> Void)?; let trailing: Trailing
    public init(query: Binding<String>, autoFocus: Bool = false, queryContentDescription: String = "Library search query", placeholder: String = "Search",
                onClick: (() -> Void)? = nil, onSearch: (() -> Void)? = nil, @ViewBuilder trailingContent: () -> Trailing = { EmptyView() }) {
        _query = query; self.autoFocus = autoFocus; self.queryContentDescription = queryContentDescription; self.placeholder = placeholder
        self.onClick = onClick; self.onSearch = onSearch; trailing = trailingContent()
    }
    public var body: some View {
        AppSearchField(query: $query, placeholder: placeholder, height: AppLayout.barHeight, autoFocus: autoFocus,
                       contentDescription: queryContentDescription, onClick: onClick, onSearch: onSearch, trailingContent: { trailing })
            .accessibilityIdentifier(LibraryBrowseTopBarSearchFieldTag)
    }
}
