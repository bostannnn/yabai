import Foundation

struct JournalRatingsModel: Hashable, Sendable {
    let halves: [Int]
    let average: Double
    let only: JournalItemSummary?
    let waiting: [JournalItemSummary]
    var count: Int { halves.reduce(0, +) }

    var spokenCounts: String {
        let labels = halves.enumerated().compactMap { index, count in
            count > 0 ? "\(halfStarLabel(index + 1)) stars: \(count)" : nil
        }
        return "Average \(formatJournalAverage(average)). " + labels.joined(separator: ", ")
    }
}

func halfStarLabel(_ half: Int) -> String {
    "\(half / 2)" + (half.isMultiple(of: 2) ? "" : ".5")
}

extension JournalPeriodOverview {
    func ratings(reading: JournalWhatYouRead) -> JournalRatingsModel? {
        let rated = browserTitles(reading: reading, waitingOnly: nil)
        let waiting = finishedItemsNeedingRating(self)
        guard !rated.isEmpty || !waiting.isEmpty else { return nil }
        let scores = rated.compactMap { $0.summary.entry?.rating }.map { min(10, max(1, $0)) }
        let halves = (1...10).map { score in scores.count { $0 == score } }
        return .init(halves: halves, average: Double(scores.reduce(0, +)) / Double(max(1, scores.count)) / 2,
                     only: rated.count == 1 ? rated.first?.summary : nil, waiting: waiting)
    }
}
