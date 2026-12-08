import SwiftUI

/// Native NavigationStack owns transitions, Back and the interactive edge swipe on iPhone.
/// A scroll view retains system safe areas, scrolls underneath toolbar/tab glass, and ends 24 above it.
public struct AppScreenHost<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        AppBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: AppLayout.sectionGap) { content }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentMargins(.horizontal, AppLayout.gutter, for: .scrollContent)
            .contentMargins(.top, AppLayout.contentTop, for: .scrollContent)
            .contentMargins(.bottom, AppLayout.contentBottom, for: .scrollContent)
        }
    }
}
#Preview { KitPreview { AppScreenHost { AppSectionHeading("Your lists", count: "5"); AppPanel { Text("Reading order").padding(AppLayout.inset) } } } }
