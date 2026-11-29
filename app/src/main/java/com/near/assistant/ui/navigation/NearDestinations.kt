package com.near.assistant.ui.navigation

/**
 * Every top-level screen NEAR currently has, per Section 14 of the brief.
 * Milestone 1 wires navigation between empty stubs; each screen gains real
 * content in its corresponding later milestone.
 */
enum class NearDestination(val route: String, val label: String) {
    Chat("chat", "Chat"),
    History("history", "History"),
    Memory("memory", "Memory"),
    DeviceControl("device_control", "Device Control"),
    Automation("automation", "Automation"),
    VoiceSettings("voice_settings", "Voice Settings"),
    AiSettings("ai_settings", "AI Settings"),
    SecurityPrivacy("security_privacy", "Security & Privacy"),
    Permissions("permissions", "Permissions"),
    About("about", "About NEAR")
}
