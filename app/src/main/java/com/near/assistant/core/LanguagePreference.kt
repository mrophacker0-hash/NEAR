package com.near.assistant.core

/**
 * The user's chosen reply language, editable from AI Settings and
 * persisted via LanguagePreferenceStore. AUTO lets Gemini mirror
 * whatever language/script the user writes in (see
 * PersonalityConfig.systemInstructionFor).
 */
enum class LanguagePreference(val label: String) {
    AUTO("Auto-detect"),
    ENGLISH("English"),
    BANGLA("Bangla (বাংলা)"),
    HINDI("Hindi (हिन्दी)")
}
