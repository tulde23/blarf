package com.blarf.app.ui

import androidx.annotation.DrawableRes
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.blarf.app.R

/** Blarf's colors and lettering, the same as the iPhone app's and the website's. */
object Look {
    val sky = Color(0xFF5B8DFF)
    val ink = Color(0xFF2A1846)
    val night = Color(0xFF160F26)
    val pink = Color(0xFFFF7EB6)
    val sun = Color(0xFFFFD23F)
    val rainbow = listOf(0xFFFF4D6D, 0xFFFF8C42, 0xFFFFD23F, 0xFF3CCF91, 0xFF4D9FFF, 0xFF9B5DE5).map { Color(it) }

    /** Behind controls that sit on the camera picture. */
    val glass = Color(0x8C1E1830)

    @OptIn(ExperimentalTextApi::class)
    val round = FontFamily(
        listOf(FontWeight.Medium, FontWeight.SemiBold, FontWeight.Bold).map {
            Font(R.font.fredoka, it, variationSettings = FontVariation.Settings(FontVariation.weight(it.weight)))
        },
    )
    val text = TextStyle(fontFamily = round, fontWeight = FontWeight.SemiBold, fontSize = 17.sp)
}

/** The top of a full-screen page: a title and an X back to the camera. */
@Composable
fun PageTitle(title: String, tilt: Float = 0f, onClose: () -> Unit) {
    Box(Modifier.fillMaxWidth().statusBarsPadding().padding(top = 8.dp), contentAlignment = Alignment.Center) {
        Text(title, style = Look.text, fontWeight = FontWeight.Bold, fontSize = 24.sp, color = Color.White, modifier = Modifier.rotate(tilt))
        Box(
            Modifier
                .align(Alignment.CenterStart)
                .size(48.dp)
                .clip(CircleShape)
                .background(Color.White.copy(alpha = 0.14f))
                .clickable(role = Role.Button, onClick = onClose)
                .semantics { contentDescription = "Back to the camera" },
            contentAlignment = Alignment.Center,
        ) { Symbol(R.drawable.ic_close) }
    }
}

@Composable
fun Symbol(@DrawableRes id: Int, color: Color = Color.White) {
    Icon(painterResource(id), contentDescription = null, tint = color, modifier = Modifier.size(22.dp))
}

/** Smaller to bigger, for the filters that bend the face. The middle is the real face. See Strength. */
@Composable
fun SillySlider(amount: Float, modifier: Modifier = Modifier, onChange: (Float) -> Unit) {
    Row(
        modifier.clip(CircleShape).background(Look.glass).padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text("Small", style = Look.text, fontSize = 15.sp, color = Color.White)
        Slider(
            amount, onChange,
            colors = SliderDefaults.colors(
                thumbColor = Look.sun, activeTrackColor = Look.sun, inactiveTrackColor = Color.White.copy(alpha = 0.35f),
            ),
            modifier = Modifier.weight(1f).semantics { contentDescription = "How big" },
        )
        Text("Big", style = Look.text, fontSize = 15.sp, color = Color.White)
    }
}
