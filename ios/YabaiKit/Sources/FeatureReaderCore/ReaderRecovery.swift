import CoreModel
import SwiftUI
import YabaiUI

struct ReaderRecoveryAction {
  let label: String
  var enabled = true
  let perform: () -> Void
}

private enum RecoveryLayout {
  static let expanded: CGFloat = 840
  static let bookColumn: CGFloat = 280
  static let cover: CGFloat = 132
  static let wideCover: CGFloat = 184
  static let heading = AppMaterialTypography.headlineMedium.adjusted(lineHeight: 34, weight: AppWeight.heading)
  static let wideHeading = heading.adjusted(size: 34, lineHeight: 40)
  static let reason = DesignTokens.Typography.bodyLarge.adjusted(size: 15, lineHeight: 22)
}

struct ReaderRecovery: View {
  @Environment(\.loopColors) private var colors
  #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var short: Bool { verticalSizeClass == .compact }
  #else
    private var short: Bool { false }
  #endif

  let item: ReadableItem
  let failure: ReaderOpenFailure
  let downloaded: Bool
  let cover: ((ReadableItem) -> AnyView)?
  let primary: ReaderRecoveryAction?
  let onBack: () -> Void

  var body: some View {
    GeometryReader { window in
      let expanded = window.size.width >= RecoveryLayout.expanded
      let gutter = expanded ? DesignTokens.Spacing.gutter : AppLayout.gutter
      VStack(alignment: .leading, spacing: .zero) {
        HStack(spacing: AppLayout.headingGap) {
          LoopRoundButton("left", label: "Back", action: onBack)
          Text("Reader").loopText(DesignTokens.Typography.rowTitle.adjusted(weight: AppWeight.heading))
        }
        .padding(.horizontal, gutter)
        .padding(.vertical, AppLayout.contentTop)
        GeometryReader { space in
          ScrollView {
            Group {
              if short || expanded {
                HStack(spacing: expanded ? AppLayout.sectionGap * 3 : AppLayout.sectionGap) {
                  book(width: short ? RecoveryLayout.cover : RecoveryLayout.wideCover)
                    .frame(width: RecoveryLayout.bookColumn)
                  words(centred: false)
                }
              } else {
                VStack(spacing: AppLayout.sectionGap) {
                  book(width: RecoveryLayout.cover)
                  words(centred: true)
                }.frame(maxWidth: AppLayout.actionMaxWidth)
              }
            }
            .padding(.horizontal, gutter)
            // Balance the header while the content fits. Let longer copy scroll below it.
            .padding(.bottom, max(.zero, window.size.height - space.size.height))
            .frame(maxWidth: .infinity, minHeight: space.size.height)
          }.scrollBounceBehavior(.basedOnSize)
        }
      }
    }
    .foregroundStyle(colors.onBackground)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier(ReaderErrorTag)
  }

  private func book(width: CGFloat) -> some View {
    VStack(spacing: .zero) {
      if let cover {
        cover(item)
          .frame(width: width, height: width * 1.5)
          .clipShape(RoundedRectangle(cornerRadius: ReaderOpeningDefaults.coverRadius))
          .shadow(color: AppBookType.coverShadow, radius: ReaderOpeningDefaults.coverShadow)
          .accessibilityHidden(true)
      } else {
        AppEmptyStateBooks(background: colors.background)
      }
      Text(item.libraryPrimaryText()).loopText(LoopType.compactTitle)
        .padding(.top, AppLayout.gridGap)
      Text([item.librarySecondaryText(), item.format.rawValue].compactMap { $0 }.joined(separator: " · "))
        .loopText(LoopType.sourceDescription)
        .foregroundStyle(colors.muted)
    }.multilineTextAlignment(.center)
  }

  private func words(centred: Bool) -> some View {
    VStack(alignment: centred ? .center : .leading, spacing: .zero) {
      Text(failure.title(downloaded: downloaded))
        .loopText(centred ? RecoveryLayout.heading : RecoveryLayout.wideHeading)
        .accessibilityAddTraits(.isHeader)
      Text(failure.reason(downloaded: downloaded))
        .loopText(RecoveryLayout.reason)
        .foregroundStyle(colors.muted)
        .padding(.top, AppLayout.headingGap)
      if let primary {
        LoopPrimaryAction(primary.label, icon: .ArrowForward, enabled: primary.enabled, action: primary.perform)
          .padding(.top, AppLayout.sectionGap)
      }
      AppButton("Back to library", kind: .text, horizontalPadding: .zero, contentColor: colors.action, action: onBack)
        .minimumTouchTarget()
        .padding(.top, AppLayout.headingGap)
    }
    .multilineTextAlignment(centred ? .center : .leading)
    .frame(maxWidth: AppLayout.actionMaxWidth, alignment: centred ? .center : .leading)
  }
}
