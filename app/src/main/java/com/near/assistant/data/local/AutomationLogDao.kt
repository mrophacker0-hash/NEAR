package com.near.assistant.data.local

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface AutomationLogDao {
    @Query("SELECT * FROM automation_log ORDER BY timestamp DESC LIMIT 50")
    fun observeRecent(): Flow<List<AutomationLogEntity>>

    @Insert
    suspend fun insert(entry: AutomationLogEntity): Long

    @Query("DELETE FROM automation_log")
    suspend fun clearAll()
}
