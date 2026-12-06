package com.near.assistant.data.repository

import com.near.assistant.data.local.MemoryFactDao
import com.near.assistant.data.local.MemoryFactEntity
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

data class MemoryFact(val id: Long, val content: String, val createdAt: Long)

class MemoryRepository(private val dao: MemoryFactDao) {

    val facts: Flow<List<MemoryFact>> = dao.observeFacts().map { entities ->
        entities.map { MemoryFact(it.id, it.content, it.createdAt) }
    }

    suspend fun allOnce(): List<MemoryFact> =
        dao.getAllOnce().map { MemoryFact(it.id, it.content, it.createdAt) }

    suspend fun add(content: String) {
        dao.insert(MemoryFactEntity(content = content, createdAt = System.currentTimeMillis()))
    }

    suspend fun delete(id: Long) {
        dao.delete(id)
    }

    suspend fun clearAll() {
        dao.clearAll()
    }
}
