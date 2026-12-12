import CoreCommon
import DataRepository
import FeatureDownloads
import Synchronization

public final class AppStartupInitializer: AppStartupTasks {
  private let initialized = Mutex(false)
  private let initializationMutex = AsyncMutex()
  private let queue: RemoteDownloadQueueController
  private let policy: RemoteSourceConnectivityPolicy

  public init(
    remoteDownloadQueueController: RemoteDownloadQueueController,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    queue = remoteDownloadQueueController
    policy = remoteSourceConnectivityPolicy
  }

  public func initialize() async throws {
    if initialized.withLock({ $0 }) { return }
    try await initializationMutex.withLock { [self] in
      if initialized.withLock({ $0 }) { return }
      // LocalDocumentBootstrapper and ReaderStateBootstrapper migrate legacy Android data.
      // Neither migration applies to an iOS install.
      _ = try await queue.ensureScheduled(canScheduleSource: policy.canScheduleDownload)
      initialized.withLock { $0 = true }
    }
  }
}
