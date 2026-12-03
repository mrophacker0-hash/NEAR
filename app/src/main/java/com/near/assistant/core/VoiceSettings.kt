package com.near.assistant.core

data class VoiceSettings(
    val autoSpeak: Boolean = true,
    val speechRate: Float = 1.0f,
    val pitch: Float = 1.0f,
    val voiceName: String? = null
)
