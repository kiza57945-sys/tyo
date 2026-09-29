package com.example.ui.components

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.unit.dp
import com.example.data.LogoEntity

fun parseColorHex(hex: String, fallback: Color = Color.White): Color {
    return try {
        val clean = hex.removePrefix("#").trim()
        val colorInt = when (clean.length) {
            6 -> (0xFF000000 or clean.toLong(16)).toInt()
            8 -> clean.toLong(16).toInt()
            else -> fallback.value.toLong().toInt()
        }
        Color(colorInt)
    } catch (e: Exception) {
        fallback
    }
}

fun parseColorHexInt(hex: String, fallback: Int = android.graphics.Color.WHITE): Int {
    return try {
        val clean = hex.removePrefix("#").trim()
        when (clean.length) {
            6 -> (0xFF000000 or clean.toLong(16)).toInt()
            8 -> clean.toLong(16).toInt()
            else -> fallback
        }
    } catch (e: Exception) {
        fallback
    }
}

@Composable
fun LogoCanvasView(
    logo: LogoEntity,
    modifier: Modifier = Modifier,
    showBorder: Boolean = true
) {
    Box(
        modifier = modifier
            .aspectRatio(1f)
            .then(if (showBorder) Modifier.clip(RoundedCornerShape(16.dp)) else Modifier),
        contentAlignment = Alignment.Center
    ) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            drawLogoOnScope(logo, size.width, size.height)
        }
    }
}

fun DrawScope.drawLogoOnScope(logo: LogoEntity, w: Float, h: Float) {
    val bgPrimary = parseColorHex(logo.bgColorPrimaryHex, Color(0xFF0F172A))
    val bgSecondary = parseColorHex(logo.bgColorSecondaryHex, Color(0xFF1E293B))
    val iconPrimary = parseColorHex(logo.iconColorHex, Color(0xFFF59E0B))
    val iconSecondary = parseColorHex(logo.iconSecondaryColorHex, Color(0xFFFCD34D))
    val textColor = parseColorHex(logo.textColorHex, Color.White)
    val sloganColor = parseColorHex(logo.sloganColorHex, Color(0xFF94A3B8))
    val badgeColor = parseColorHex(logo.badgeBorderColorHex, Color(0xFFF59E0B))

    // Draw Background
    when (logo.bgType) {
        "SOLID" -> {
            drawRect(color = bgPrimary)
        }
        "GRADIENT_LINEAR" -> {
            drawRect(
                brush = Brush.linearGradient(
                    colors = listOf(bgPrimary, bgSecondary),
                    start = Offset(0f, 0f),
                    end = Offset(w, h)
                )
            )
        }
        "GRADIENT_RADIAL" -> {
            drawRect(
                brush = Brush.radialGradient(
                    colors = listOf(bgSecondary, bgPrimary),
                    center = Offset(w / 2f, h / 2f),
                    radius = Math.max(w, h) * 0.7f
                )
            )
        }
        "DARK_GRID" -> {
            drawRect(color = bgPrimary)
            val step = w / 16f
            for (i in 0..16) {
                drawLine(
                    color = Color.White.copy(alpha = 0.05f),
                    start = Offset(i * step, 0f),
                    end = Offset(i * step, h),
                    strokeWidth = 1f
                )
                drawLine(
                    color = Color.White.copy(alpha = 0.05f),
                    start = Offset(0f, i * step),
                    end = Offset(w, i * step),
                    strokeWidth = 1f
                )
            }
        }
        "TRANSPARENT" -> {
            // Draw subtle subtle checkerboard for editing awareness if needed, or leave clear
        }
        else -> {
            drawRect(color = bgPrimary)
        }
    }

    // Draw Badge Frame if selected
    if (logo.badgeBorderShape != "NONE") {
        LogoDesignOptions.drawBadge(
            scope = this,
            shapeKey = logo.badgeBorderShape,
            color = badgeColor,
            strokeWidth = (w * 0.008f * logo.badgeBorderSize).coerceAtLeast(2f),
            size = Size(w, h)
        )
    }

    // Determine layout
    when (logo.layoutType) {
        "ICON_LEFT" -> {
            drawHorizontalLayout(logo, w, h, iconPrimary, iconSecondary, textColor, sloganColor)
        }
        "MONOGRAM" -> {
            drawMonogramLayout(logo, w, h, iconPrimary, iconSecondary, textColor, sloganColor)
        }
        "CIRCULAR_STAMP" -> {
            drawCircularStampLayout(logo, w, h, iconPrimary, iconSecondary, textColor, sloganColor)
        }
        else -> { // Default ICON_TOP & BADGE_EMBLEM
            drawIconTopLayout(logo, w, h, iconPrimary, iconSecondary, textColor, sloganColor)
        }
    }
}

