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
  private(set) var stopped = 0
  private(set) var counts: [DownloadsSheetSection: Int] = [:]
  private(set) var summary: String?
  private(set) var elements: [Element] = []
  @ObservationIgnored private var clock: (now: Int64, zone: TimeZone)?
  @ObservationIgnored private var afterClose: (() -> Void)?

  func update(
    _ snapshot: DownloadEntriesSnapshot, itemResolver: (String) -> ReadableItem? = { _ in nil },
    downloadedItemIds: ModelStringSet? = nil,
    now: Int64 = Int64(Date().timeIntervalSince1970 * 1000), zone: TimeZone = .current
  ) {
    func row(_ entry: DownloadEntry) -> Element {
      .entry(DownloadRowModel(entry, now: now, zone: zone, downloadedItemIds: downloadedItemIds,
                              itemResolver: itemResolver))
    }
    clock = (now, zone)
    summary = downloadsSheetSummary(snapshot: snapshot)
    var list: [Element] = []
    let sections = Dictionary(grouping: snapshot.entries) { $0.rowSection() }
    counts = sections.mapValues(\.count)
    stopped = snapshot.entries.filter { $0.status == .Canceled }.count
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

  func refreshItems(_ itemResolver: (String) -> ReadableItem?, downloadedItemIds: ModelStringSet? = nil) {
    guard let clock else { return }
    elements = elements.map { element in
      guard case .entry(let row) = element else { return element }
      return .entry(.init(row.entry, now: clock.now, zone: clock.zone, downloadedItemIds: downloadedItemIds,
                          itemResolver: itemResolver))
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

  func browse(_ actions: DownloadActions, onBrowseLibrary: @escaping () -> Void, closeFirst: () -> Void) {
    afterClose = {
      actions.onDismiss()
      onBrowseLibrary()
    }
    closeFirst()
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
  var onDownload: (([ReadableItem]) -> Void)? = nil

  func perform(_ button: DownloadRowModel.ButtonKind, entry: DownloadEntry) {
    switch button {
    case .stop, .cancel: onCancel(entry.id)
    case .retry: onRetry(entry.id)
    case .remove: onRemove(entry.id)
    case .read: onReadEntry(entry.id)
    case .download(let items): onDownload?(items)
    }
  }
}

struct DownloadRowContext {
  let itemResolver: (String) -> ReadableItem?
  let coverImageUrlProvider: LibraryCoverURLProvider
  let onCoverVisible: LibraryCoverVisibleAction
}

struct DownloadRowModel {
  enum ButtonKind: Hashable { case stop, cancel, retry, remove, read, download([ReadableItem]) }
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
  var missingFile: Bool {
    if case .download = buttons.first { return true }
    return false
  }

  var spokenStatus: String {
    switch section {
    case .Downloading:
      let metadata = progressLabel == nil ? detail : downloadItemDetail(item: item)
      return [metadata, line, progressLabel].compactMap { $0 }.joined(separator: ", ")
    case .Waiting:
      return entry.status == .PausedConnectivity || entry.status == .Canceling || textEquals(line, section.title)
        ? line : section.title + ", " + line
    case .Failed: return section.title + ", " + line
    case .Finished: return entry.status == .Canceled ? line : section.title + ", " + line
    }
  }

  init(
    _ entry: DownloadEntry, now: Int64, zone: TimeZone = .current,
    downloadedItemIds: ModelStringSet? = nil,
    itemResolver: (String) -> ReadableItem?
  ) {
    self.entry = entry
    // A corrupt saved format still has the entry title and the missing-cover icon.
    item = try? entry.displayItemForDownloads(itemResolver: itemResolver)
    title = item?.libraryPrimaryText() ?? entry.selectedItemTitle
    section = entry.rowSection()
    lineLimit = section == .Failed ? 3 : (entry.status == .Canceled || entry.status == .Canceling) ? 2 : 1
    detail = downloadItemDetail(item: item) ?? entry.fileCountLabel()
    progress = entry.fileProgressFraction().map(Double.init)
    progressLabel = entry.fileProgressLabel()
    switch section {
    case .Downloading:
      line = entry.activityLabel()
      buttons = entry.canCancel ? [.stop] : []
    case .Waiting:
      line = entry.waitingLabel(item: item)
      buttons = entry.canCancel ? [.cancel] : []
    case .Failed, .Finished:
      if entry.status == .Completed, let downloadedItemIds {
        let absent = entry.actionItems.filter { !downloadedItemIds.contains($0.id) }
        let missing = absent.compactMap { [item] file -> ReadableItem? in
          if let item, textEquals(item.id, file.id) { return item }
          return itemResolver(file.id) ?? (try? file.toReadableItem())
        }
        if !missing.isEmpty {
          if absent.count == entry.totalItemCount {
            line = "Not on this device"
            buttons = [.download(missing)]
          } else {
            line = "\(absent.count) of \(entry.totalItemCount) not on this device"
            buttons = [.download(missing), .read]
          }
          return
        }
      }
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
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var state = DownloadsSheetState()
  private struct Inputs: Equatable {
    let snapshot: DownloadEntriesSnapshot
    let itemsRevision: Int
    let downloadedItemIds: ModelStringSet?
  }
  private let downloadedItems: [ReadableItem]
  private let inputs: Inputs
  private let context: DownloadRowContext
  private let actions: DownloadActions
  private let onBrowseLibrary: () -> Void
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
    onBrowseLibrary: @escaping () -> Void = {},
    downloadedItemIds: ModelStringSet? = nil, onDownload: (([ReadableItem]) -> Void)? = nil,
    downloadedItems: [ReadableItem] = [],
    @ViewBuilder bookPagePresentation: @escaping () -> Presentation = { EmptyView() }
  ) {
    _isPresented = isPresented
    inputs = Inputs(snapshot: snapshot, itemsRevision: itemsRevision,
                    downloadedItemIds: onDownload == nil ? nil : downloadedItemIds)
    self.downloadedItems = downloadedItems
    self.onBrowseLibrary = onBrowseLibrary
    self.bookPagePresentation = bookPagePresentation
    context = .init(
      itemResolver: itemResolver, coverImageUrlProvider: coverImageUrlProvider,
      onCoverVisible: onCoverVisible)
    actions = .init(
      onDismiss: onDismiss, onCancel: onCancel, onRemove: onRemove, onRetry: onRetry,
      onClearCompleted: onClearCompleted, onReadEntry: onReadEntry, onOpenBookPage: onOpenBookPage,
      onDownload: onDownload)
  }

  public func body(content: Content) -> some View {
    let empty = inputs.snapshot.entries.isEmpty && downloadedItems.isEmpty
    let fitEmptyQueue = typeSize.isAccessibilitySize && empty
    content
      .appSheet(
        isPresented: $isPresented, title: "Downloads",
        height: voiceOver || typeSize.isAccessibilitySize ? .full : (empty ? .content : .contentToFull),
        scrollsContent: !fitEmptyQueue,
        onDismiss: { state.dismissed(actions) }
      ) {
        let list = DownloadsList(state: state, context: context, actions: actions,
          downloadedItems: downloadedItems, browse: {
            state.browse(actions, onBrowseLibrary: onBrowseLibrary) { isPresented = false }
          })
        Group {
          if fitEmptyQueue {
            // Let the empty message take its natural height on a full sheet.
            // Keep the header fixed if the largest text requires scrolling.
            ViewThatFits(in: .vertical) {
              list.fixedSize(horizontal: false, vertical: true)
              ScrollView { list }.appSheetScrollContent()
            }
          } else {
            list
          }
        }.background { bookPagePresentation() }
      }
    .onLatest(of: isPresented ? inputs : nil, initial: true) { previous, next in
      guard let next else { return }
      if let previous, previous.snapshot == next.snapshot,
        previous.itemsRevision != next.itemsRevision || previous.downloadedItemIds != next.downloadedItemIds
      {
        state.refreshItems(context.itemResolver, downloadedItemIds: next.downloadedItemIds)
      } else {
        state.update(next.snapshot, itemResolver: context.itemResolver, downloadedItemIds: next.downloadedItemIds)
      }
    }
  }
}

struct DownloadsList: View {
  let state: DownloadsSheetState
  let context: DownloadRowContext
  let actions: DownloadActions
  var downloadedItems: [ReadableItem] = []
  var browse: (() -> Void)? = nil
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var finishedTitle: String {
    if state.elements.contains(where: { if case .entry(let row) = $0 { return row.missingFile }; return false }) {
      return "Download history"
    }
    if state.stopped == 0 { return "On device" }
    return state.counts[.Finished] == state.stopped ? "Stopped" : "Download history"
  }

  var body: some View {
    if state.elements.isEmpty {
      EmptyDownloads(books: downloadedItems, context: context, actions: actions, browse: browse ?? actions.onDismiss)
    } else {
      LazyVStack(spacing: .zero) {
        ForEach(state.elements) { element in
          switch element {
          case .section(let section):
            if section != .Downloading {
              HStack(spacing: AppLayout.headingGap) {
                Text(section == .Waiting ? "In queue" : section == .Failed ? "Needs attention" : finishedTitle)
                  .loopText(LoopType.action)
                Text(String(state.counts[section, default: 0])).loopText(LoopType.caption).opacity(0.75)
                Spacer(minLength: .zero)
              }.padding(.leading, AppLayout.inset).padding(.trailing, AppLayout.headingGap)
                .padding(.top, AppLayout.actionGap).frame(minHeight: AppLayout.menuItemHeight)
            }
          case .day(let label):
            if state.elements.filter({ if case .day = $0 { return true }; return false }).count > 1 {
              AppSheetLabel(label)
            }
          case .entry(let model):
            DownloadRow(
              model: model, context: context, actions: actions,
              open: { state.open(model.entry, actions: actions) }
            )
            .transition(.opacity.animation(reduceMotion ? nil : AppMotion.effects))
          }
        }
        if state.counts[.Finished] != nil {
          VStack(spacing: AppLayout.headingGap) {
            AppDivider()
            HStack {
              Text("Files stay on this device.").loopText(LoopType.caption)
              Spacer()
              AppTextButton("Clear history", action: actions.onClearCompleted)
            }
          }.padding(.horizontal, AppLayout.inset).padding(.top, AppLayout.headingGap)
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
  @Environment(\.dynamicTypeSize) private var typeSize
  private var wraps: Bool { typeSize > .large || (model.missingFile && model.buttons.contains(.read)) }
  @Environment(\.loopColors) private var colors
  private static let margin = AppLayout.controlInset
  private static let rowInsets = EdgeInsets(
    top: AppLayout.countGap, leading: AppLayout.inset - AppLayout.headingGap,
    bottom: AppLayout.countGap, trailing: AppLayout.smallGap)

  var body: some View {
    if model.section == .Downloading {
      runningBlock
    } else {
      // Opening the book page and acting on the download have different destinations.
      let layout = wraps
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.smallGap))
        : AnyLayout(HStackLayout(spacing: AppBookRowDefaults.coverGap - Self.rowInsets.trailing))
      layout {
        if model.section == .Finished {
          AppCoverButton(model.title, action: open) { bookSummary.accessibilityHidden(true) }
            .accessibilityValue(model.spokenStatus)
            .accessibilityHint("Opens book page")
        } else {
          bookSummary.accessibilityElement(children: .ignore)
            .accessibilityLabel(model.title).accessibilityValue(model.spokenStatus)
        }
        if !model.buttons.isEmpty {
          HStack(spacing: .zero) { buttons }.padding(.trailing, Self.rowInsets.trailing)
        }
      }.padding(.horizontal, AppLayout.headingGap).appDynamicType()
        .accessibilityElement(children: .contain)
    }
  }

  private var statusText: String {
    model.entry.status == .Completed && !model.missingFile ? "Available offline · " + model.line : model.line
  }

  private var statusColor: Color {
    if model.section == .Failed || model.entry.status == .Canceled { return colors.danger }
    return model.entry.status == .Completed && !model.missingFile ? colors.positive : colors.muted
  }

  @ViewBuilder private var bookSummary: some View {
    if wraps {
      HStack(alignment: .top, spacing: AppBookRowDefaults.coverGap) {
        cover(width: AppBookRowDefaults.coverWidth)
        VStack(alignment: .leading, spacing: AppLayout.smallGap) {
          Text(model.title).loopText(LoopType.openingTitle)
          Text(statusText).appTextStyle(AppBookRowDefaults.lineStyle).foregroundStyle(statusColor)
        }.frame(maxWidth: .infinity, alignment: .leading)
        chevron
      }.padding(Self.rowInsets)
    } else {
      AppBookRow(
        model.title, titleStyle: LoopType.openingTitle, contentPadding: Self.rowInsets, titleLineLimit: 2
      ) {
        cover(width: AppBookRowDefaults.coverWidth)
      } supporting: {
        AppBookRowLine(
          statusText, color: statusColor,
          maxLines: model.lineLimit)
      } trailing: { chevron }
    }
  }

  @ViewBuilder private var chevron: some View {
    if model.section == .Finished && model.buttons.isEmpty {
      AppIcon(.NavigateNext).foregroundStyle(theme.colors[.onSurfaceVariant].color)
        .padding(.horizontal, AppLayout.headingGap)
    }
  }

  private var runningBlock: some View {
    let transfer = LiveTransfers.shared.current[model.entry.id]
    let sample = transfer?.item == model.entry.currentItemId ? transfer : nil
    let fraction = sample == nil ? model.progress : sample?.fraction
    let label = [sample?.label, model.progressLabel].compactMap { $0 }.joined(separator: " · ")
    let layout = wraps
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.headingGap))
      : AnyLayout(HStackLayout(spacing: AppBookRowDefaults.coverGap))
    return AppPanel {
      layout {
        HStack(spacing: AppBookRowDefaults.coverGap) {
          cover(width: AppLayout.rowHeight)
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            Text("Downloading")
              .loopText(LoopType.caption).foregroundStyle(colors.action)
            Text(model.entry.currentItemTitle.flatMap { $0.isEmpty ? nil : $0 } ?? model.title)
              .loopText(LoopType.compactTitle).lineLimit(wraps ? nil : 3)
            if !label.isEmpty {
              Text(label).loopText(LoopType.caption).monospacedDigit().foregroundStyle(colors.muted)
            } else if let detail = model.detail {
              AppBookRowLine(detail, maxLines: wraps ? .max : 2)
            }
          }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.title)
            .accessibilityValue([model.spokenStatus, sample?.label].compactMap { $0 }.joined(separator: ", "))
        }
        VStack(spacing: AppLayout.smallGap) {
          if model.buttons.contains(.stop) {
            AppIconButton(.Stop, label: "Stop", size: AppLayout.iconTouchSize, iconSize: AppLayout.fieldIcon) {
              actions.perform(.stop, entry: model.entry)
            }.appProgressRing(progress: fraction, diameter: AppLayout.iconTouchSize)
              .accessibilityValue(model.title)
          } else {
            AppCircularProgress(progress: fraction)
          }
          if let fraction {
            Text(fraction.formatted(.percent.precision(.fractionLength(0))))
              .loopText(LoopType.caption).monospacedDigit().foregroundStyle(colors.action)
          }
        }.fixedSize()
      }.padding(AppBookRowDefaults.coverGap).appDynamicType()
    }.padding(.horizontal, Self.margin).padding(.vertical, AppLayout.smallGap)
  }

  private func cover(width: CGFloat) -> some View {
    Group {
      if let item = model.item {
        ResolvedLibraryCover(
          item: item, coverImageUrlProvider: context.coverImageUrlProvider,
          imageVariant: .ShelfRow, showReadBadge: false
        )
        .task(latest: textKey(item.id)) {
          if !Task.isCancelled { context.onCoverVisible(item, .ShelfRow) }
        }
      } else {
        AppIcon(model.section == .Failed ? .ErrorOutline : .Download)
          .foregroundStyle(theme.colors[.onSurfaceVariant].color)
      }
    }.frame(width: width, height: width * 1.5).accessibilityHidden(true)
  }

  private var buttons: some View {
    ForEach(model.buttons, id: \.self) { button in
      let action = { actions.perform(button, entry: model.entry) }
      switch button {
      case .cancel:
        AppIconButton(
          .Close, label: "Cancel download", iconSize: AppLayout.fieldIcon, action: action)
          .accessibilityValue(model.title)
      case .remove:
        AppIconButton(
          .Delete, label: "Remove download and its files", iconSize: AppLayout.fieldIcon,
          action: action)
          .accessibilityValue(model.title)
      case .stop: EmptyView() // The running row owns the progress ring.
      case .download:
        AppTextButton("Download", action: action).accessibilityValue(model.title)
      case .retry, .read:
        AppTextButton(action: action) {
          HStack(spacing: AppLayout.smallGap) {
            if button == .read { AppIcon(.MenuBook, size: AppLayout.smallIcon) }
            Text(button == .retry ? "Retry" : "Read")
          }
        }
        .fixedSize(horizontal: !wraps, vertical: true)
        .accessibilityValue(model.title)
      }
    }
  }
}
