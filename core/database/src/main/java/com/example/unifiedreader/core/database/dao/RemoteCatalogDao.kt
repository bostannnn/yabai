package com.example.unifiedreader.core.database.dao

import androidx.paging.PagingSource
import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.RawQuery
import androidx.room.Transaction
import androidx.room.Update
import androidx.sqlite.db.SupportSQLiteQuery
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.LibraryEntity
import com.example.unifiedreader.core.database.entity.LibraryGridRootEntity
import com.example.unifiedreader.core.database.entity.LibraryMemberBadgeProjection
import com.example.unifiedreader.core.database.entity.LibraryRootFacetEntity
import com.example.unifiedreader.core.database.entity.LibraryRootMemberEntity
import com.example.unifiedreader.core.database.entity.ReadableItemEntity
import com.example.unifiedreader.core.database.entity.ReadingProgressEntity
import com.example.unifiedreader.core.database.entity.ReadableItemLibraryEntity
import com.example.unifiedreader.core.database.entity.RemoteCatalogSyncGroupEntity
import com.example.unifiedreader.core.database.entity.RemoteLibraryCacheEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toGridRootEntity
import com.example.unifiedreader.core.database.entity.toMemberEntities
import com.example.unifiedreader.core.database.entity.toRootFacetEntities
import com.example.unifiedreader.core.model.LibraryAlphabetBucket
import com.example.unifiedreader.core.model.LibraryGridRoot
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.deriveGridRootsWithMembers
import com.example.unifiedreader.core.model.profile
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.coroutines.flow.map

internal const val SQLITE_BIND_SAFE_CHUNK_SIZE = 900

@Dao
abstract class RemoteCatalogDao(private val database: UnifiedReaderDatabase?) {
    @Query("SELECT * FROM libraries ORDER BY title COLLATE NOCASE ASC")
    abstract fun getLibraries(): List<LibraryEntity>

    @Query("SELECT * FROM libraries ORDER BY title COLLATE NOCASE ASC")
    abstract fun observeLibraries(): Flow<List<LibraryEntity>>

    @Query("SELECT * FROM readable_items ORDER BY title COLLATE NOCASE ASC")
    abstract fun getItems(): List<ReadableItemEntity>

    @Query("SELECT * FROM readable_items ORDER BY title COLLATE NOCASE ASC")
    abstract fun observeItems(): Flow<List<ReadableItemEntity>>

    @Query("SELECT * FROM readable_items WHERE sourceType = :sourceType ORDER BY title COLLATE NOCASE ASC")
    abstract fun getItemsForSourceType(sourceType: String): List<ReadableItemEntity>

    @Query(READABLE_ITEM_LIBRARY_SELECT + " ORDER BY title COLLATE NOCASE ASC")
    abstract fun getLibraryItems(): List<ReadableItemLibraryEntity>

    @Query(READABLE_ITEM_LIBRARY_SELECT + " ORDER BY title COLLATE NOCASE ASC")
    abstract fun observeLibraryItems(): Flow<List<ReadableItemLibraryEntity>>

    // The full query can take seconds. Bracket it with short transactions so a bounded startup
    // read and writes can proceed. A concurrent structural commit invalidates the query again.
    private var revision = 0L
    private var readOrder = 0L

    @Transaction
    open fun catalogRevision(): Long = revision

    @Transaction
    open fun statusSnapshot(): CatalogStatusSnapshot =
        CatalogStatusSnapshot(revision, ++readOrder, database?.readingStatusDao()?.current().orEmpty())

    fun statusesFor(ids: List<String>) = database?.readingStatusDao()?.forItems(ids).orEmpty()

    // Treat asynchronous emissions as wakeups. A delayed Room payload cannot undo a later read.
    fun observeStatusSnapshots(): Flow<CatalogStatusSnapshot> =
        database?.readingStatusDao()?.observeChanges()?.map { statusSnapshot() } ?: emptyFlow()

    @Query("SELECT EXISTS(SELECT 1 FROM readable_items)")
    protected abstract fun observeStructure(): Flow<Boolean>

    open fun observeCatalogRows(): Flow<Pair<Long, List<ReadableItemLibraryEntity>>> =
        observeStructure().map { catalogRevision() to getLibraryItems() }

    @Query(READABLE_ITEM_LIBRARY_SELECT + " WHERE sourceType = :sourceType ORDER BY title COLLATE NOCASE ASC")
    abstract fun getLibraryItemsForSourceType(sourceType: String): List<ReadableItemLibraryEntity>

