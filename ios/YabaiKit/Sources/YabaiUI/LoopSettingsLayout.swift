import SwiftUI

/// Sizes of the settings pages and the first launch, from Loop.
public enum LoopSettingsLayout {
  /// A source's mark: its icon on a tile of its own colour.
  public static let sourceMark: CGFloat = 44
  /// A first-launch choice: tall enough to be the page's subject.
  public static let choiceMinHeight: CGFloat = 88
  /// The sign-in form, and every page of the first launch that is one column.
  public static let formWidth: CGFloat = 480
  /// The first launch's two columns together, what stands at their end, and the width that has room for them.
  public static let startWidth: CGFloat = 960
  public static let startActionsWidth: CGFloat = 440
  public static let startColumnsMinWidth: CGFloat = 840
  /// The covers that show what a source holds: a row on its page, a fan where they are the picture.
  public static let previewCoverWidth: CGFloat = 84
  public static let fanCoverWidth: CGFloat = 58
  public static let statementCoverWidth: CGFloat = 104
  /// The cover cache's ticks.
  public static let meterHeight: CGFloat = 24
  public static let meterGap: CGFloat = 3
  /// "3 pending", "Up to date": what the sync page is about.
  public static let state = LoopType.connectionTitle.adjusted(size: 34, lineHeight: 40)
  /// "34" of "34 of 36".
  public static let figure = LoopType.section.adjusted(size: 42, lineHeight: 52, weight: AppWeight.heavy)
}
