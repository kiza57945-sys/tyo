package com.example.ui.components

import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight

data class FontStyleOption(
    val key: String,
    val nameAr: String,
    val nameEn: String,
    val fontFamily: FontFamily,
    val fontWeight: FontWeight,
    val fontStyle: FontStyle = FontStyle.Normal
)

object LogoDesignOptions {

    val fontStyles = listOf(
        FontStyleOption("MODERN_SANS", "حديث عصري", "Modern Sans", FontFamily.SansSerif, FontWeight.Bold),
        FontStyleOption("LUXURY_SERIF", "فاخر كلاسيكي", "Luxury Serif", FontFamily.Serif, FontWeight.SemiBold),
        FontStyleOption("BOLD_TECH", "تقني مستقبلي", "Futuristic Tech", FontFamily.Monospace, FontWeight.ExtraBold),
        FontStyleOption("GEOMETRIC", "هندسي بسيط", "Minimal Geometric", FontFamily.SansSerif, FontWeight.Normal),
        FontStyleOption("CALLIGRAPHY_ARABIC", "تراثي عربي", "Heritage Serif", FontFamily.Serif, FontWeight.Normal, FontStyle.Italic),
        FontStyleOption("ELEGANT_SCRIPT", "أنيق رقيق", "Elegant Display", FontFamily.Cursive, FontWeight.Medium)
    )

    data class BadgeShapeOption(
        val key: String,
        val nameAr: String,
        val nameEn: String
    )

    val badgeShapes = listOf(
        BadgeShapeOption("NONE", "بدون إطار", "None"),
        BadgeShapeOption("CIRCLE", "دائرة ملكية", "Circle"),
        BadgeShapeOption("HEXAGON", "مسدس هندسي", "Hexagon"),
        BadgeShapeOption("SHIELD", "درع حماية", "Shield"),
        BadgeShapeOption("ROUNDED_SQUARE", "مربع منحني", "Squircle"),
        BadgeShapeOption("DIAMOND", "معين ماسي", "Diamond"),
        BadgeShapeOption("ELEGANT_RING", "حلقة مزدوجة", "Double Ring")
    )

    data class ColorPreset(
        val nameAr: String,
        val nameEn: String,
        val primaryHex: String,
        val secondaryHex: String,
        val bgPrimaryHex: String,
        val bgSecondaryHex: String
    )

    val colorPresets = listOf(
        ColorPreset("ذهب ملكي", "Royal Gold", "#F59E0B", "#FCD34D", "#0F172A", "#1E293B"),
        ColorPreset("نيون سايبر", "Cyber Cyan", "#06B6D4", "#3B82F6", "#090D16", "#111827"),
        ColorPreset("زمرد فخم", "Emerald Luxury", "#10B981", "#34D399", "#062A1F", "#0B3D2E"),
        ColorPreset("ياقوت قرمزي", "Crimson Ruby", "#F43F5E", "#FB7185", "#1F0B11", "#3B0D1B"),
        ColorPreset("غروب دافئ", "Sunset Glow", "#F97316", "#FBBF24", "#181216", "#2D1525"),
        ColorPreset("بنفسج أرجواني", "Amethyst Royale", "#8B5CF6", "#C4B5FD", "#130E26", "#231846"),
        ColorPreset("مونوكروم كلاسيك", "Monochrome", "#FFFFFF", "#94A3B8", "#121212", "#242424"),
        ColorPreset("قهوة وشوكولا", "Artisan Mocha", "#D97706", "#F59E0B", "#22150E", "#3A2418")
    )

    fun drawBadge(
        scope: DrawScope,
        shapeKey: String,
        color: Color,
        strokeWidth: Float,
        size: Size
    ) {
        val w = size.width
        val h = size.height

        when (shapeKey) {
            "CIRCLE" -> {
                scope.drawCircle(
                    color = color,
                    radius = (Math.min(w, h) / 2f) - strokeWidth,
                    center = Offset(w / 2f, h / 2f),
                    style = Stroke(width = strokeWidth)
                )
            }
            "ELEGANT_RING" -> {
                val r = (Math.min(w, h) / 2f) - strokeWidth
                scope.drawCircle(
                    color = color,
                    radius = r,
                    center = Offset(w / 2f, h / 2f),
                    style = Stroke(width = strokeWidth * 0.7f)
                )
                scope.drawCircle(
                    color = color.copy(alpha = 0.5f),
                    radius = r - strokeWidth * 2.5f,
                    center = Offset(w / 2f, h / 2f),
                    style = Stroke(width = strokeWidth * 0.4f)
                )
            }
            "ROUNDED_SQUARE" -> {
                val pad = strokeWidth * 1.5f
                scope.drawRoundRect(
                    color = color,
                    topLeft = Offset(pad, pad),
                    size = Size(w - pad * 2, h - pad * 2),
                    cornerRadius = CornerRadius(w * 0.18f),
                    style = Stroke(width = strokeWidth)
                )
            }
            "HEXAGON" -> {
                val path = Path().apply {
                    val cx = w / 2f
                    val cy = h / 2f
                    val r = (Math.min(w, h) / 2f) - strokeWidth
                    for (i in 0..5) {
                        val angle = i * 60.0 - 30.0
                        val rad = Math.toRadians(angle)
                        val x = (cx + r * Math.cos(rad)).toFloat()
                        val y = (cy + r * Math.sin(rad)).toFloat()
                        if (i == 0) moveTo(x, y) else lineTo(x, y)
                    }
                    close()
                }
                scope.drawPath(path, color, style = Stroke(width = strokeWidth))
            }
            "DIAMOND" -> {
                val pad = strokeWidth * 1.5f
                val path = Path().apply {
                    moveTo(w / 2f, pad)
                    lineTo(w - pad, h / 2f)
                    lineTo(w / 2f, h - pad)
                    lineTo(pad, h / 2f)
                    close()
                }
                scope.drawPath(path, color, style = Stroke(width = strokeWidth))
            }
            "SHIELD" -> {
                val pad = strokeWidth * 1.5f
                val path = Path().apply {
                    moveTo(w * 0.15f, h * 0.12f)
                    lineTo(w * 0.85f, h * 0.12f)
                    lineTo(w * 0.85f, h * 0.55f)
                    cubicTo(w * 0.85f, h * 0.78f, w * 0.5f, h * 0.94f, w * 0.5f, h * 0.95f)
                    cubicTo(w * 0.5f, h * 0.94f, w * 0.15f, h * 0.78f, w * 0.15f, h * 0.55f)
                    close()
                }
                scope.drawPath(path, color, style = Stroke(width = strokeWidth))
            }
            else -> {}
        }
    }
}
