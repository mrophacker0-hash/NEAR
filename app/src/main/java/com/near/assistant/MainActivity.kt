package com.near.assistant

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import com.near.assistant.ui.navigation.NearNavHost
import com.near.assistant.ui.theme.NearTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            NearTheme {
                Surface(modifier = Modifier.fillMaxSize()) {
                    NearNavHost()
                }
            }
        }
    }
}