private fun DrawScope.drawIconTopLayout(
    logo: LogoEntity,
    w: Float,
    h: Float,
    iconPrimary: Color,
    iconSecondary: Color,
    textColor: Color,
    sloganColor: Color
) {
    val iconDef = LogoIconLibrary.getIcon(logo.iconKey)
    val baseIconSize = w * 0.36f * logo.iconScale
    val iconX = (w - baseIconSize) / 2f
    val iconY = (h * 0.16f) + logo.iconOffsetY

    // Draw Icon
    drawContext.canvas.save()
    drawContext.canvas.translate(iconX, iconY)
    iconDef.draw(this, iconPrimary, iconSecondary, baseIconSize)
    drawContext.canvas.restore()

    // Draw Brand Name & Slogan via native canvas paint for precise typography & Arabic rendering
    drawIntoCanvas { canvas ->
        val native = canvas.nativeCanvas
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = parseColorHexInt(logo.textColorHex)
            textAlign = Paint.Align.CENTER
            textSize = w * 0.082f
            typeface = getTypefaceForStyle(logo.fontStyleKey)
            isFakeBoldText = true
            letterSpacing = (logo.textLetterSpacing / 15f).coerceIn(0f, 0.4f)
        }

        val displayName = if (logo.isTextUppercase) logo.name.uppercase() else logo.name
        val nameY = h * 0.68f
        native.drawText(displayName, w / 2f, nameY, paint)

        // Draw Accent Line
        val accentLineW = w * 0.28f
        val accentPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = parseColorHexInt(logo.iconColorHex)
            strokeWidth = w * 0.005f
        }
        native.drawLine(
            (w - accentLineW) / 2f,
            nameY + h * 0.035f,
            (w + accentLineW) / 2f,
            nameY + h * 0.035f,
            accentPaint
        )

        // Draw Slogan
        if (logo.slogan.isNotBlank()) {
            val sloganPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = parseColorHexInt(logo.sloganColorHex)
                textAlign = Paint.Align.CENTER
                textSize = w * 0.038f
                typeface = getTypefaceForStyle("GEOMETRIC")
                letterSpacing = (logo.textLetterSpacing / 20f).coerceIn(0.05f, 0.3f)
            }
            val displaySlogan = if (logo.isTextUppercase) logo.slogan.uppercase() else logo.slogan
            native.drawText(displaySlogan, w / 2f, nameY + h * 0.10f, sloganPaint)
        }
    }
}

private fun DrawScope.drawHorizontalLayout(
    logo: LogoEntity,
    w: Float,
    h: Float,
    iconPrimary: Color,
    iconSecondary: Color,
    textColor: Color,
    sloganColor: Color
) {
    val iconDef = LogoIconLibrary.getIcon(logo.iconKey)
    val baseIconSize = w * 0.32f * logo.iconScale
    val iconX = w * 0.12f
    val iconY = (h - baseIconSize) / 2f + logo.iconOffsetY

    drawContext.canvas.save()
    drawContext.canvas.translate(iconX, iconY)
    iconDef.draw(this, iconPrimary, iconSecondary, baseIconSize)
    drawContext.canvas.restore()

    drawIntoCanvas { canvas ->
        val native = canvas.nativeCanvas
        val textStartX = w * 0.50f

        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = parseColorHexInt(logo.textColorHex)
            textAlign = Paint.Align.LEFT
            textSize = w * 0.075f
            typeface = getTypefaceForStyle(logo.fontStyleKey)
            isFakeBoldText = true
            letterSpacing = (logo.textLetterSpacing / 18f).coerceIn(0f, 0.3f)
        }

        val displayName = if (logo.isTextUppercase) logo.name.uppercase() else logo.name
        val nameY = h * 0.50f
        native.drawText(displayName, textStartX, nameY, paint)

        if (logo.slogan.isNotBlank()) {
            val sloganPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = parseColorHexInt(logo.sloganColorHex)
                textAlign = Paint.Align.LEFT
                textSize = w * 0.036f
                typeface = getTypefaceForStyle("GEOMETRIC")
            }
            val displaySlogan = if (logo.isTextUppercase) logo.slogan.uppercase() else logo.slogan
            native.drawText(displaySlogan, textStartX, nameY + h * 0.08f, sloganPaint)
        }
    }
}

