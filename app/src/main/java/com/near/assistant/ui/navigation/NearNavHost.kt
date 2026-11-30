package com.near.assistant.ui.navigation

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.near.assistant.ui.about.AboutScreen
import com.near.assistant.ui.aisettings.AiSettingsScreen
import com.near.assistant.ui.automationscreen.AutomationScreen
import com.near.assistant.ui.chat.ChatScreen
import com.near.assistant.ui.devicecontrol.DeviceControlScreen
import com.near.assistant.ui.history.HistoryScreen
import com.near.assistant.ui.memoryscreen.MemoryScreen
import com.near.assistant.ui.permissions.PermissionsScreen
import com.near.assistant.ui.security.SecurityPrivacyScreen
import com.near.assistant.ui.voicesettings.VoiceSettingsScreen

@Composable
fun NearNavHost(
    navController: NavHostController = rememberNavController(),
    modifier: Modifier = Modifier
) {
    NavHost(
        navController = navController,
        startDestination = NearDestination.Chat.route,
        modifier = modifier
    ) {
        composable(NearDestination.Chat.route) { ChatScreen() }
        composable(NearDestination.History.route) { HistoryScreen() }
        composable(NearDestination.Memory.route) { MemoryScreen() }
        composable(NearDestination.DeviceControl.route) { DeviceControlScreen() }
        composable(NearDestination.Automation.route) { AutomationScreen() }
        composable(NearDestination.VoiceSettings.route) { VoiceSettingsScreen() }
        composable(NearDestination.AiSettings.route) { AiSettingsScreen() }
        composable(NearDestination.SecurityPrivacy.route) { SecurityPrivacyScreen() }
        composable(NearDestination.Permissions.route) { PermissionsScreen() }
        composable(NearDestination.About.route) { AboutScreen() }
    }
}