    @Query(READABLE_ITEM_LIBRARY_SELECT + " WHERE id IN (:itemIds)")
    abstract fun getLibraryItemsByIds(itemIds: List<String>): List<ReadableItemLibraryEntity>

    @Query(READABLE_ITEM_LIBRARY_SELECT + " WHERE id = :itemId LIMIT 1")
    abstract fun getLibraryItemById(itemId: String): ReadableItemLibraryEntity?

    /**
     * The bounded item set the library shelves need for [sourceType]: every catalog item that shares a
     * grid root (series container or standalone) with an item that has reading progress. This is exactly
     * what the in-memory shelves computer keeps from the full catalog — Continue Reading / Recently
     * Finished need the progressed items, and Next-In-Series needs each active series' full ordered issue
     * list to find the next unstarted one — so the computer can run over this instead of scanning all of
     * [getLibraryItems]. Bounded by (progressed items x series size), not the catalog size.
     */
    @Query(
        READABLE_ITEM_LIBRARY_SELECT + """
         WHERE sourceType = :sourceType AND id IN (
             SELECT m.itemId FROM library_root_members m
             WHERE m.sourceType = :sourceType AND m.rootId IN (
                 SELECT DISTINCT active.rootId FROM library_root_members active
                 INNER JOIN reading_progress p ON p.itemId = active.itemId
                 WHERE active.sourceType = :sourceType
             )
         )
        """,
    )
    abstract fun getShelvesInputItems(sourceType: String): List<ReadableItemLibraryEntity>

    /**
     * The catalog items that make up [rootIds] — a bounded set of grid roots (the visible paged
     * window): each container root's issues and each standalone root's own item, via
     * `library_root_members`. Bounded by (window size x series size), so the paged card badges
     * (progress / rating / download rollups) can be resolved for just the visible roots instead of
     * scanning the full catalog. Selects only the columns those rollups need
     * ([LibraryMemberBadgeProjection]) — not the wide `readable_items` projection — so a window's
     * members load cheaply on the cold-start path.
     */
    @Query(
        """
        SELECT id, sourceType, libraryId, remoteId, remoteFileId, remoteFileType, comicSeries, title, format, kind, pageCount
        FROM readable_items
        WHERE sourceType = :sourceType AND id IN (
            SELECT m.itemId FROM library_root_members m
            WHERE m.sourceType = :sourceType AND m.rootId IN (:rootIds)
        )
        """,
    )
    abstract fun getMemberBadgeProjectionsForRoots(
        sourceType: String,
        rootIds: List<String>,
    ): List<LibraryMemberBadgeProjection>

    @Query("SELECT r.* ${LibraryGridSql.ROOTS} ORDER BY ${LibraryGridSql.TITLE}")
    abstract fun getGridRootsForSourceType(sourceType: String): List<LibraryGridRootEntity>

    // The three alphabet-rail sorts page by their precomputed case-folded key (see
    // ReadableItem.librarySortIndexKey), with the same `title` tie-break as the in-memory comparator.
    @Query("SELECT r.* ${LibraryGridSql.ROOTS} ORDER BY r.sortTitleKey ASC, ${LibraryGridSql.TITLE}")
    abstract fun pagingGridRootsByTitle(sourceType: String): PagingSource<Int, LibraryGridRootEntity>

    @Query("SELECT r.* ${LibraryGridSql.ROOTS} ORDER BY r.sortAuthorKey ASC, ${LibraryGridSql.TITLE}")
    abstract fun pagingGridRootsByAuthor(sourceType: String): PagingSource<Int, LibraryGridRootEntity>

    @Query("SELECT r.* ${LibraryGridSql.ROOTS} ORDER BY r.sortSeriesKey ASC, ${LibraryGridSql.TITLE}")
    abstract fun pagingGridRootsBySeries(sourceType: String): PagingSource<Int, LibraryGridRootEntity>

    // Alphabet-rail buckets: how many roots share each first character of the sort key, in sort order.
    // assembleLibraryAlphabetSections turns these into per-letter scroll offsets (bounded to <=~40 rows).
    // Flows, so the rail follows every write to the grid roots (a catalog sync, the post-migration rebuild).
    @Query(
        "SELECT substr(sortTitleKey, 1, 1) AS firstChar, COUNT(*) AS count FROM library_grid_roots " +
            "WHERE sourceType = :sourceType AND sortTitleKey IS NOT NULL " +
            "GROUP BY firstChar ORDER BY MIN(sortTitleKey) ASC",
    )
    abstract fun observeTitleAlphabetBuckets(sourceType: String): Flow<List<LibraryAlphabetBucket>>

