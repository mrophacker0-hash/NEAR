package com.near.assistant.data.repository

import com.near.assistant.data.local.AutomationLogDao
import com.near.assistant.data.local.AutomationLogEntity
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

data class AutomationLogItem(val description: String, val success: Boolean, val timestamp: Long)

class AutomationLogRepository(private val dao: AutomationLogDao) {

    val recentEntries: Flow<List<AutomationLogItem>> = dao.observeRecent().map { entities ->
        entities.map { AutomationLogItem(it.description, it.success, it.timestamp) }
    }

    suspend fun log(description: String, success: Boolean) {
        dao.insert(
            AutomationLogEntity(
                description = description,
                success = success,
                timestamp = System.currentTimeMillis()
            )
        )
    }

    suspend fun clear() {
        dao.clearAll()
    }
}
