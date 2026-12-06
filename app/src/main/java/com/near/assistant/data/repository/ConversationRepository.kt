package com.near.assistant.data.repository

import com.near.assistant.ai.ChatMessage
import com.near.assistant.data.local.ConversationDao
import com.near.assistant.data.local.ConversationMessageEntity

class ConversationRepository(private val dao: ConversationDao) {

    suspend fun allOnce(): List<ChatMessage> = dao.getAllOnce().map { it.toChatMessage() }

    /** Entities (with timestamps) for export — ChatMessage itself carries no timestamp. */
    suspend fun allEntitiesOnce(): List<ConversationMessageEntity> = dao.getAllOnce()

    suspend fun append(message: ChatMessage) {
        dao.insert(message.toEntity())
    }

    suspend fun clear() {
        dao.clearAll()
    }

    private fun ConversationMessageEntity.toChatMessage() = ChatMessage(
        role = ChatMessage.Role.valueOf(role),
        text = text,
        detectedLanguage = detectedLanguage
    )

    private fun ChatMessage.toEntity() = ConversationMessageEntity(
        role = role.name,
        text = text,
        detectedLanguage = detectedLanguage,
        timestamp = System.currentTimeMillis()
    )
}
