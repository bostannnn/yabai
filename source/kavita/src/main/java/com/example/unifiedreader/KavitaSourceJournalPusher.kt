package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.kavita.KavitaRemoteJournalPusher
import com.example.unifiedreader.data.repository.RemoteSyncArtifact
import com.example.unifiedreader.data.repository.SourceRemoteJournalPusher
import com.example.unifiedreader.journal.JournalRepository
import javax.inject.Inject

class KavitaSourceJournalPusher @Inject constructor(
    sessionClient: KavitaJournalSessionClientAdapter,
    journalRepository: JournalRepository,
) : SourceRemoteJournalPusher {
    private val pusher = KavitaRemoteJournalPusher(sessionClient, journalRepository)
    override val sourceType = SourceType.KAVITA
    override val supportedArtifacts = setOf(RemoteSyncArtifact.JOURNAL_ENTRY)

    override suspend fun pushPendingJournalEntries(
        items: List<ReadableItem>,
        artifacts: Set<RemoteSyncArtifact>,
    ): List<Throwable> = pusher.pushPendingJournalEntries(
        items = items,
        pushJournalEntries = RemoteSyncArtifact.JOURNAL_ENTRY in artifacts,
    )
}
