import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

@MainActor @Observable
final class DownloadsSheetState {
  enum Element: Identifiable {
    enum ID: Hashable { case section(DownloadsSheetSection), day([UInt16]), entry([UInt16]) }
    case section(DownloadsSheetSection)
    case day(String)
    case entry(DownloadRowModel)
    var id: ID {
      switch self {
      case .section(let section): .section(section)
      case .day(let label): .day(textKey(label))
      case .entry(let row): .entry(textKey(row.entry.id))
      }
    }
  }

  private(set) var motionIDs: [Element.ID] = []
  private(set) var summary: String?
  private(set) var elements: [Element] = []
  @ObservationIgnored private var clock: (now: Int64, zone: TimeZone)?
  @ObservationIgnored private var afterClose: (() -> Void)?

  func update(
    _ snapshot: DownloadEntriesSnapshot, itemResolver: (String) -> ReadableItem? = { _ in nil },
    now: Int64 = Int64(Date().timeIntervalSince1970 * 1000), zone: TimeZone = .current
  ) {
    func row(_ entry: DownloadEntry) -> Element {
      .entry(DownloadRowModel(entry, now: now, zone: zone, itemResolver: itemResolver))
    }
    clock = (now, zone)
    summary = downloadsSheetSummary(snapshot: snapshot)
    var list: [Element] = []
    let sections = Dictionary(grouping: snapshot.entries) { $0.sheetSection() }
    for section in [DownloadsSheetSection.Downloading, .Waiting, .Failed, .Finished] {
      guard let entries = sections[section] else { continue }
      list.append(.section(section))
      if section == .Finished {
        for day in finishedDownloadsByDay(entries: entries, nowEpochMillis: now, zone: zone) {
          list.append(.day(day.label))
          list.append(contentsOf: day.entries.map(row))
        }
      } else {
        list.append(contentsOf: entries.map(row))
      }
    }
    motionIDs = list.map(\.id)
    elements = list
  }

  func refreshItems(_ itemResolver: (String) -> ReadableItem?) {
    guard let clock else { return }
    elements = elements.map { element in
      guard case .entry(let row) = element else { return element }
      return .entry(.init(row.entry, now: clock.now, zone: clock.zone, itemResolver: itemResolver))
    }
  }

  func open(_ entry: DownloadEntry, actions: DownloadActions, closeFirst: (() -> Void)? = nil) {
    guard entry.sheetSection() == .Finished else { return }
    let open = { actions.onOpenBookPage(entry.selectedItemId, entry.sourceType) }
    if let closeFirst {
      afterClose = open
      closeFirst()
    } else {
      open()
    }
  }

  func dismissed(_ actions: DownloadActions) {
    let action = afterClose ?? actions.onDismiss
    afterClose = nil
    action()
  }
}

struct DownloadActions {
  let onDismiss: () -> Void
  let onCancel: (String) -> Void
  let onRemove: (String) -> Void
  let onRetry: (String) -> Void
  let onClearCompleted: () -> Void
  let onReadEntry: (String) -> Void
  let onOpenBookPage: (String, SourceType) -> Void

  func perform(_ button: DownloadRowModel.ButtonKind, entry: DownloadEntry) {
    switch button {
    case .stop, .cancel: onCancel(entry.id)
    case .retry: onRetry(entry.id)
    case .remove: onRemove(entry.id)
    case .read: onReadEntry(entry.id)
    }
  }
}

struct DownloadRowContext {
  let itemResolver: (String) -> ReadableItem?
  let coverImageUrlProvider: LibraryCoverURLProvider
  let onCoverVisible: LibraryCoverVisibleAction
}

struct DownloadRowModel {
  enum ButtonKind: Hashable { case stop, cancel, retry, remove, read }
  let entry: DownloadEntry
  let item: ReadableItem?
  let title: String
  let line: String
  let detail: String?
  let section: DownloadsSheetSection
  let buttons: [ButtonKind]
  let lineLimit: Int
  let progress: Double?
  let progressLabel: String?

