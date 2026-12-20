import CoreModel
import Foundation

internal struct LibraryBookPageFact: Hashable, Sendable {
  let label: String
  let value: String
}
internal struct LibraryBookPageText: Hashable, Sendable {
  let title: String
  let seriesLine: String?
  let creators: String?
  let primaryAction: String
  let progressLine: String?
  let progressPages: String?
  let description: String?
  let genres: [String]
  let tags: [String]
  var locations: [String] = []
  let facts: [LibraryBookPageFact]
}
extension ReadableItem {
  var isSeriesContainer: Bool { isSeriesContainer() }
}
extension ReadableItem {
  public func libraryBookTitle() -> String {
    let comic = comicMetadata
    let series = facetMetadata().series.first
    let issueNumber = comic?.issueNumber.flatMap { nonblank(trimmed($0)) }
    let volumeNumber = comic?.volumeNumber()
    let issueTitle = comic?.ownIssueTitle().flatMap { title in
      series.map { caseInsensitiveCompare(title, $0) == 0 } == true ? nil : title
    }
    if kind != .COMIC || isSeriesContainer { return title }
    if let issueTitle { return issueTitle }
    if let series, volumeNumber != nil { return series }
    if let series, let issueNumber { return "\(series) #\(issueNumber)" }
    return libraryDisplayLabel()
  }
}
internal func libraryBookPageText(
  item: ReadableItem, progress: ItemProgressSummary?, seriesPosition: LibrarySeriesPosition?,
  nowMillis: Int64 = currentEpochMillis(), zone: TimeZone = .current
) throws -> LibraryBookPageText {
  try libraryBookPageText(
    item: item, progress: progress, seriesPosition: seriesPosition, nowMillis: nowMillis,
    zone: zone, description: item.description)
}
internal func libraryBookPageText(
  item: ReadableItem, progress: ItemProgressSummary?, seriesPosition: LibrarySeriesPosition?,
  nowMillis: Int64 = currentEpochMillis(), zone: TimeZone = .current, description: String?
) throws -> LibraryBookPageText {
  let facets = item.facetMetadata()
  let comic = item.comicMetadata
  let series = facets.series.first
  let issueNumber = comic?.issueNumber.flatMap { nonblank(trimmed($0)) }
  let volumeNumber = comic?.volumeNumber()
  let issueTitle = comic?.ownIssueTitle().flatMap { title in
    series.map { caseInsensitiveCompare(title, $0) == 0 } == true ? nil : title
  }
  let seriesLine: String?
  if item.isSeriesContainer {
    seriesLine = item.issueCount.map { $0 == 1 ? "1 issue" : "\($0) issues" }
  } else if let series {
    let line: String
    if let volumeNumber {
      line =
        issueTitle != nil
        ? "\(series) · \(comicVolumeLabel(volumeNumber))" : comicVolumeLabel(volumeNumber)
    } else if issueTitle != nil, let issueNumber {
      line = "\(series) #\(issueNumber)"
    } else {
      line = series
    }
    seriesLine = [line, seriesPosition.map { "\($0.index) of \($0.count)" }].compactMap { $0 }
      .joined(separator: " · ")
  } else {
    seriesLine = nil
  }
  let creators: [String]
  switch item.kind {
  case .BOOK: creators = item.bookMetadata?.normalizedAuthors() ?? []
  case .COMIC:
    creators = distinctBy(
      ((comic?.writers ?? []) + (comic?.pencillers ?? [])).map(trimmed).filter { !$0.isEmpty }
    ) { textKey(rootLower($0)) }
  }
  let started = progress?.hasStarted == true
  let finished = progress?.isComplete == true
  let primary: String
  if item.isSeriesContainer {
    primary = "Show issues"
  } else if finished {
    primary = "Read again"
  } else if started {
    primary = ["Continue", progress?.positionLabel()].compactMap { $0 }.joined(separator: " · ")
  } else {
    primary = "Start reading"
  }
  let progressLine = try progress.flatMap { summary -> String? in
    guard started || finished else { return nil }
    return try [
      summary.percentLabel,
      libraryLastReadLabel(
        lastReadAtEpochMillis: summary.lastReadAtEpochMillis, nowMillis: nowMillis, zone: zone),
    ].compactMap { $0 }.joined(separator: " · ")
  }
  let progressPages =
    try (started || finished) && !item.isSeriesContainer
    ? progress?.pageProgressLabel?.replacingOccurrences(of: "/", with: " / ", options: .literal)
    : nil
  var facts = [LibraryBookPageFact(label: "Format", value: item.format.rawValue)]
  if let count = libraryItemPageCount(item: item, progress: progress) {
    facts.append(.init(label: "Pages", value: String(count)))
  }
  if item.format == .EPUB, let count = progress?.chapterCount, count > 0 {
    facts.append(.init(label: "Chapters", value: String(count)))
  }
  if !facets.languages.isEmpty {
    facts.append(
      .init(
        label: "Language",
        value: distinctText(facets.languages.map { libraryLanguageName($0) }).joined(
          separator: ", ")))
  }
  if !facets.publishers.isEmpty {
    facts.append(.init(label: "Publisher", value: facets.publishers.joined(separator: ", ")))
  }
  if let year = item.publishedYear { facts.append(.init(label: "Published", value: String(year))) }
  if let added = libraryAddedLabel(
    addedAtEpochMillis: item.addedAtEpochMillis, nowMillis: nowMillis, zone: zone)
  {
    facts.append(.init(label: "Added", value: added))
  }
  return LibraryBookPageText(
    title: item.libraryBookTitle(), seriesLine: seriesLine.flatMap { $0.isEmpty ? nil : $0 },
    creators: creators.isEmpty ? nil : creators.joined(separator: ", "), primaryAction: primary,
    progressLine: progressLine, progressPages: progressPages,
    description: description.map(plainTextDescription).flatMap { $0.isEmpty ? nil : $0 },
    genres: facets.genres, tags: facets.tags, locations: facets.locations, facts: facts)
}
internal enum LibraryBookReadAction: Hashable, Sendable { case MarkFinished, MarkUnread }
internal func libraryBookReadAction(item: ReadableItem, progress: ItemProgressSummary?)
  -> LibraryBookReadAction?
{
  if !item.supportsManualReadStatusAction() { return nil }
  return progress?.isComplete == true ? .MarkUnread : .MarkFinished
}
internal func libraryBookCanMarkUnread(item: ReadableItem, progress: ItemProgressSummary?) -> Bool {
  item.supportsManualReadStatusAction() && progress != nil && progress?.isComplete == false
    && (progress?.fraction ?? 0) > 0
}
internal enum LibraryBookFileAction: Hashable, Sendable, CaseIterable {
  case RemoveImported, Downloading, Download, RemoveDownload
  var isRemoval: Bool { self == .RemoveImported || self == .RemoveDownload }
}
internal func libraryBookFileActions(item: ReadableItem, actionContext: LibraryItemActionContext)
  -> [LibraryBookFileAction]
{
  if item.isLocalImport { return [.RemoveImported] }
  if actionContext.downloadingItemIds.contains(item.id) { return [.Downloading] }
  return [
    actionContext.downloadableItemIds.contains(item.id) ? LibraryBookFileAction.Download : nil,
    actionContext.deletableDownloadedItemIds.contains(item.id)
      ? LibraryBookFileAction.RemoveDownload : nil,
  ].compactMap { $0 }
}
internal struct LibrarySeriesPosition: Hashable, Sendable {
  let index: Int
  let count: Int
}
extension ItemProgressSummary {
  fileprivate func positionLabel() -> String? {
    if let chapter, let chapterCount, chapterCount > 0 {
      return "chapter \(chapter) of \(chapterCount)"
    }
    guard let count = pageCount, count > 0 else { return nil }
    let page = clamped(
      currentPage ?? kotlinInt(Double(clamped(fraction, 0, 1) * Float(count))), 1, count)
    return "page \(page) of \(count)"
  }
}
internal struct LibraryReadDay: Hashable, Sendable {
  let text: String
  var isDate: Bool = false
  init(_ text: String, isDate: Bool = false) {
    self.text = text
    self.isDate = isDate
  }
}
internal func libraryLastReadLabel(lastReadAtEpochMillis: Int64, nowMillis: Int64, zone: TimeZone)
  -> String?
{
  libraryLastReadDay(lastReadAtEpochMillis: lastReadAtEpochMillis, nowMillis: nowMillis, zone: zone)
    .map { $0.isDate ? "read on \($0.text)" : "read \($0.text)" }
}
internal func libraryLastReadDay(lastReadAtEpochMillis: Int64, nowMillis: Int64, zone: TimeZone)
  -> LibraryReadDay?
{
  if lastReadAtEpochMillis <= 0 { return nil }
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = zone
  let read = Date(timeIntervalSince1970: Double(lastReadAtEpochMillis) / 1000)
  let today = Date(timeIntervalSince1970: Double(nowMillis) / 1000)
  let days =
    calendar.dateComponents(
      [.day], from: calendar.startOfDay(for: read), to: calendar.startOfDay(for: today)
    ).day ?? 0
  if days <= 0 { return LibraryReadDay("today") }
  if days == 1 { return LibraryReadDay("yesterday") }
  if days < 7 { return LibraryReadDay("\(days) days ago") }
  return LibraryReadDay(shortDayLabel(day: read, today: today, zone: zone), isDate: true)
}
internal func libraryAddedLabel(addedAtEpochMillis: Int64?, nowMillis: Int64, zone: TimeZone)
  -> String?
{
  guard let addedAtEpochMillis, addedAtEpochMillis > 0 else { return nil }
  return shortDayLabel(addedAtEpochMillis, nowMillis, zone)
}
internal func libraryLanguageName(_ value: String, locale: Locale = .current) -> String {
  let code = trimmed(value)
  guard regexGroups(#"^[a-zA-Z]{2,3}([-_][a-zA-Z0-9]{2,8})*$"#, code) != nil else { return code }
  let language = Locale(
    identifier: code.replacingOccurrences(of: "_", with: "-", options: .literal))
  guard let lang = language.language.languageCode?.identifier,
    var name = locale.localizedString(forLanguageCode: lang)
  else { return code }
  var qualifiers: [String] = []
  if let script = language.language.script?.identifier,
    code.split(whereSeparator: { $0 == "-" || $0 == "_" }).contains(where: { $0.count == 4 }),
    let scriptName = locale.localizedString(forScriptCode: script)
  {
    qualifiers.append(scriptName)
  }
  if let region = language.region?.identifier,
    let regionName = locale.localizedString(forRegionCode: region)
  {
    qualifiers.append(regionName)
  }
  if !qualifiers.isEmpty { name += " (\(qualifiers.joined(separator: ", ")))" }
  guard nonblank(name) != nil, caseInsensitiveCompare(name, code) != 0 else { return code }
  return name.prefix(1).capitalized(with: locale) + name.dropFirst()
}
internal func libraryRegexReplace(_ text: String, _ pattern: String, _ replacement: String)
  -> String
{
  guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
  return regex.stringByReplacingMatches(
    in: text, range: NSRange(location: 0, length: text.utf16.count), withTemplate: replacement)
}
internal func plainTextDescription(_ raw: String) -> String {
  var text = libraryRegexReplace(
    raw, #"\[([^\]]+)]\((?:https?://|www\.)[^) \t\n\x0B\f\r]*\)"#, "$1")
  text = libraryRegexReplace(text, #"<[bB][rR][ \t\n\x0B\f\r]*/?>"#, "\n")
  text = libraryRegexReplace(text, #"</([pP]|[dD][iI][vV]|[lL][iI]|[hH][1-6])>"#, "\n")
  text = libraryRegexReplace(text, "<[^>]*>", "")
  for (from, to) in [
    ("&nbsp;", " "), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&lt;", "<"),
    ("&gt;", ">"), ("&amp;", "&"),
  ] { text = text.replacingOccurrences(of: from, with: to, options: .literal) }
  text = text.replacingOccurrences(of: "\r\n", with: "\n", options: .literal).replacingOccurrences(
    of: "\r", with: "\n", options: .literal)
  text = text.components(separatedBy: "\n").map(trimmed).joined(separator: "\n")
  return trimmed(libraryRegexReplace(text, "\n{2,}", "\n"))
}
internal struct LibraryBookPageRelated: Hashable, Sendable {
  var seriesName: String? = nil
  var seriesPosition: LibrarySeriesPosition? = nil
  var moreInSeries: [ReadableItem] = []
  var authorName: String? = nil
  var moreByAuthor: [ReadableItem] = []
  var similar: [ReadableItem] = []
  var issueIds: ModelStringSet = []
  var issues: [ReadableItem] = []
  var seriesByline: String?

  func partialDownloadLabel(_ available: ModelStringSet) -> String? {
    let count = issueIds.count(where: available.contains)
    guard count > 0, count < issueIds.count else { return nil }
    return "\(count) of \(issueIds.count) issues on device"
  }
}

private func seriesMembers(_ item: ReadableItem, _ pool: [ReadableItem]) -> [ReadableItem] {
  guard item.isSeriesContainer, let key = item.remoteId else { return [] }
  let members = distinctBy(pool.filter {
    $0.sourceType == item.sourceType && $0.belongsToSeries(key)
  }) { textKey($0.id) }
  guard members.count == item.issueCount else { return [] }
  return members.sortedInCanonicalSeriesIssueOrder()
}
internal func libraryBookPageRelated(item: ReadableItem, pool: [ReadableItem])
  -> LibraryBookPageRelated
{
  let candidates = pool.filter {
    $0.sourceType == item.sourceType && $0.isSeriesContainer == item.isSeriesContainer
  }
  let facets = item.facetMetadata()
  let seriesName = item.isSeriesContainer ? nil : facets.series.first
  var members: [ReadableItem] = []
  if let name = seriesName {
    members = candidates.filter {
      $0.facetMetadata().series.contains { caseInsensitiveCompare($0, name) == 0 }
    }
    if !members.contains(where: { textEquals($0.id, item.id) }) { members.append(item) }
    members = distinctBy(members) { textKey($0.id) }.sortedInCanonicalSeriesIssueOrder()
  }
  let position = members.firstIndex { textEquals($0.id, item.id) }.flatMap {
    members.count > 1 ? LibrarySeriesPosition(index: $0 + 1, count: members.count) : nil
  }
  let more = Array(members.filter { !textEquals($0.id, item.id) }.prefix(12))
  var shown = ModelStringSet([item.id] + more.map(\.id))
  let author = (facets.authors + facets.writers).first
  var byAuthor: [ReadableItem] = []
  if let author {
    let works = candidates.filter { other in
      let f = other.facetMetadata()
      return !shown.contains(other.id)
        && !f.series.contains { s in seriesName.map { caseInsensitiveCompare(s, $0) == 0 } == true }
        && (f.authors + f.writers).contains { caseInsensitiveCompare($0, author) == 0 }
    }
    var groups = ModelStringMap<[ReadableItem]>()
    for work in works {
      groups[work.facetMetadata().series.first.map(rootLower) ?? work.id, default: []].append(work)
    }
    byAuthor = Array(
      groups.values.compactMap { $0.sortedInCanonicalSeriesIssueOrder().first }.sorted {
        textLess(rootLower($0.libraryPrimaryText()), rootLower($1.libraryPrimaryText()))
      }.prefix(12))
  }
  for work in byAuthor { shown.insert(work.id) }
  let themes = ModelStringSet((facets.genres + facets.tags).map(rootLower))
  var similar: [ReadableItem] = []
  if themes.count >= 2 {
    let scored = candidates.filter { !shown.contains($0.id) }.map { other in
      let f = other.facetMetadata()
      return (
        other, ModelStringSet((f.genres + f.tags).map(rootLower)).filter(themes.contains).count
      )
    }.filter { $0.1 >= 2 }.sorted {
      $0.1 != $1.1 ? $0.1 > $1.1 : textLess(rootLower($0.0.title), rootLower($1.0.title))
    }
    similar = Array(
      distinctBy(scored.map(\.0)) {
        textKey($0.facetMetadata().series.first.map(rootLower) ?? $0.id)
      }.prefix(8))
  }
  let issues = seriesMembers(item, pool)
  let seriesByline = issues.first.flatMap { first -> String? in
    let writers = first.facetMetadata().writers
    guard !writers.isEmpty, issues.dropFirst().allSatisfy({
      $0.facetMetadata().writers.map(textKey) == writers.map(textKey)
    }) else { return nil }
    return writers.joined(separator: ", ")
  }
  return LibraryBookPageRelated(
    seriesName: seriesName, seriesPosition: position, moreInSeries: more,
    authorName: byAuthor.isEmpty ? nil : author, moreByAuthor: byAuthor, similar: similar,
    issueIds: ModelStringSet(issues.map(\.id)), issues: Array(issues.prefix(6)), seriesByline: seriesByline)
}

extension LibraryBookPageFact {
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.label) == textKey(rhs.label)
      && textKey(lhs.value) == textKey(rhs.value)
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.label))
    hasher.combine(textKey(self.value))
  }
}

