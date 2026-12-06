package com.near.assistant.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey

/**
 * Long-term memory. Only ever populated by the user explicitly typing a
 * fact into the Memory screen — there is no automatic extraction from
 * conversations, which is what keeps this "user-approved" by
 * construction rather than needing a separate approval step.
 */
@Entity(tableName = "memory_facts")
data class MemoryFactEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val content: String,
    val createdAt: Long
)