    @Query(
        "SELECT substr(sortAuthorKey, 1, 1) AS firstChar, COUNT(*) AS count FROM library_grid_roots " +
            "WHERE sourceType = :sourceType AND sortAuthorKey IS NOT NULL " +
            "GROUP BY firstChar ORDER BY MIN(sortAuthorKey) ASC",
    )
    abstract fun observeAuthorAlphabetBuckets(sourceType: String): Flow<List<LibraryAlphabetBucket>>

    @Query(
        "SELECT substr(sortSeriesKey, 1, 1) AS firstChar, COUNT(*) AS count FROM library_grid_roots " +
            "WHERE sourceType = :sourceType AND sortSeriesKey IS NOT NULL " +
            "GROUP BY firstChar ORDER BY MIN(sortSeriesKey) ASC",
    )
    abstract fun observeSeriesAlphabetBuckets(sourceType: String): Flow<List<LibraryAlphabetBucket>>

    @Query("SELECT r.* ${LibraryGridSql.ROOTS} ORDER BY ${LibraryGridSql.DATE_ADDED}")
    abstract fun pagingGridRootsByDateAdded(sourceType: String): PagingSource<Int, LibraryGridRootEntity>

    @Query("SELECT r.* ${LibraryGridSql.ROOTS_WITH_LAST_READ} ORDER BY ${LibraryGridSql.LAST_READ}")
    abstract fun pagingGridRootsByLastRead(sourceType: String): PagingSource<Int, LibraryGridRootEntity>

    /**
     * Pages grid roots restricted to a content filter (built by [buildFilteredGridRootsQuery] — one
     * `EXISTS` over `library_root_facets` per active dimension), so a filtered library view pages from
     * SQL instead of scanning the in-memory catalog. Observes every table the query can read so Room
     * invalidates the page window when the catalog, facets, or progress change.
     */
    @RawQuery(
        observedEntities = [
            LibraryGridRootEntity::class,
            LibraryRootFacetEntity::class,
            LibraryRootMemberEntity::class,
            ReadingProgressEntity::class,
        ],
    )
    abstract fun pagingGridRootsFiltered(query: SupportSQLiteQuery): PagingSource<Int, LibraryGridRootEntity>

    // Cold-start restore needs just the first [limit] root ids. Date added and last read match
    // paging. The title fallback uses NOCASE directly, without the alphabet rail's sortTitleKey.
    @Query("SELECT r.id ${LibraryGridSql.ROOTS} ORDER BY ${LibraryGridSql.TITLE} LIMIT :limit")
    abstract fun getGridRootIdsByTitle(sourceType: String, limit: Int): List<String>

    @Query("SELECT r.id ${LibraryGridSql.ROOTS} ORDER BY ${LibraryGridSql.DATE_ADDED} LIMIT :limit")
    abstract fun getGridRootIdsByDateAdded(sourceType: String, limit: Int): List<String>

    @Query("SELECT r.id ${LibraryGridSql.ROOTS_WITH_LAST_READ} ORDER BY ${LibraryGridSql.LAST_READ} LIMIT :limit")
    abstract fun getGridRootIdsByLastRead(sourceType: String, limit: Int): List<String>

    @Query("SELECT COUNT(*) FROM library_grid_roots WHERE sourceType IN $KNOWN_CATALOG_SOURCE_TYPES_SQL")
    abstract fun countGridRoots(): Int

    @Query(READABLE_ITEM_LIBRARY_SELECT + " WHERE libraryId = :libraryId ORDER BY title COLLATE NOCASE ASC")
    protected abstract fun getLibraryItemsForLibrary(libraryId: String): List<ReadableItemLibraryEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    abstract fun insertOrReplaceGridRoots(roots: List<LibraryGridRootEntity>)

    @Query("DELETE FROM library_grid_roots WHERE sourceType = :sourceType")
    protected abstract fun deleteGridRootsForSourceType(sourceType: String)

    @Query("DELETE FROM library_grid_roots WHERE sourceType = :sourceType AND libraryId IN (:ids)")
    protected abstract fun deleteGridRootsForLibraries(sourceType: String, ids: List<String>)