extension LibraryBookPageText {
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title)
      && lhs.seriesLine.map(textKey) == rhs.seriesLine.map(textKey)
      && lhs.creators.map(textKey) == rhs.creators.map(textKey)
      && textKey(lhs.primaryAction) == textKey(rhs.primaryAction)
      && lhs.progressLine.map(textKey) == rhs.progressLine.map(textKey)
      && lhs.progressPages.map(textKey) == rhs.progressPages.map(textKey)
      && lhs.description.map(textKey) == rhs.description.map(textKey)
      && lhs.genres.map(textKey) == rhs.genres.map(textKey)
      && lhs.tags.map(textKey) == rhs.tags.map(textKey)
      && lhs.locations.map(textKey) == rhs.locations.map(textKey)
      && lhs.facts == rhs.facts
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.title))
    hasher.combine(self.seriesLine.map(textKey))
    hasher.combine(self.creators.map(textKey))
    hasher.combine(textKey(self.primaryAction))
    hasher.combine(self.progressLine.map(textKey))
    hasher.combine(self.progressPages.map(textKey))
    hasher.combine(self.description.map(textKey))
    hasher.combine(self.genres.map(textKey))
    hasher.combine(self.tags.map(textKey))
    hasher.combine(self.locations.map(textKey))
    hasher.combine(self.facts)
  }
}

extension LibraryReadDay {
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.text) == textKey(rhs.text)
      && lhs.isDate == rhs.isDate
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.text))
    hasher.combine(self.isDate)
  }
}

extension LibraryBookPageRelated {
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.seriesName.map(textKey) == rhs.seriesName.map(textKey)
      && lhs.seriesPosition == rhs.seriesPosition
      && lhs.moreInSeries == rhs.moreInSeries
      && lhs.authorName.map(textKey) == rhs.authorName.map(textKey)
      && lhs.moreByAuthor == rhs.moreByAuthor
      && lhs.similar == rhs.similar
      && lhs.issueIds == rhs.issueIds
      && lhs.issues == rhs.issues
      && lhs.seriesByline.map(textKey) == rhs.seriesByline.map(textKey)
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(self.seriesName.map(textKey))
    hasher.combine(self.seriesPosition)
    hasher.combine(self.moreInSeries)
    hasher.combine(self.authorName.map(textKey))
    hasher.combine(self.moreByAuthor)
    hasher.combine(self.similar)
    hasher.combine(self.issueIds)
    hasher.combine(self.issues)
    hasher.combine(self.seriesByline.map(textKey))
  }
}