  init(
    _ entry: DownloadEntry, now: Int64, zone: TimeZone = .current,
    itemResolver: (String) -> ReadableItem?
  ) {
    self.entry = entry
    // A corrupt saved format still has the entry title and the missing-cover icon.
    item = try? entry.displayItemForDownloads(itemResolver: itemResolver)
    title = item?.libraryPrimaryText() ?? entry.selectedItemTitle
    section = entry.sheetSection()
    lineLimit = section == .Failed ? 3 : entry.status == .Canceled ? 2 : 1
    detail = downloadItemDetail(item: item) ?? entry.fileCountLabel()
    progress = entry.fileProgressFraction().map(Double.init)
    progressLabel = entry.fileProgressLabel()
    switch section {
    case .Downloading:
      line = entry.activityLabel()
      buttons = entry.canCancel ? [.stop] : []
    case .Waiting:
      line = entry.waitingLabel(item: item)
      buttons = [.cancel]
    case .Failed, .Finished:
      line =
        section == .Failed
        ? entry.failureLabel() : entry.finishedLabel(item: item, nowEpochMillis: now, zone: zone)
      var actions: [ButtonKind] = []
      if entry.canRetry { actions.append(.retry) }
      if entry.canRemove { actions.append(.remove) }
      if entry.opensDirectly { actions.append(.read) }
      buttons = actions
    }
  }
}

/// Apply to the Library host. The optional presentation slot lives inside the sheet,
/// so a host can attach its book-page presenter above Downloads.
/// Change `itemsRevision` whenever Library items returned by `itemResolver` change.
/// Only a new presentation or queue snapshot resets the clock and day groups.
public struct DownloadsSheet<Presentation: View>: ViewModifier {
  @Binding private var isPresented: Bool
  @State private var state = DownloadsSheetState()
  private struct Inputs: Equatable {
    let snapshot: DownloadEntriesSnapshot
    let itemsRevision: Int
  }
  private let inputs: Inputs
  private let context: DownloadRowContext
  private let actions: DownloadActions
  private let bookPagePresentation: () -> Presentation

  public init(
    isPresented: Binding<Bool>, snapshot: DownloadEntriesSnapshot, itemsRevision: Int,
    itemResolver: @escaping (String) -> ReadableItem?,
    coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    onCoverVisible: @escaping LibraryCoverVisibleAction,
    onDismiss: @escaping () -> Void, onCancel: @escaping (String) -> Void,
    onRemove: @escaping (String) -> Void, onRetry: @escaping (String) -> Void,
    onClearCompleted: @escaping () -> Void, onReadEntry: @escaping (String) -> Void,
    onOpenBookPage: @escaping (String, SourceType) -> Void,
    @ViewBuilder bookPagePresentation: @escaping () -> Presentation = { EmptyView() }
  ) {
    _isPresented = isPresented
    inputs = Inputs(snapshot: snapshot, itemsRevision: itemsRevision)
    self.bookPagePresentation = bookPagePresentation
    context = .init(
      itemResolver: itemResolver, coverImageUrlProvider: coverImageUrlProvider,
      onCoverVisible: onCoverVisible)
    actions = .init(
      onDismiss: onDismiss, onCancel: onCancel, onRemove: onRemove, onRetry: onRetry,
      onClearCompleted: onClearCompleted, onReadEntry: onReadEntry, onOpenBookPage: onOpenBookPage)
  }

  public func body(content: Content) -> some View {
    content.modifier(
      AppSideSheet(
        isPresented: $isPresented, title: "Downloads", subtitle: state.summary,
        height: .halfToFull, onDismiss: { state.dismissed(actions) }
      ) {
        DownloadsList(state: state, context: context, actions: actions)
          .background { bookPagePresentation() }
      }
    )
    .onChange(of: isPresented ? inputs : nil, initial: true) { previous, next in
      guard let next else { return }
      if let previous, previous.snapshot == next.snapshot,
        previous.itemsRevision != next.itemsRevision
      {
        state.refreshItems(context.itemResolver)
      } else {
        state.update(next.snapshot, itemResolver: context.itemResolver)
      }
    }
  }
}

struct DownloadsList: View {
  let state: DownloadsSheetState
  let context: DownloadRowContext
  let actions: DownloadActions
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    if state.elements.isEmpty {
      AppEmptyState(
        "Nothing downloaded",
        body:
          "Downloaded books open without the server. Use Download on a book's page, or long-press covers to pick several."
      )
    } else {
      LazyVStack(spacing: .zero) {
        ForEach(state.elements) { element in
          switch element {
          case .section(let section):
            HStack(spacing: AppLayout.headingGap) {
              AppGroupLabel(section.title)
              Spacer(minLength: .zero)
              if section == .Finished {
                AppTextButton("Clear list", action: actions.onClearCompleted)
              }
            }.padding(.leading, AppLayout.inset).padding(.trailing, AppLayout.headingGap)
              .padding(.top, AppLayout.actionGap).frame(minHeight: AppLayout.menuItemHeight)
          case .day(let label): AppSheetLabel(label)
          case .entry(let model):
            DownloadRow(
              model: model, context: context, actions: actions,
              open: { state.open(model.entry, actions: actions) }
            )
            .transition(.opacity.animation(reduceMotion ? nil : AppMotion.effects))
          }
        }
      }.padding(.bottom, AppLayout.contentBottom)
        .animation(reduceMotion ? nil : AppMotion.spatial, value: state.motionIDs)
    }
  }
}