    @Query(
        "SELECT DISTINCT value FROM library_root_facets " +
            "WHERE sourceType = :sourceType AND dimension = :dimension",
    )
    abstract fun getDistinctFacetValues(sourceType: String, dimension: String): List<String>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    abstract fun insertOrReplaceRootFacets(facets: List<LibraryRootFacetEntity>)

    @Query("DELETE FROM library_root_facets WHERE sourceType = :sourceType")
    protected abstract fun deleteRootFacetsForSourceType(sourceType: String)

    @Query("DELETE FROM library_root_facets WHERE sourceType = :sourceType AND libraryId IN (:ids)")
    protected abstract fun deleteRootFacetsForLibraries(sourceType: String, ids: List<String>)

    @Query(
        "SELECT itemId FROM library_root_members WHERE rootId = :rootId " +
            "AND sourceType IN $KNOWN_CATALOG_SOURCE_TYPES_SQL",
    )
    abstract fun getMemberItemIds(rootId: String): List<String>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    abstract fun insertOrReplaceRootMembers(members: List<LibraryRootMemberEntity>)

    @Query("DELETE FROM library_root_members WHERE sourceType = :sourceType")
    protected abstract fun deleteRootMembersForSourceType(sourceType: String)

    @Query("DELETE FROM library_root_members WHERE sourceType = :sourceType AND libraryId IN (:ids)")
    protected abstract fun deleteRootMembersForLibraries(sourceType: String, ids: List<String>)

    @Query(
        """
        SELECT * FROM remote_library_cache_entries
        WHERE sourceType = :sourceType AND baseUrl = :baseUrl AND username = :username
        ORDER BY title COLLATE NOCASE ASC
        """,
    )
    abstract fun getCachedLibraries(
        sourceType: String,
        baseUrl: String,
        username: String,
    ): List<RemoteLibraryCacheEntity>

    @Query(
        """
        SELECT * FROM remote_catalog_sync_groups
        WHERE sourceType = :sourceType
        """,
    )
    abstract fun getCatalogSyncGroupsForSourceType(
        sourceType: String,
    ): List<RemoteCatalogSyncGroupEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    abstract fun insertOrReplaceLibraries(libraries: List<LibraryEntity>)

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    protected abstract fun insertBooks(items: List<ReadableItemEntity>)

    @Transaction
    open fun insertOrReplaceItems(items: List<ReadableItemEntity>) {
        insertBooks(items)
        if (items.isNotEmpty()) revision++
    }

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    abstract fun insertOrReplaceCatalogSyncGroups(groups: List<RemoteCatalogSyncGroupEntity>)

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    abstract fun insertOrReplaceCachedLibraries(entries: List<RemoteLibraryCacheEntity>)

    // Clean up after reinsertion so a replacement keeps the surviving books' overrides.
    @Query("DELETE FROM reading_set_aside WHERE NOT EXISTS (SELECT 1 FROM readable_items WHERE id = reading_set_aside.itemId)")
    protected abstract fun removeMissingStatuses()

    @Query(
        """DELETE FROM reading_set_aside WHERE EXISTS
           (SELECT 1 FROM readable_items WHERE id = reading_set_aside.itemId AND sourceType = :sourceType)""",
    )
    abstract fun clearSourceStatuses(sourceType: String)

    @Query("DELETE FROM readable_items WHERE sourceType = :sourceType")
    protected abstract fun deleteItemsForSourceType(sourceType: String): Int

    @Query("DELETE FROM readable_items WHERE sourceType = :sourceType AND id IN (:itemIds)")
    protected abstract fun deleteItemsForSourceTypeByIds(
        sourceType: String,
        itemIds: List<String>,
    ): Int

    @Query("DELETE FROM libraries WHERE sourceType = :sourceType")
    protected abstract fun deleteLibrariesForSourceType(sourceType: String)

    @Query("DELETE FROM remote_catalog_sync_groups WHERE sourceType = :sourceType")
    protected abstract fun deleteCatalogSyncGroupsForSourceType(sourceType: String)

    @Query("DELETE FROM remote_catalog_sync_groups WHERE sourceType = :sourceType AND groupId IN (:groupIds)")
    protected abstract fun deleteCatalogSyncGroupsForSourceTypeByIds(
        sourceType: String,
        groupIds: List<String>,
    )

    @Query(
        """
        DELETE FROM remote_library_cache_entries
        WHERE sourceType = :sourceType AND baseUrl = :baseUrl AND username = :username
        """,
    )
    protected abstract fun deleteCachedLibraries(
        sourceType: String,
        baseUrl: String,
        username: String,
    )

