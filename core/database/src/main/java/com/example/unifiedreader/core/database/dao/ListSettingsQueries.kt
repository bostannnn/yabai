package com.example.unifiedreader.core.database.dao

import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import com.example.unifiedreader.core.database.entity.ListSettingEntity
import kotlinx.coroutines.flow.Flow

internal interface ListSettingsQueries {
    @Query("SELECT * FROM list_settings WHERE `key` LIKE :prefix || '%' ORDER BY rowid")
    fun settingsWithPrefix(prefix: String): List<ListSettingEntity>

    @Query("SELECT value FROM list_settings WHERE `key` = :key")
    fun settingValue(key: String): String?

    @Query("DELETE FROM list_settings WHERE `key` = :key AND value = :value")
    fun deleteSettingIfCurrent(key: String, value: String): Int

    @Query("SELECT * FROM list_settings")
    fun observeSettings(): Flow<List<ListSettingEntity>>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    fun upsertSetting(setting: ListSettingEntity)
}