private struct DownloadRow: View {
  let model: DownloadRowModel
  let context: DownloadRowContext
  let actions: DownloadActions
  let open: () -> Void
  @Environment(\.appTheme) private var theme
  private static let margin = AppLayout.controlInset
  private static let rowInsets = EdgeInsets(
    top: AppLayout.countGap, leading: AppLayout.inset - AppLayout.headingGap,
    bottom: AppLayout.countGap, trailing: AppLayout.smallGap)

  var body: some View {
    if model.section == .Downloading {
      runningBlock
    } else {
      AppBookRow(
        model.title, onClick: model.section == .Finished ? open : nil,
        contentPadding: Self.rowInsets
      ) {
        cover(width: AppBookRowDefaults.coverWidth)
      } supporting: {
        AppBookRowLine(
          model.line, color: model.section == .Failed ? theme.colors[.error].color : nil,
          maxLines: model.lineLimit)
      } trailing: {
        HStack(spacing: .zero) {
          buttons
          if model.section == .Finished && model.buttons.isEmpty {
            AppIcon(.NavigateNext).foregroundStyle(theme.colors[.onSurfaceVariant].color)
              .padding(.horizontal, AppLayout.headingGap)
          }
        }
      }.padding(.horizontal, AppLayout.headingGap)
    }
  }

  private var runningBlock: some View {
    AppPanel {
      HStack(alignment: .top, spacing: AppBookRowDefaults.coverGap) {
        cover(width: AppLayout.rowHeight)
        VStack(alignment: .leading, spacing: .zero) {
          HStack(alignment: .top, spacing: .zero) {
            VStack(alignment: .leading, spacing: .zero) {
              Text(model.title).appTextStyle(DesignTokens.Typography.rowTitle).lineLimit(1)
              if let detail = model.detail { AppBookRowLine(detail) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            buttons
          }
          AppBookRowLine(model.line, color: theme.colors[.onSurface].color).padding(
            .top, AppBookRowDefaults.coverGap)
          HStack(spacing: AppLayout.actionGap) {
            AppProgressBar(fraction: model.progress)
            if let label = model.progressLabel {
              Text(label).appTextStyle(DesignTokens.Typography.labelMedium).monospacedDigit()
                .fontWeight(.semibold)
                .foregroundStyle(theme.colors[.onSurfaceVariant].color).fixedSize()
            }
          }.padding(.top, AppLayout.headingGap)
        }
      }.padding(AppLayout.inset - Self.margin)
    }.padding(.horizontal, Self.margin).padding(.vertical, AppLayout.smallGap)
  }

  private func cover(width: CGFloat) -> some View {
    Group {
      if let item = model.item {
        ResolvedLibraryCover(
          item: item, coverImageUrlProvider: context.coverImageUrlProvider,
          imageVariant: .ShelfRow, showReadBadge: false
        )
        .task(id: textKey(item.id)) {
          if !Task.isCancelled { context.onCoverVisible(item, .ShelfRow) }
        }
      } else {
        AppIcon(model.section == .Failed ? .ErrorOutline : .Download)
          .foregroundStyle(theme.colors[.onSurfaceVariant].color)
      }
    }.frame(width: width, height: width * 1.5)
  }

  private var buttons: some View {
    ForEach(model.buttons, id: \.self) { button in
      let action = { actions.perform(button, entry: model.entry) }
      switch button {
      case .cancel:
        AppIconButton(
          .Close, label: "Cancel download", iconSize: AppLayout.fieldIcon, action: action)
      case .remove:
        AppIconButton(
          .Delete, label: "Remove download and its files", iconSize: AppLayout.fieldIcon,
          action: action)
      case .stop, .retry, .read:
        AppButton(
          button == .stop ? "Stop" : button == .retry ? "Try again" : "Read", kind: .tonal,
          height: AppLayout.chipHeight, horizontalPadding: AppBookRowDefaults.coverGap,
          action: action
        )
        .fontWeight(.semibold).fixedSize()
      }
    }
  }
}
