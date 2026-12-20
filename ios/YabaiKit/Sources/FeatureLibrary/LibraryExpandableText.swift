import CoreModel
import Observation
import SwiftUI
import YabaiUI

public struct LibraryExpandableTextSavedState: Codable, Equatable, Sendable {
  public var expanded: Bool
  public init(expanded: Bool = false) { self.expanded = expanded }
}

@MainActor @Observable public final class LibraryExpandableTextState {
  public private(set) var text: String
  public var saved: LibraryExpandableTextSavedState
  public private(set) var overflows = false
  public static let collapsedLines = 4
  public init(text: String, saved: LibraryExpandableTextSavedState = .init()) {
    self.text = text; self.saved = saved
  }
  public var showsToggle: Bool { overflows || saved.expanded }
  public var toggleLabel: String { saved.expanded ? "Less" : "More" }
  public func update(_ text: String) {
    guard !textEquals(self.text, text) else { return }
    self.text = text; saved = .init(); overflows = false
  }
  public func measured(lineCount: Int, limit: Int = LibraryExpandableTextState.collapsedLines) {
    if !saved.expanded { overflows = lineCount > limit }
  }
  public func toggle() { if showsToggle { saved.expanded.toggle() } }
}

public struct LibraryExpandableText: View {
  @Environment(\.appTheme) private var theme
  let state: LibraryExpandableTextState
  let horizontalPadding: CGFloat
  let style: AppTextStyle
  private var limit: Int { style == LoopBookLayout.synopsis ? 7 : LibraryExpandableTextState.collapsedLines }
  @ScaledMetric private var scale: CGFloat = 1
  public init(state: LibraryExpandableTextState, horizontalPadding: CGFloat = .zero, style: AppTextStyle = DesignTokens.Typography.bodyMedium) {
    self.style = style
    self.state = state; self.horizontalPadding = horizontalPadding
  }
  public var body: some View {
    let factor = style == LoopType.synopsis || style == LoopBookLayout.synopsis ? scale : 1
    let measured = LoopType.scaled(style, by: factor)
    VStack(alignment: .leading, spacing: .zero) {
      Text(state.text).appTextStyle(measured).foregroundStyle(theme.colors[.onSurface].color)
        .lineLimit(state.saved.expanded ? nil : limit)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
          state.measured(lineCount: appMeasuredTextLines(state.text, style: measured, width: width).count, limit: limit)
        }
        .padding(.horizontal, horizontalPadding)
      if state.showsToggle {
        AppTextButton(state.toggleLabel, action: state.toggle)
          .offset(x: horizontalPadding - AppLayout.controlInset)
      } else { Spacer().frame(height: AppLayout.headingGap) }
    }.id(textKey(state.text)).id(factor)
  }
}
