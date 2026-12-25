import CoreModel
import FeatureNavigation
import SwiftUI
import YabaiUI

/// The run in one figure. Preload reports its own job and cannot tell what the whole cache holds, so with no run to
/// speak of the page says what preloading is for.
struct CoverCacheFigure {
  let title: String
  let total: String?
  let line: String
  let isProblem: Bool

  init(_ state: CoverPreloadUiState) {
    let result = state.result.flatMap { $0.total > 0 ? $0 : nil }
    if let running = state.runningLabel {
      (title, total, line, isProblem) = ("Loading covers", nil, running, false)
    } else if let result {
      (title, total, line, isProblem) =
        ("\(result.loaded)", "of \(result.total)", "Cover images loaded in the last run", false)
    } else {
      let idle = "Preload covers and your library looks the same without a connection."
      (title, total, line, isProblem) = ("Browse offline", nil, state.message ?? idle, state.isError)
    }
  }
}

/// A server's covers on this device: how the last run went, what it missed, and the next one.
struct CoverCachePage: View {
  let entry: SourceSettingsEntry
  var catalog: [ReadableItem] = []
  var cover: (@MainActor (ReadableItem) -> AnyView)? = nil
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var textSize
  private static let fanSize = 3

  var body: some View {
    let state = entry.connection.coverPreload
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      let layout = textSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.gridGap))
        : AnyLayout(HStackLayout(spacing: AppLayout.gridGap))
      layout {
        figure(CoverCacheFigure(state)).frame(maxWidth: .infinity, alignment: .leading)
        if let cover {
          let sample = SourceBookPreview(source: entry.sourceType, items: catalog).sample
          CoverFan(books: Array(sample.prefix(Self.fanSize)), cover: cover)
        }
      }
      if state.isRunning {
        AppProgressBar(fraction: state.progressFraction.map(Double.init))
      } else if let result = state.result, result.total > 0 {
        CoverLoadMeter(result: result)
      }
    }
    if !state.failedItems.isEmpty { FailedCovers(state: state) }
    CoverCacheActions(covers: state, signedIn: entry.connection.hasStoredSession, actions: entry.actions)
    SettingsPageLine("Removing cached covers keeps downloaded books and reading progress.")
  }

  private func figure(_ model: CoverCacheFigure) -> some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      HStack(alignment: .firstTextBaseline, spacing: AppLayout.headingGap) {
        if let total = model.total {
          Text(model.title).loopText(LoopSettingsLayout.figure, naturalHeight: true)
          Text(total).loopText(LoopType.section, naturalHeight: true).foregroundStyle(colors.muted)
        } else {
          Text(model.title).loopText(AppMaterialTypography.headlineMedium)
        }
      }.foregroundStyle(colors.onBackground)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      Text(model.line).loopText(DesignTokens.Typography.bodyMedium)
        .foregroundStyle(model.isProblem ? colors.alert : colors.muted)
    }
  }
}

/// The first covers of the library, one behind another.
private struct CoverFan: View {
  let books: [ReadableItem]
  let cover: @MainActor (ReadableItem) -> AnyView
  var body: some View {
    HStack(spacing: -LoopSettingsLayout.fanCoverWidth / 2) {
      ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
        SettingsJacket(item: book, cover: cover).frame(width: LoopSettingsLayout.fanCoverWidth)
          .zIndex(-Double(index))
      }
    }.accessibilityHidden(true)
  }
}

private struct CoverLoadMeter: View {
  let result: CoverPreloadSummary
  @Environment(\.loopColors) private var colors
  private static let marks = 36

  var body: some View {
    // Group larger jobs into a bounded number of marks. Keep partial groups proportional.
    Canvas { context, size in
      let count = min(Self.marks, max(1, result.total))
      let gap = min(LoopSettingsLayout.meterGap, size.width / CGFloat(count * 2))
      let width = (size.width - gap * CGFloat(count - 1)) / CGFloat(count)
      for index in 0..<count {
        let x = CGFloat(index) * (width + gap)
        let fill = min(1, max(0, result.fraction * Double(count) - Double(index)))
        let rect = CGRect(x: x, y: 0, width: width, height: size.height)
        let mark = Path(roundedRect: rect, cornerRadius: LoopSettingsLayout.meterGap)
        context.fill(mark, with: .color(colors.hair))
        if fill > 0 {
          var filled = context
          filled.clip(to: mark)
          filled.fill(Path(CGRect(x: x, y: 0, width: width * fill, height: size.height)), with: .color(colors.positive))
        }
      }
    }.frame(height: LoopSettingsLayout.meterHeight).accessibilityHidden(true)
  }
}

private struct FailedCovers: View {
  let state: CoverPreloadUiState
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      // Wraps: a section heading keeps to one line and would cut the count at larger text.
      Text(failedCoversTitle(state.failedTitleCount)).appTextStyle(AppTypography.sectionHeading)
        .foregroundStyle(theme.colors[.labelAccent].color).accessibilityAddTraits(.isHeader)
      AppSettingsGroup {
        ForEach(Array(state.failedItems.enumerated()), id: \.offset) { index, failure in
          if index > 0 { AppSettingsRowDivider() }
          AppSettingsRow(failure.title, supporting: failure.reason, icon: .ErrorOutline, iconTint: colors.alert)
        }
      }
      let remaining = state.failedTitleCount - state.failedItems.count
      if remaining > 0 { SettingsPageLine("And \(remaining) more") }
    }
  }
}

private struct CoverCacheActions: View {
  let covers: CoverPreloadUiState
  let signedIn: Bool
  let actions: RemoteSourceSettingsActions

  var body: some View {
    VStack(spacing: AppLayout.headingGap) {
      if covers.isRunning {
        LoopSecondaryAction("Cancel preload", action: actions.onCancelCoverPreload)
      } else if covers.canRetryFailed {
        LoopPrimaryAction(
          "Retry failed covers", icon: .Refresh, enabled: signedIn, action: actions.onRetryFailedCovers)
        LoopSecondaryAction("Preload covers", action: actions.onPreloadCovers)
      } else {
        LoopPrimaryAction(
          covers.isClearingCache ? "Removing cached covers" : "Preload covers", icon: .Download,
          enabled: covers.canStart && signedIn, action: actions.onPreloadCovers)
      }
      if covers.canClearCache {
        LoopSecondaryAction("Remove cached covers", destructive: true, action: actions.onClearCoverCache)
      }
    }
  }
}