    /**
     * Recompute the persisted grid roots for [sourceType] from the current readable_items, using
     * the shared core:model derivation. Runs inside the catalog write transaction so roots stay
     * coherent with the items they summarize.
     */
    @Transaction
    open fun rebuildGridRootsForSourceType(sourceType: String) {
        deleteGridRootsForSourceType(sourceType)
        deleteRootFacetsForSourceType(sourceType)
        deleteRootMembersForSourceType(sourceType)
        val source = runCatching { SourceType.valueOf(sourceType) }.getOrNull() ?: return
        val sourceItems = getLibraryItemsForSourceType(sourceType).mapNotNull(ReadableItemLibraryEntity::toDomainOrNull)
        insertRoots(deriveGridRootsWithMembers(source, sourceItems))
    }

    private fun insertRoots(gridRoots: List<LibraryGridRoot>) {
        if (gridRoots.isNotEmpty()) {
            val roots = gridRoots.map(LibraryGridRoot::root)
            insertOrReplaceGridRoots(roots.map(ReadableItem::toGridRootEntity))
            insertOrReplaceRootFacets(roots.flatMap(ReadableItem::toRootFacetEntities))
            insertOrReplaceRootMembers(gridRoots.flatMap(LibraryGridRoot::toMemberEntities))
        }
    }

    @Query("SELECT id, libraryId, remoteFileType FROM readable_items WHERE sourceType = :sourceType")
    protected abstract fun seriesFiles(sourceType: String): List<SeriesFile>

    @Update(entity = ReadableItemEntity::class)
    protected abstract fun updateSeriesFiles(rows: List<SeriesUpdate>)

    /** Change only the grouping bit, preserving descriptions and every other catalog field. */
    @Transaction
    open fun regroupLibrary(sourceType: String, libraryId: String, grouped: Boolean) {
        if (sourceType != SourceType.BOOKORBIT.name) return
        val plan = seriesFiles(sourceType).regroupPlan(libraryId, grouped)
        if (plan.updates.isEmpty()) return
        updateSeriesFiles(plan.updates)
        rebuildBatch(SourceType.BOOKORBIT, plan.libraries)
        revision++
    }

    /** A global series can cross libraries. Rebuild the connected libraries together, including
     * those linked by an old membership that a move or a removal just broke. */
    private fun linkedLibraries(source: SourceType, ids: Set<String>): Set<String> {
        if (source.profile.seriesGrouping?.globalSeriesIds != true) return ids
        return seriesFiles(source.name).linkedLibraries(ids)
    }

    @Transaction
    open fun rebuildGridRootsForLibraries(
        sourceType: String,
        libraryIds: Set<String>,
    ) {
        val source = runCatching { SourceType.valueOf(sourceType) }.getOrNull() ?: return
        if (libraryIds.isEmpty()) return
        val batches = if (source.profile.seriesGrouping?.globalSeriesIds == true) {
            listOf(linkedLibraries(source, libraryIds))
        } else {
            libraryIds.map { setOf(it) }
        }
        for (batch in batches) rebuildBatch(source, batch)
    }

    private fun rebuildBatch(source: SourceType, libraries: Set<String>) {
        libraries.chunked(SQLITE_BIND_SAFE_CHUNK_SIZE).forEach { ids ->
            deleteGridRootsForLibraries(source.name, ids)
            deleteRootFacetsForLibraries(source.name, ids)
            deleteRootMembersForLibraries(source.name, ids)
        }
        val items = libraries.flatMap { id ->
            getLibraryItemsForLibrary(id).mapNotNull(ReadableItemLibraryEntity::toDomainOrNull)
        }
        insertRoots(deriveGridRootsWithMembers(source, items))
    }

    /**
     * One-time backfill after the 24->25 migration (or a fresh install): populate grid roots for
     * every source when the table is empty. A no-op once populated; catalog writes keep it current.
     */
    @Transaction
    open fun rebuildAllGridRootsIfEmpty() {
        if (countGridRoots() > 0) return
        SourceType.entries.forEach { source -> rebuildGridRootsForSourceType(source.name) }
    }

