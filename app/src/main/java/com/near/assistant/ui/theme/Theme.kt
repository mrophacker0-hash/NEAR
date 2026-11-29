package com.near.assistant.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable

private val NearDarkColorScheme = darkColorScheme(
    primary = NearCyanAccent,
    secondary = NearBlueAccent,
    background = NearBackground,
    surface = NearSurface,
    surfaceVariant = NearSurfaceVariant,
    onBackground = NearOnDark,
    onSurface = NearOnDark,
    error = NearError
)

/**
 * NEAR ships dark-only for Milestone 1, per the brief's visual direction
 * (black/charcoal surfaces, blue/cyan accents). Light theme is out of
 * scope until explicitly requested.
 */
@Composable
fun NearTheme(
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = NearDarkColorScheme,
        typography = NearTypography,
        content = content
    )
}
