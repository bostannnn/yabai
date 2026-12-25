import CoreModel
import FeatureNavigation
import SwiftUI
import YabaiUI

/// How a first-launch page fills the screen: in two columns where it is wide, and in the middle of its height.
struct SourceStartFrame: Equatable {
  var columns = false
  var height: CGFloat = 0
}

extension EnvironmentValues {
  @Entry var sourceStartFrame = SourceStartFrame()
}

/// The scrolling host of the first launch. A page is as tall as the screen, so a short one stands in its middle.
struct SourceStartHost<Content: View>: View {
  @ViewBuilder let content: () -> Content
  @Environment(\.verticalSizeClass) private var heightClass
  @Environment(\.dynamicTypeSize) private var textSize

  var body: some View {
    GeometryReader { proxy in
      let wide = heightClass == .compact || proxy.size.width >= LoopSettingsLayout.startColumnsMinWidth
      AppScreenHost(content: content)
        .environment(\.sourceStartFrame, SourceStartFrame(
          columns: wide && !textSize.isAccessibilitySize,
          height: max(0, proxy.size.height - AppLayout.contentTop - AppLayout.contentBottom)))
    }
  }
}

/// A page of the first launch: a `statement` that says where you are, and the `actions` that take you on. Where the
/// screen is wide they stand side by side in its middle; narrower they are one column, in the middle too unless it
/// holds a form (`startsAtTop`), which the keyboard would otherwise move.
struct SourceStartPage<Statement: View, Actions: View>: View {
  var startsAtTop = false
  @ViewBuilder let statement: () -> Statement
  @ViewBuilder let actions: () -> Actions
  @Environment(\.sourceStartFrame) private var frame

  var body: some View {
    let layout = frame.columns
      ? AnyLayout(HStackLayout(spacing: AppLayout.sectionGap * 2))
      : AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.sectionGap))
    layout {
      VStack(alignment: .leading, spacing: AppLayout.headingGap, content: statement)
        .frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .leading, spacing: AppLayout.headingGap, content: actions)
        .frame(maxWidth: frame.columns ? LoopSettingsLayout.startActionsWidth : .infinity, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .frame(maxWidth: frame.columns ? LoopSettingsLayout.startWidth : LoopSettingsLayout.formWidth)
    .frame(maxWidth: .infinity, minHeight: frame.height, alignment: startsAtTop && !frame.columns ? .top : .center)
  }
}

/// A statement's headline, with `accented` in the book face and its `accent` on the end.
struct SourceStartHeadline: View {
  let text: String
  var accented: String? = nil
  var accent: Color? = nil
  var style = LoopType.connectionTitle
  @Environment(\.loopColors) private var colors
  // A title's rate: at the rate of body text the largest size breaks "Connecting" in two.
  @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1
  /// Crimson reads smaller than Manrope at one size.
  private static let bookFaceScale: CGFloat = 1.08

  var body: some View {
    let book = LoopType.title.adjusted(size: style.size * Self.bookFaceScale)
    let ending = Text(accented ?? "").font(LoopType.scaled(book, by: scale).font).italic()
      .foregroundColor(accent ?? colors.action)
    Text("\(text)\(ending)")
      .loopText(style, naturalHeight: true, relativeTo: .largeTitle)
      .foregroundStyle(colors.onBackground)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.top, AppLayout.headingGap)
      .accessibilityAddTraits(.isHeader)
  }
}

/// Whose page this is, and what it says: "Kavita", then `status`, or "Connect to Kavita".
struct SourceHeading: View {
  let source: SourceType
  var status: String? = nil
  @Environment(\.loopColors) private var colors

  var body: some View {
    HStack(spacing: AppLayout.gridGap) {
      SourceMark(source)
      Text(source.displayName()).loopText(LoopType.action).foregroundStyle(colors.onBackground)
    }
    if let status {
      SourceStartHeadline(text: status)
    } else {
      SourceStartHeadline(
        text: "Connect to\n", accented: source.displayName(), accent: source.markColor(colors))
    }
  }
}

struct SourceStartLead: View {
  let text: String
  init(_ text: String) { self.text = text }
  @Environment(\.loopColors) private var colors
  var body: some View {
    Text(text).loopText(LoopType.synopsis).foregroundStyle(colors.muted)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}
