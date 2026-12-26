import SwiftUI
import YabaiUI

struct LibraryFilterFoot: View {
    @Environment(\.dynamicTypeSize) private var size
    let label: String
    var icon: AppIcons = .Check
    var enabled = true
    let primary: () -> Void
    var quietLabel = "Save as list"
    var quiet: (() -> Void)?

    var body: some View {
        let button = LoopPrimaryAction(label, icon: icon, enabled: enabled, action: primary)
        if let quiet {
            if size > .large {
                VStack(spacing: AppLayout.headingGap) {
                    button
                    LoopSecondaryAction(quietLabel, action: quiet)
                }
            } else {
                HStack(spacing: AppLayout.headingGap) {
                    LoopSecondaryAction(quietLabel, action: quiet).fixedSize(horizontal: true, vertical: false)
                    button
                }
            }
        } else {
            button
        }
    }
}
