import FeatureReaderCore

func shouldFlushEpubReaderProgress(navigatorShowedBook: Bool, restoreProgressSnapshot: ReaderProgressSnapshot?, currentLocator: EpubLocator?, currentPage: Int, currentProgress: Double) -> Bool {
    navigatorShowedBook && (restoreProgressSnapshot != nil || currentLocator != nil || currentPage > 0 || currentProgress > 0)
}
