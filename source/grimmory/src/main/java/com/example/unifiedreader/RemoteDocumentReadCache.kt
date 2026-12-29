package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import dagger.hilt.android.qualifiers.ApplicationContext
import java.io.File
import javax.inject.Inject

class RemoteDocumentReadCache @Inject constructor(
    @ApplicationContext context: Context,
    private val grimmoryApiFactory: GrimmoryApiFactory,
    private val grimmoryCredentialStore: GrimmoryCredentialStore,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
) : ServerDocumentReadCache<GrimmoryStoredSession>(
    context, SourceType.GRIMMORY, grimmoryCredentialStore, remoteSourceConnectivityPolicy,
) {
    private val runner = GrimmoryStoredSessionRequestRunner(grimmoryCredentialStore)

    override suspend fun download(session: GrimmoryStoredSession, item: ReadableItem, temporaryFile: File) {
        runWithStoredSessionAddressFailover(grimmoryCredentialStore, session, grimmoryApiFactory::create) { api, active ->
            runner.run(api, active) { token ->
                api.downloadBookContent(
                    accessToken = token,
                    bookId = checkNotNull(item.remoteId),
                    bookType = item.remoteFileType ?: item.format.name,
                    destination = temporaryFile,
                )
            }
        }
    }
}