    @Transaction
    open fun replaceSourceCatalog(
        sourceType: String,
        libraries: List<LibraryEntity>,
        items: List<ReadableItemEntity>,
        syncGroups: List<RemoteCatalogSyncGroupEntity> = emptyList(),
        statuses: CatalogStatuses? = null,
    ) {
        val removed = deleteItemsForSourceType(sourceType)
        deleteLibrariesForSourceType(sourceType)
        deleteCatalogSyncGroupsForSourceType(sourceType)
        insertOrReplaceLibraries(libraries)
        insertBooks(items)
        if (removed > 0) removeMissingStatuses()
        if (statuses != null) applyStatuses(sourceType, statuses)
        if (syncGroups.isNotEmpty()) {
            insertOrReplaceCatalogSyncGroups(syncGroups)
        }
        rebuildGridRootsForSourceType(sourceType)
        if (removed > 0 || items.isNotEmpty()) revision++
    }

    @Transaction
    open fun applyCatalogChanges(delta: CatalogDelta) {
        val changed = delta.hasCatalogChanges && writeCatalogRows(delta)
        applyStatuses(delta.sourceType.name, delta.statuses)
        if (changed) revision++
    }

    private fun applyStatuses(source: String, statuses: CatalogStatuses) {
        if (source == SourceType.BOOKORBIT.name || source == SourceType.GRIMMORY.name) {
            database?.readingStatusDao()?.applyChanges(statuses)
        }
    }

    @Transaction
    open fun applySourceCatalogDelta(
        sourceType: String,
        libraries: List<LibraryEntity>,
        upsertItems: List<ReadableItemEntity>,
        removeItemIds: List<String> = emptyList(),
        syncGroups: List<RemoteCatalogSyncGroupEntity> = emptyList(),
        removeSyncGroupIds: List<String> = emptyList(),
    ) {
        applyCatalogChanges(
            CatalogDelta(
                SourceType.valueOf(sourceType), libraries, upsertItems, removeItemIds.toSet(), syncGroups, removeSyncGroupIds.toSet(),
            ),
        )
    }

    private fun writeCatalogRows(delta: CatalogDelta): Boolean {
        val sourceType = delta.sourceType.name
        val upsertItems = delta.upsertItems
        // Capture the libraries touched by this delta (including the pre-image libraryId of each
        // upserted/removed item, so a library that loses its last item — or an item that moves
        // libraries — is recomputed too) before the item rows change.
        val affectedLibraryIds = mutableSetOf<String>()
        val preImageItemIds = upsertItems.map(ReadableItemEntity::id) + delta.removeItemIds
        preImageItemIds.chunked(SQLITE_BIND_SAFE_CHUNK_SIZE).forEach { chunk ->
            getLibraryItemsByIds(chunk).forEach { item -> affectedLibraryIds.add(item.libraryId) }
        }
        upsertItems.forEach { item -> affectedLibraryIds.add(item.libraryId) }
        if (preImageItemIds.isNotEmpty()) {
            val linked = linkedLibraries(delta.sourceType, affectedLibraryIds)
            if (linked !== affectedLibraryIds) affectedLibraryIds.addAll(linked)
        }

        deleteLibrariesForSourceType(sourceType)
        insertOrReplaceLibraries(delta.libraries)
        val removed = delta.removeItemIds.chunked(SQLITE_BIND_SAFE_CHUNK_SIZE).sumOf { chunk ->
            deleteItemsForSourceTypeByIds(sourceType, chunk)
        }
        if (upsertItems.isNotEmpty()) insertBooks(upsertItems)
        if (removed > 0) removeMissingStatuses()
        if (delta.removeSyncGroupIds.isNotEmpty()) {
            delta.removeSyncGroupIds.chunked(SQLITE_BIND_SAFE_CHUNK_SIZE).forEach { chunk ->
                deleteCatalogSyncGroupsForSourceTypeByIds(sourceType, chunk)
            }
        }
        if (delta.syncGroups.isNotEmpty()) {
            insertOrReplaceCatalogSyncGroups(delta.syncGroups)
        }
        if (affectedLibraryIds.isNotEmpty()) {
            rebuildGridRootsForLibraries(sourceType, affectedLibraryIds)
        }
        return removed > 0 || upsertItems.isNotEmpty()
    }

    @Transaction
    open fun replaceCachedLibraries(
        sourceType: String,
        baseUrl: String,
        username: String,
        entries: List<RemoteLibraryCacheEntity>,
    ) {
        deleteCachedLibraries(
            sourceType = sourceType,
            baseUrl = baseUrl,
            username = username,
        )
        if (entries.isNotEmpty()) {
            insertOrReplaceCachedLibraries(entries)
        }
    }
}
