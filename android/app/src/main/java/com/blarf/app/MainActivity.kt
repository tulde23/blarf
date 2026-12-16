package com.blarf.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.Box
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import com.blarf.app.filters.Emoji
import com.blarf.app.photo.PhotoFiles
import com.blarf.app.ui.CameraScreen
import com.blarf.app.ui.SplashScreen
import kotlin.concurrent.thread

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val clear = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
        enableEdgeToEdge(clear, clear)
        Emoji.prepare(this)
        // After a share the copy has to outlive this screen, so it goes on the next fresh start.
        if (savedInstanceState == null) thread { PhotoFiles.forgetShared(applicationContext) }

        setContent {
            MaterialTheme(darkColorScheme()) {
                var splash by rememberSaveable { mutableStateOf(true) }
                Box {
                    CameraScreen(started = !splash)
                    AnimatedVisibility(splash, enter = EnterTransition.None, exit = fadeOut(tween(350))) {
                        SplashScreen { splash = false }
                    }
                }
            }
        }
    }
}
