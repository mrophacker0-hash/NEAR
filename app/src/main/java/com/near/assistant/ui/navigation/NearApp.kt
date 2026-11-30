package com.near.assistant.ui.navigation

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Menu
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController

/**
 * Milestone 1 shipped routes with no visible way to switch between them.
 * This adds the minimal chrome needed to actually reach every screen — a
 * nicer nav pattern (bottom bar, drawer) can replace this later.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NearApp() {
    val navController = rememberNavController()
    var menuExpanded by remember { mutableStateOf(false) }
    val backStackEntry by navController.currentBackStackEntryAsState()
    val currentRoute = backStackEntry?.destination?.route
    val currentLabel = NearDestination.entries.firstOrNull { it.route == currentRoute }?.label ?: "NEAR"

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(currentLabel) },
                navigationIcon = {
                    IconButton(onClick = { menuExpanded = true }) {
                        Icon(Icons.Default.Menu, contentDescription = "Navigate")
                    }
                    DropdownMenu(expanded = menuExpanded, onDismissRequest = { menuExpanded = false }) {
                        NearDestination.entries.forEach { destination ->
                            DropdownMenuItem(
                                text = { Text(destination.label) },
                                onClick = {
                                    menuExpanded = false
                                    navController.navigate(destination.route) {
                                        launchSingleTop = true
                                    }
                                }
                            )
                        }
                    }
                }
            )
        }
    ) { innerPadding ->
        NearNavHost(
            navController = navController,
            modifier = Modifier.padding(innerPadding)
        )
    }
}