private fun DrawScope.drawMonogramLayout(
    logo: LogoEntity,
    w: Float,
    h: Float,
    iconPrimary: Color,
    iconSecondary: Color,
    textColor: Color,
    sloganColor: Color
) {
    val initialLetter = logo.name.trim().take(1).uppercase().ifEmpty { "L" }

    // Outer Monogram Shield/Crest
    val crestPad = w * 0.25f
    val crestRect = Size(w - crestPad * 2, w - crestPad * 2)
    LogoDesignOptions.drawBadge(
        scope = this,
        shapeKey = if (logo.badgeBorderShape == "NONE") "ROUNDED_SQUARE" else logo.badgeBorderShape,
        color = iconPrimary,
        strokeWidth = w * 0.012f,
        size = Size(w, h * 0.65f)
    )

    drawIntoCanvas { canvas ->
        val native = canvas.nativeCanvas
        // Large Monogram Initial
        val monoPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = parseColorHexInt(logo.iconSecondaryColorHex)
            textAlign = Paint.Align.CENTER
            textSize = w * 0.28f * logo.iconScale
            typeface = getTypefaceForStyle(logo.fontStyleKey)
            isFakeBoldText = true
        }
        native.drawText(initialLetter, w / 2f, h * 0.42f + logo.iconOffsetY, monoPaint)

        // Brand Name below crest
        val namePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = parseColorHexInt(logo.textColorHex)
            textAlign = Paint.Align.CENTER
            textSize = w * 0.075f
            typeface = getTypefaceForStyle(logo.fontStyleKey)
            isFakeBoldText = true
            letterSpacing = (logo.textLetterSpacing / 15f).coerceIn(0f, 0.4f)
        }
        val displayName = if (logo.isTextUppercase) logo.name.uppercase() else logo.name
        native.drawText(displayName, w / 2f, h * 0.74f, namePaint)

        if (logo.slogan.isNotBlank()) {
            val sloganPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = parseColorHexInt(logo.sloganColorHex)
                textAlign = Paint.Align.CENTER
                textSize = w * 0.035f
                typeface = getTypefaceForStyle("GEOMETRIC")
            }
            val displaySlogan = if (logo.isTextUppercase) logo.slogan.uppercase() else logo.slogan
            native.drawText(displaySlogan, w / 2f, h * 0.83f, sloganPaint)
        }
    }
}

private fun DrawScope.drawCircularStampLayout(
    logo: LogoEntity,
    w: Float,
    h: Float,
    iconPrimary: Color,
    iconSecondary: Color,
    textColor: Color,
    sloganColor: Color
) {
    // Double stamp ring
    drawCircle(iconPrimary, radius = w * 0.44f, center = Offset(w / 2f, h / 2f), style = androidx.compose.ui.graphics.drawscope.Stroke(width = w * 0.015f))
    drawCircle(iconSecondary, radius = w * 0.38f, center = Offset(w / 2f, h / 2f), style = androidx.compose.ui.graphics.drawscope.Stroke(width = w * 0.008f))

    // Icon in the center
    val iconDef = LogoIconLibrary.getIcon(logo.iconKey)
    val baseIconSize = w * 0.28f * logo.iconScale
    val iconX = (w - baseIconSize) / 2f
    val iconY = (h - baseIconSize) / 2f - h * 0.04f + logo.iconOffsetY

    drawContext.canvas.save()
    drawContext.canvas.translate(iconX, iconY)
    iconDef.draw(this, iconPrimary, iconSecondary, baseIconSize)
    drawContext.canvas.restore()

    drawIntoCanvas { canvas ->
        val native = canvas.nativeCanvas
        val namePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = parseColorHexInt(logo.textColorHex)
            textAlign = Paint.Align.CENTER
            textSize = w * 0.065f
            typeface = getTypefaceForStyle(logo.fontStyleKey)
            isFakeBoldText = true
            letterSpacing = (logo.textLetterSpacing / 18f).coerceIn(0f, 0.3f)
        }
        val displayName = if (logo.isTextUppercase) logo.name.uppercase() else logo.name
        native.drawText(displayName, w / 2f, h * 0.70f, namePaint)

        if (logo.slogan.isNotBlank()) {
            val sloganPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = parseColorHexInt(logo.sloganColorHex)
                textAlign = Paint.Align.CENTER
                textSize = w * 0.032f
                typeface = getTypefaceForStyle("GEOMETRIC")
            }
            val displaySlogan = if (logo.isTextUppercase) logo.slogan.uppercase() else logo.slogan
            native.drawText(displaySlogan, w / 2f, h * 0.78f, sloganPaint)
        }
    }
}

fun getTypefaceForStyle(styleKey: String): Typeface {
    return when (styleKey) {
        "LUXURY_SERIF" -> Typeface.create(Typeface.SERIF, Typeface.BOLD)
        "BOLD_TECH" -> Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
        "GEOMETRIC" -> Typeface.create(Typeface.SANS_SERIF, Typeface.NORMAL)
        "CALLIGRAPHY_ARABIC" -> Typeface.create(Typeface.SERIF, Typeface.ITALIC)
        "ELEGANT_SCRIPT" -> Typeface.create("cursive", Typeface.BOLD)
        else -> Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
    }
}

object LogoBitmapExporter {

    fun generateBitmap(logo: LogoEntity, resolution: Int = 1080, transparentBg: Boolean = false): Bitmap {
        val bitmap = Bitmap.createBitmap(resolution, resolution, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val androidComposeCanvas = androidx.compose.ui.graphics.Canvas(canvas)
        val drawScope = androidx.compose.ui.graphics.drawscope.CanvasDrawScope()

        val exportLogo = if (transparentBg) logo.copy(bgType = "TRANSPARENT") else logo

        drawScope.draw(
            density = androidx.compose.ui.unit.Density(1f),
            layoutDirection = androidx.compose.ui.unit.LayoutDirection.Ltr,
            canvas = androidComposeCanvas,
            size = Size(resolution.toFloat(), resolution.toFloat())
        ) {
            drawLogoOnScope(exportLogo, resolution.toFloat(), resolution.toFloat())
        }

        return bitmap
    }
}
