import SwiftUI

/// A value's tap and optional sort action are exclusive, including through accessibility.
struct AppValueAction<Label: View>: View {
    let onClick: () -> Void
    let onLongClick: (() -> Void)?
    let label: Label
    init(onClick: @escaping () -> Void, onLongClick: (() -> Void)? = nil, @ViewBuilder label: () -> Label) {
        self.onClick = onClick; self.onLongClick = onLongClick; self.label = label()
    }
    var body: some View {
        if let onLongClick {
            label.contentShape(Rectangle())
                .gesture(LongPressGesture().exclusively(before: TapGesture()).onEnded { event in
                    switch event { case .first: onLongClick(); case .second: onClick() }
                })
                .modifier(AppGestureKeys(activate: onClick, alternate: onLongClick))
                .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                .accessibilityAction { onClick() }
                .accessibilityAction(named: Text("Sort tag"), onLongClick)
        } else {
            Button(action: onClick) { label }.buttonStyle(.plain)
        }
    }
}
