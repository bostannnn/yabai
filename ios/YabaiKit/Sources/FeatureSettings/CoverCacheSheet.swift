import SwiftUI
import YabaiUI

struct CoverCacheDetails: View {
  let model: SourceLibraryPresentation
  @Environment(\.loopColors) private var colors

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      if let label = model.covers.runningLabel {
        Text(label).loopText(LoopType.section).foregroundStyle(colors.onBackground)
          .fixedSize(horizontal: false, vertical: true)
        AppProgressBar(fraction: model.covers.progressFraction.map(Double.init))
      } else if let result = model.covers.result, result.total > 0 {
        HStack(alignment: .firstTextBaseline, spacing: AppLayout.headingGap) {
          Text("\(result.loaded)").loopText(LoopType.section.adjusted(size: 42, lineHeight: 52), naturalHeight: true)
          Text("of \(result.total)").loopText(LoopType.section, naturalHeight: true)
        }.foregroundStyle(colors.onBackground).accessibilityElement(children: .combine)
        Text("Cover images loaded in the last run").loopText(LoopType.body).foregroundStyle(colors.muted)
        CoverLoadMeter(result: result)
      } else if let message = model.covers.message {
        Text(message).loopText(LoopType.body).foregroundStyle(colors.onBackground)
      }
      if !model.covers.failedItems.isEmpty {
        AppSectionHeading(failedCoversTitle(model.covers.failedTitleCount))
        ForEach(Array(model.covers.failedItems.enumerated()), id: \.offset) { _, item in
          AppSettingsRow(item.title, supporting: item.reason, icon: .ErrorOutline)
        }
        let remaining = model.covers.failedTitleCount - model.covers.failedItems.count
        if remaining > 0 { Text("And \(remaining) more").loopText(LoopType.body).foregroundStyle(colors.muted) }
      }
      Text("Preload covers to browse offline. Removing cached covers keeps downloaded books and reading progress.")
        .loopText(LoopType.body).foregroundStyle(colors.muted)
    }.frame(maxWidth: .infinity, alignment: .leading).padding(AppLayout.inset)
  }
}

private struct CoverLoadMeter: View {
  let result: CoverPreloadSummary
  @Environment(\.loopColors) private var colors

  var body: some View {
    // Group larger jobs into a bounded number of marks. Keep partial groups proportional.
    Canvas { context, size in
      let count = min(36, max(1, result.total))
      let gap = min(3, size.width / CGFloat(count * 2))
      let width = (size.width - gap * CGFloat(count - 1)) / CGFloat(count)
      for index in 0..<count {
        let x = CGFloat(index) * (width + gap)
        let fill = min(1, max(0, result.fraction * Double(count) - Double(index)))
        let rect = CGRect(x: x, y: 0, width: width, height: size.height)
        let mark = Path(roundedRect: rect, cornerRadius: 3)
        context.fill(mark, with: .color(colors.hair))
        if fill > 0 {
          var filled = context
          filled.clip(to: mark)
          filled.fill(Path(CGRect(x: x, y: 0, width: width * fill, height: size.height)), with: .color(colors.positive))
        }
      }
    }.frame(height: 24).accessibilityHidden(true)
  }
}

struct CoverCacheActions: View {
  let covers: CoverPreloadUiState
  let actions: RemoteSourceSettingsActions

  @Environment(\.loopColors) private var colors

  var body: some View {
    VStack(spacing: AppLayout.headingGap) {
      preload
      if covers.canClearCache {
        AppTextButton("Remove cached covers", destructive: true, contentColor: colors.danger,
                      action: actions.onClearCoverCache)
      }
    }
  }

  @ViewBuilder private var preload: some View {
    if covers.isRunning {
      LoopPrimaryAction("Cancel preload", icon: .Close, action: actions.onCancelCoverPreload)
    } else if covers.canRetryFailed {
      VStack(spacing: AppLayout.headingGap) {
        LoopPrimaryAction("Retry failed covers", icon: .Refresh, action: actions.onRetryFailedCovers)
        AppTextButton("Preload covers", action: actions.onPreloadCovers)
      }
    } else {
      LoopPrimaryAction(covers.isClearingCache ? "Removing cached covers" : "Preload covers",
                        icon: .Download, enabled: covers.canStart, action: actions.onPreloadCovers)
    }
  }
}
