package com.blarf.app.filters

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import androidx.core.graphics.createBitmap
import com.blarf.app.camera.Face
import com.blarf.app.scene.Material
import com.blarf.app.scene.Node
import com.blarf.app.scene.Shapes
import com.blarf.app.scene.Spawn
import com.blarf.app.scene.Vec3
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/** Fangs, a pale face and a high cape collar. Open wide and bats fly out from behind you. */
class DraculaFilter : FaceFilter("dracula", "Dracula", "🧛") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        add(Parts.faceMesh(Material(rgb(0.82, 0.84, 0.95)).apply {
            lit = false
            transparency = 0.45f
            writesDepth = false
        }))

        // Two fangs hanging over the lower lip, from the upper teeth.
        val tooth = Parts.material(grey(0.98), shiny = true)
        for (side in SIDES) {
            val fang = Parts.cone(0.0026f, 0.012f, tooth)
            fang.position = Vec3(side * 0.0085f, FaceSpot.mouth.y + 0.004f, FaceSpot.mouth.z + 0.005f)
            fang.euler = Vec3(HALF_TURN, 0f, 0f)  // point down
            add(fang)
        }

        // The collar stands up behind the jaw, black outside and red inside.
        val cape = Parts.material(grey(0.06))
        val lining = Parts.material(rgb(0.7, 0.02, 0.08))
        for (side in SIDES) {
            // A black panel with a narrower red one on its inside, flaring out at the top.
            val collar = Node(position = Vec3(side * 0.07f, -0.098f, -0.015f))
            collar.euler = Vec3(-0.15f, -side * 1.05f, side * 0.4f)
            collar.add(part(Shapes.box(0.055f, 0.085f, 0.002f), cape))
            collar.add(part(Shapes.box(0.043f, 0.073f, 0.001f), lining, Vec3(0f, 0f, 0.0016f)))
            add(collar)
        }

        add(emitter("bats", Vec3(0f, 0.06f, -0.06f),
            emojis("🦇", 0.03f, 1.6f, 0.25f, Vec3(0f, 1f, 0.4f), 50f, 0.1f, from = Spawn.Box(0.14f, 0.02f, 0.02f))))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("bats")?.emit(if (face.mouthOpen > 0.4f) 12f else 0f)
    }
}

/** A furry wolf face with pointed ears. Open wide to howl. */
class WerewolfFilter : FaceFilter("werewolf", "Werewolf", "🐺") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        // The fur is a picture painted on the face, so it stretches and moves with the skin.
        add(Parts.faceMesh(Material(texture = furPicture).apply { writesDepth = false }, textured = true))

        val ear = Parts.material(rgb(0.36, 0.27, 0.2))
        val inside = Parts.material(rgb(0.75, 0.5, 0.45))
        for (side in SIDES) {
            val holder = Node(position = Vec3(side * 0.06f, 0.085f, -0.01f))
            holder.euler = Vec3(0f, 0f, -side * 0.35f)
            holder.add(Parts.cone(0.022f, 0.05f, ear).apply { scale = Vec3(1f, 1f, 0.45f) })
            holder.add(Parts.cone(0.012f, 0.033f, inside).apply {
                position = Vec3(0f, 0.003f, 0.009f)
                scale = Vec3(1f, 1f, 0.3f)
            })
            add(holder)
        }

        add(Emoji.sticker(Emoji.word("AWOOO!", rgb(1.0, 0.85, 0.3), grey(0.1)), 0.11f, Vec3(0f, 0.15f, 0.05f)).apply {
            name = "howl"
            scale = Vec3.ONE * 0.001f
        })
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("howl")?.scale = Vec3.ONE * ((face.mouthOpen - 0.35f) * 3).coerceIn(0.001f, 1f)
    }

    private companion object {
        /** Fur for the whole face, laid out as camera.FacePicture says: strokes combed down and
         *  away from the nose, a black nose and a paler muzzle. The same strokes as the iPhone's,
         *  from the same seed. */
        val furPicture: Bitmap by lazy {
            val size = 512f
            val image = createBitmap(size.toInt(), size.toInt())
            val canvas = Canvas(image)
            canvas.drawColor(rgb(0.36, 0.27, 0.2))
            val noseX = 0.5f * size
            val noseY = 0.56f * size
            val muzzleX = 0.5f * size
            val muzzleY = 0.68f * size
            var seed = 7L
            fun random(): Float {
                seed = seed * 6364136223846793005L + 1442695040888963407L
                return ((seed ushr 33).toDouble() / Int.MAX_VALUE).toFloat()
            }
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeCap = Paint.Cap.ROUND
            }
            repeat(9000) {
                val x = random() * size
                val y = random() * size
                val away = atan2(y - noseY, x - noseX)
                val angle = away * 0.55f + QUARTER_TURN * 0.45f + (random() - 0.5f) * 0.5f  // away from the nose, mostly down
                val length = 7 + random() * 12
                val nearMuzzle = hypot(x - muzzleX, (y - muzzleY) * 1.4f) < size * 0.13f
                val shade = 0.2f + random() * 0.35f + (if (nearMuzzle) 0.35f else 0f)
                paint.color = Color.argb(0.75f, (shade * 1.1f).coerceAtMost(1f), shade * 0.85f, shade * 0.65f)
                paint.strokeWidth = 1.2f + random() * 1.6f
                canvas.drawLine(x, y, x + cos(angle) * length, y + sin(angle) * length, paint)
            }
            paint.style = Paint.Style.FILL
            paint.color = grey(0.05)
            canvas.drawOval(noseX - size * 0.06f, noseY - size * 0.035f, noseX + size * 0.06f, noseY + size * 0.035f, paint)
            image
        }
    }
}
