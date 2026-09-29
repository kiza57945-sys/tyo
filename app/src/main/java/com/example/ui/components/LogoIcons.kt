package com.example.ui.components

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke

data class LogoIconItem(
    val key: String,
    val nameAr: String,
    val nameEn: String,
    val category: String,
    val draw: DrawScope.(primaryColor: Color, secondaryColor: Color, size: Float) -> Unit
)

object LogoIconLibrary {

    val categories = listOf(
        "الكل",
        "فاخر وملكي",
        "تقنية ورقمي",
        "مطاعم ومقاهي",
        "عقارات وهندسة",
        "صحة وجمال",
        "أعمال ومالية",
        "إبداع وفنون"
    )

    val icons = listOf(
        // Luxury & Royal
        LogoIconItem(
            key = "crown",
            nameAr = "تاج ملكي",
            nameEn = "Royal Crown",
            category = "فاخر وملكي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val path = Path().apply {
                moveTo(w * 0.15f, h * 0.75f)
                lineTo(w * 0.1f, h * 0.35f)
                lineTo(w * 0.32f, h * 0.55f)
                lineTo(w * 0.5f, h * 0.22f)
                lineTo(w * 0.68f, h * 0.55f)
                lineTo(w * 0.9f, h * 0.35f)
                lineTo(w * 0.85f, h * 0.75f)
                close()
            }
            drawPath(
                path = path,
                brush = Brush.verticalGradient(listOf(secondary, primary))
            )
            // Base band
            drawRoundRect(
                color = primary,
                topLeft = Offset(w * 0.12f, h * 0.77f),
                size = Size(w * 0.76f, h * 0.1f),
                cornerRadius = androidx.compose.ui.geometry.CornerRadius(h * 0.05f)
            )
            // Jewels
            drawCircle(secondary, radius = w * 0.04f, center = Offset(w * 0.5f, h * 0.18f))
            drawCircle(secondary, radius = w * 0.035f, center = Offset(w * 0.1f, h * 0.31f))
            drawCircle(secondary, radius = w * 0.035f, center = Offset(w * 0.9f, h * 0.31f))
        },

        LogoIconItem(
            key = "diamond",
            nameAr = "ألماسة نقية",
            nameEn = "Diamond Gem",
            category = "فاخر وملكي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val topPath = Path().apply {
                moveTo(w * 0.28f, h * 0.28f)
                lineTo(w * 0.72f, h * 0.28f)
                lineTo(w * 0.88f, h * 0.48f)
                lineTo(w * 0.12f, h * 0.48f)
                close()
            }
            val bottomPath = Path().apply {
                moveTo(w * 0.12f, h * 0.48f)
                lineTo(w * 0.88f, h * 0.48f)
                lineTo(w * 0.5f, h * 0.88f)
                close()
            }
            drawPath(topPath, Brush.linearGradient(listOf(secondary, primary)))
            drawPath(bottomPath, Brush.linearGradient(listOf(primary, secondary)))
            // Facet lines
            drawLine(
                color = Color.White.copy(alpha = 0.5f),
                start = Offset(w * 0.5f, h * 0.28f),
                end = Offset(w * 0.5f, h * 0.88f),
                strokeWidth = sz * 0.02f
            )
            drawLine(
                color = Color.White.copy(alpha = 0.4f),
                start = Offset(w * 0.38f, h * 0.48f),
                end = Offset(w * 0.5f, h * 0.88f),
                strokeWidth = sz * 0.015f
            )
            drawLine(
                color = Color.White.copy(alpha = 0.4f),
                start = Offset(w * 0.62f, h * 0.48f),
                end = Offset(w * 0.5f, h * 0.88f),
                strokeWidth = sz * 0.015f
            )
        },

        LogoIconItem(
            key = "shield_crest",
            nameAr = "درع المجد",
            nameEn = "Knight Shield",
            category = "فاخر وملكي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val shield = Path().apply {
                moveTo(w * 0.2f, h * 0.18f)
                lineTo(w * 0.8f, h * 0.18f)
                lineTo(w * 0.8f, h * 0.52f)
                cubicTo(w * 0.8f, h * 0.72f, w * 0.5f, h * 0.86f, w * 0.5f, h * 0.88f)
                cubicTo(w * 0.5f, h * 0.86f, w * 0.2f, h * 0.72f, w * 0.2f, h * 0.52f)
                close()
            }
            drawPath(shield, Brush.linearGradient(listOf(primary, secondary)))
            // Inner crest stroke
            val inner = Path().apply {
                moveTo(w * 0.28f, h * 0.26f)
                lineTo(w * 0.72f, h * 0.26f)
                lineTo(w * 0.72f, h * 0.5f)
                cubicTo(w * 0.72f, h * 0.65f, w * 0.5f, h * 0.76f, w * 0.5f, h * 0.78f)
                cubicTo(w * 0.5f, h * 0.76f, w * 0.28f, h * 0.65f, w * 0.28f, h * 0.5f)
                close()
            }
            drawPath(inner, color = Color.White.copy(alpha = 0.35f), style = Stroke(width = sz * 0.03f))
            // Center star
            drawCircle(secondary, radius = sz * 0.06f, center = Offset(w * 0.5f, h * 0.45f))
        },

        LogoIconItem(
            key = "laurel_wreath",
            nameAr = "إكليل الغار",
            nameEn = "Laurel Wreath",
            category = "فاخر وملكي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            // Left branch
            for (i in 0..5) {
                val angle = 120f + i * 20f
                val rad = Math.toRadians(angle.toDouble())
                val cx = w * 0.5f + (w * 0.32f * Math.cos(rad)).toFloat()
                val cy = h * 0.5f + (h * 0.32f * Math.sin(rad)).toFloat()
                drawOval(
                    color = primary,
                    topLeft = Offset(cx - w * 0.06f, cy - h * 0.03f),
                    size = Size(w * 0.12f, h * 0.06f)
                )
            }
            // Right branch
            for (i in 0..5) {
                val angle = 60f - i * 20f
                val rad = Math.toRadians(angle.toDouble())
                val cx = w * 0.5f + (w * 0.32f * Math.cos(rad)).toFloat()
                val cy = h * 0.5f + (h * 0.32f * Math.sin(rad)).toFloat()
                drawOval(
                    color = secondary,
                    topLeft = Offset(cx - w * 0.06f, cy - h * 0.03f),
                    size = Size(w * 0.12f, h * 0.06f)
                )
            }
            // Star in center
            drawCircle(primary, radius = sz * 0.07f, center = Offset(w * 0.5f, h * 0.42f))
        },

        // Tech & Digital
        LogoIconItem(
            key = "rocket",
            nameAr = "صاروخ الانطلاق",
            nameEn = "Startup Rocket",
            category = "تقنية ورقمي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val rocketBody = Path().apply {
                moveTo(w * 0.5f, h * 0.12f)
                cubicTo(w * 0.72f, h * 0.28f, w * 0.68f, h * 0.62f, w * 0.65f, h * 0.72f)
                lineTo(w * 0.35f, h * 0.72f)
                cubicTo(w * 0.32f, h * 0.62f, w * 0.28f, h * 0.28f, w * 0.5f, h * 0.12f)
                close()
            }
            drawPath(rocketBody, Brush.verticalGradient(listOf(secondary, primary)))
            // Wings
            val leftWing = Path().apply {
                moveTo(w * 0.35f, h * 0.55f)
                lineTo(w * 0.15f, h * 0.74f)
                lineTo(w * 0.35f, h * 0.72f)
                close()
            }
            val rightWing = Path().apply {
                moveTo(w * 0.65f, h * 0.55f)
                lineTo(w * 0.85f, h * 0.74f)
                lineTo(w * 0.65f, h * 0.72f)
                close()
            }
            drawPath(leftWing, primary)
            drawPath(rightWing, primary)
            // Window
            drawCircle(Color.White, radius = w * 0.07f, center = Offset(w * 0.5f, h * 0.42f))
            drawCircle(primary, radius = w * 0.05f, center = Offset(w * 0.5f, h * 0.42f))
            // Thruster flame
            val flame = Path().apply {
                moveTo(w * 0.42f, h * 0.73f)
                lineTo(w * 0.5f, h * 0.92f)
                lineTo(w * 0.58f, h * 0.73f)
                close()
            }
            drawPath(flame, Brush.verticalGradient(listOf(secondary, Color(0xFFFF5722))))
        },

        LogoIconItem(
            key = "microchip",
            nameAr = "معالج ذكي",
            nameEn = "AI Microchip",
            category = "تقنية ورقمي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            // Core chip
            drawRoundRect(
                brush = Brush.linearGradient(listOf(primary, secondary)),
                topLeft = Offset(w * 0.25f, h * 0.25f),
                size = Size(w * 0.5f, h * 0.5f),
                cornerRadius = androidx.compose.ui.geometry.CornerRadius(sz * 0.06f)
            )
            // Inner core
            drawRect(
                color = Color.White.copy(alpha = 0.25f),
                topLeft = Offset(w * 0.35f, h * 0.35f),
                size = Size(w * 0.3f, h * 0.3f)
            )
            // Pins
            val stroke = sz * 0.035f
            for (i in 0..2) {
                val offset = 0.33f + i * 0.17f
                // Top
                drawLine(primary, Offset(w * offset, h * 0.1f), Offset(w * offset, h * 0.25f), strokeWidth = stroke)
                // Bottom
                drawLine(secondary, Offset(w * offset, h * 0.75f), Offset(w * offset, h * 0.9f), strokeWidth = stroke)
                // Left
                drawLine(primary, Offset(w * 0.1f, h * offset), Offset(w * 0.25f, h * offset), strokeWidth = stroke)
                // Right
                drawLine(secondary, Offset(w * 0.75f, h * offset), Offset(w * 0.9f, h * offset), strokeWidth = stroke)
            }
        },

        LogoIconItem(
            key = "infinity_loop",
            nameAr = "حلقة اللانهاية",
            nameEn = "Infinity Modern",
            category = "تقنية ورقمي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val strokeW = sz * 0.1f
            val path = Path().apply {
                moveTo(w * 0.5f, h * 0.5f)
                cubicTo(w * 0.65f, h * 0.3f, w * 0.9f, h * 0.3f, w * 0.9f, h * 0.5f)
                cubicTo(w * 0.9f, h * 0.7f, w * 0.65f, h * 0.7f, w * 0.5f, h * 0.5f)
                cubicTo(w * 0.35f, h * 0.3f, w * 0.1f, h * 0.3f, w * 0.1f, h * 0.5f)
                cubicTo(w * 0.1f, h * 0.7f, w * 0.35f, h * 0.7f, w * 0.5f, h * 0.5f)
            }
            drawPath(
                path = path,
                brush = Brush.horizontalGradient(listOf(primary, secondary)),
                style = Stroke(width = strokeW, cap = StrokeCap.Round, join = StrokeJoin.Round)
            )
        },

        LogoIconItem(
            key = "lightning_power",
            nameAr = "صاعقة الطاقة",
            nameEn = "Power Bolt",
            category = "تقنية ورقمي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val bolt = Path().apply {
                moveTo(w * 0.55f, h * 0.12f)
                lineTo(w * 0.25f, h * 0.52f)
                lineTo(w * 0.5f, h * 0.52f)
                lineTo(w * 0.42f, h * 0.88f)
                lineTo(w * 0.75f, h * 0.44f)
                lineTo(w * 0.52f, h * 0.44f)
                close()
            }
            drawPath(bolt, Brush.verticalGradient(listOf(secondary, primary)))
        },

        // Dining & Cafes
        LogoIconItem(
            key = "coffee_cup",
            nameAr = "كوب قهوة مختصة",
            nameEn = "Artisan Coffee",
            category = "مطاعم ومقاهي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            // Cup body
            val cup = Path().apply {
                moveTo(w * 0.22f, h * 0.38f)
                lineTo(w * 0.72f, h * 0.38f)
                lineTo(w * 0.66f, h * 0.74f)
                cubicTo(w * 0.65f, h * 0.82f, w * 0.29f, h * 0.82f, w * 0.28f, h * 0.74f)
                close()
            }
            drawPath(cup, Brush.verticalGradient(listOf(primary, secondary)))
            // Cup handle
            val handle = Path().apply {
                moveTo(w * 0.72f, h * 0.44f)
                cubicTo(w * 0.88f, h * 0.44f, w * 0.88f, h * 0.68f, w * 0.69f, h * 0.68f)
            }
            drawPath(handle, primary, style = Stroke(width = sz * 0.05f, cap = StrokeCap.Round))
            // Steam lines
            val steam1 = Path().apply {
                moveTo(w * 0.38f, h * 0.3f)
                cubicTo(w * 0.35f, h * 0.22f, w * 0.42f, h * 0.18f, w * 0.38f, h * 0.12f)
            }
            val steam2 = Path().apply {
                moveTo(w * 0.56f, h * 0.3f)
                cubicTo(w * 0.53f, h * 0.22f, w * 0.6f, h * 0.18f, w * 0.56f, h * 0.12f)
            }
            drawPath(steam1, secondary, style = Stroke(width = sz * 0.03f, cap = StrokeCap.Round))
            drawPath(steam2, secondary, style = Stroke(width = sz * 0.03f, cap = StrokeCap.Round))
            // Saucer
            drawRoundRect(
                color = primary,
                topLeft = Offset(w * 0.18f, h * 0.84f),
                size = Size(w * 0.6f, h * 0.05f),
                cornerRadius = androidx.compose.ui.geometry.CornerRadius(sz * 0.025f)
            )
        },

        LogoIconItem(
            key = "chef_hat",
            nameAr = "قبعة شيف فاخرة",
            nameEn = "Chef Gourmet",
            category = "مطاعم ومقاهي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val hat = Path().apply {
                moveTo(w * 0.3f, h * 0.72f)
                lineTo(w * 0.25f, h * 0.55f)
                cubicTo(w * 0.1f, h * 0.52f, w * 0.15f, h * 0.3f, w * 0.32f, h * 0.34f)
                cubicTo(w * 0.35f, h * 0.15f, w * 0.65f, h * 0.15f, w * 0.68f, h * 0.34f)
                cubicTo(w * 0.85f, h * 0.3f, w * 0.9f, h * 0.52f, w * 0.75f, h * 0.55f)
                lineTo(w * 0.7f, h * 0.72f)
                close()
            }
            drawPath(hat, Brush.verticalGradient(listOf(secondary, primary)))
            // Band
            drawRoundRect(
                color = primary,
                topLeft = Offset(w * 0.28f, h * 0.74f),
                size = Size(w * 0.44f, h * 0.12f),
                cornerRadius = androidx.compose.ui.geometry.CornerRadius(sz * 0.03f)
            )
        },

        LogoIconItem(
            key = "wheat_stalk",
            nameAr = "سنبلة القمح",
            nameEn = "Golden Wheat",
            category = "مطاعم ومقاهي"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            // Stem
            drawLine(
                color = primary,
                start = Offset(w * 0.5f, h * 0.9f),
                end = Offset(w * 0.5f, h * 0.15f),
                strokeWidth = sz * 0.04f,
                cap = StrokeCap.Round
            )
            // Grains
            for (i in 0..4) {
                val y = h * (0.22f + i * 0.12f)
                // Left grain
                drawOval(
                    color = if (i % 2 == 0) primary else secondary,
                    topLeft = Offset(w * 0.28f, y - h * 0.04f),
                    size = Size(w * 0.2f, h * 0.08f)
                )
                // Right grain
                drawOval(
                    color = if (i % 2 == 0) secondary else primary,
                    topLeft = Offset(w * 0.52f, y - h * 0.04f),
                    size = Size(w * 0.2f, h * 0.08f)
                )
            }
            // Top grain
            drawOval(
                color = secondary,
                topLeft = Offset(w * 0.44f, h * 0.1f),
                size = Size(w * 0.12f, h * 0.14f)
            )
        },

        // Real Estate & Architecture
        LogoIconItem(
            key = "modern_skyline",
            nameAr = "أبراج سكنية",
            nameEn = "City Towers",
            category = "عقارات وهندسة"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            // Tower 1 (Left)
            drawRect(
                color = primary.copy(alpha = 0.85f),
                topLeft = Offset(w * 0.18f, h * 0.38f),
                size = Size(w * 0.22f, h * 0.52f)
            )
            // Tower 2 (Center - Tall)
            drawRect(
                brush = Brush.verticalGradient(listOf(secondary, primary)),
                topLeft = Offset(w * 0.42f, h * 0.18f),
                size = Size(w * 0.24f, h * 0.72f)
            )
            // Tower 3 (Right)
            drawRect(
                color = secondary.copy(alpha = 0.9f),
                topLeft = Offset(w * 0.68f, h * 0.44f),
                size = Size(w * 0.18f, h * 0.46f)
            )
            // Spire on center tower
            val spire = Path().apply {
                moveTo(w * 0.54f, h * 0.08f)
                lineTo(w * 0.51f, h * 0.18f)
                lineTo(w * 0.57f, h * 0.18f)
                close()
            }
            drawPath(spire, secondary)
            // Windows
            val winW = w * 0.04f
            val winH = h * 0.04f
            for (r in 0..4) {
                drawRect(Color.White.copy(alpha = 0.6f), Offset(w * 0.47f, h * (0.24f + r * 0.09f)), Size(winW, winH))
                drawRect(Color.White.copy(alpha = 0.6f), Offset(w * 0.57f, h * (0.24f + r * 0.09f)), Size(winW, winH))
            }
        },

        LogoIconItem(
            key = "architect_roof",
            nameAr = "سقف هندسي معاصر",
            nameEn = "Geometric Roof",
            category = "عقارات وهندسة"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val roof1 = Path().apply {
                moveTo(w * 0.5f, h * 0.18f)
                lineTo(w * 0.88f, h * 0.54f)
                lineTo(w * 0.76f, h * 0.54f)
                lineTo(w * 0.5f, h * 0.3f)
                lineTo(w * 0.24f, h * 0.54f)
                lineTo(w * 0.12f, h * 0.54f)
                close()
            }
            drawPath(roof1, Brush.horizontalGradient(listOf(primary, secondary)))
            // Lower chevron
            val roof2 = Path().apply {
                moveTo(w * 0.5f, h * 0.42f)
                lineTo(w * 0.78f, h * 0.68f)
                lineTo(w * 0.68f, h * 0.68f)
                lineTo(w * 0.5f, h * 0.52f)
                lineTo(w * 0.32f, h * 0.68f)
                lineTo(w * 0.22f, h * 0.68f)
                close()
            }
            drawPath(roof2, primary)
            // Pillar base
            drawRoundRect(
                color = secondary,
                topLeft = Offset(w * 0.44f, h * 0.64f),
                size = Size(w * 0.12f, h * 0.24f),
                cornerRadius = androidx.compose.ui.geometry.CornerRadius(sz * 0.02f)
            )
        },

        // Health, Nature & Beauty
        LogoIconItem(
            key = "lotus_flower",
            nameAr = "زهرة اللوتس",
            nameEn = "Zen Lotus",
            category = "صحة وجمال"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            // Center petal
            val centerPetal = Path().apply {
                moveTo(w * 0.5f, h * 0.2f)
                cubicTo(w * 0.62f, h * 0.4f, w * 0.58f, h * 0.7f, w * 0.5f, h * 0.8f)
                cubicTo(w * 0.42f, h * 0.7f, w * 0.38f, h * 0.4f, w * 0.5f, h * 0.2f)
                close()
            }
            drawPath(centerPetal, secondary)
            // Left petal
            val leftPetal = Path().apply {
                moveTo(w * 0.5f, h * 0.8f)
                cubicTo(w * 0.32f, h * 0.75f, w * 0.16f, h * 0.52f, w * 0.24f, h * 0.36f)
                cubicTo(w * 0.32f, h * 0.48f, w * 0.44f, h * 0.65f, w * 0.5f, h * 0.8f)
                close()
            }
            drawPath(leftPetal, primary)
            // Right petal
            val rightPetal = Path().apply {
                moveTo(w * 0.5f, h * 0.8f)
                cubicTo(w * 0.68f, h * 0.75f, w * 0.84f, h * 0.52f, w * 0.76f, h * 0.36f)
                cubicTo(w * 0.68f, h * 0.48f, w * 0.56f, h * 0.65f, w * 0.5f, h * 0.8f)
                close()
            }
            drawPath(rightPetal, primary)
        },

        LogoIconItem(
            key = "leaf_nature",
            nameAr = "ورقة نماء عضوية",
            nameEn = "Eco Leaf",
            category = "صحة وجمال"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val leaf = Path().apply {
                moveTo(w * 0.2f, h * 0.8f)
                cubicTo(w * 0.2f, h * 0.4f, w * 0.5f, h * 0.18f, w * 0.8f, h * 0.18f)
                cubicTo(w * 0.8f, h * 0.58f, w * 0.55f, h * 0.8f, w * 0.2f, h * 0.8f)
                close()
            }
            drawPath(leaf, Brush.linearGradient(listOf(secondary, primary)))
            // Vein
            val vein = Path().apply {
                moveTo(w * 0.2f, h * 0.8f)
                cubicTo(w * 0.4f, h * 0.6f, w * 0.6f, h * 0.4f, w * 0.8f, h * 0.18f)
            }
            drawPath(vein, Color.White.copy(alpha = 0.7f), style = Stroke(width = sz * 0.03f, cap = StrokeCap.Round))
        },

        // Business & Finance
        LogoIconItem(
            key = "growth_bars",
            nameAr = "مؤشر نمو وأرباح",
            nameEn = "Growth Trend",
            category = "أعمال ومالية"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val barW = w * 0.12f
            // Bar 1
            drawRoundRect(primary, Offset(w * 0.18f, h * 0.58f), Size(barW, h * 0.32f), androidx.compose.ui.geometry.CornerRadius(sz * 0.02f))
            // Bar 2
            drawRoundRect(primary, Offset(w * 0.36f, h * 0.42f), Size(barW, h * 0.48f), androidx.compose.ui.geometry.CornerRadius(sz * 0.02f))
            // Bar 3
            drawRoundRect(secondary, Offset(w * 0.54f, h * 0.28f), Size(barW, h * 0.62f), androidx.compose.ui.geometry.CornerRadius(sz * 0.02f))
            // Bar 4 (High)
            drawRoundRect(secondary, Offset(w * 0.72f, h * 0.16f), Size(barW, h * 0.74f), androidx.compose.ui.geometry.CornerRadius(sz * 0.02f))
            // Trend Arrow
            val arrow = Path().apply {
                moveTo(w * 0.15f, h * 0.5f)
                lineTo(w * 0.42f, h * 0.36f)
                lineTo(w * 0.65f, h * 0.22f)
                lineTo(w * 0.88f, h * 0.1f)
            }
            drawPath(arrow, Color.White, style = Stroke(width = sz * 0.04f, cap = StrokeCap.Round))
        },

        LogoIconItem(
            key = "globe_network",
            nameAr = "شبكة عالمية",
            nameEn = "Global Network",
            category = "أعمال ومالية"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            drawCircle(primary, radius = sz * 0.35f, center = Offset(w * 0.5f, h * 0.5f), style = Stroke(width = sz * 0.04f))
            drawOval(secondary, topLeft = Offset(w * 0.3f, h * 0.15f), size = Size(w * 0.4f, h * 0.7f), style = Stroke(width = sz * 0.03f))
            drawLine(secondary, Offset(w * 0.15f, h * 0.5f), Offset(w * 0.85f, h * 0.5f), strokeWidth = sz * 0.03f)
            drawLine(secondary, Offset(w * 0.2f, h * 0.32f), Offset(w * 0.8f, h * 0.32f), strokeWidth = sz * 0.025f)
            drawLine(secondary, Offset(w * 0.2f, h * 0.68f), Offset(w * 0.8f, h * 0.68f), strokeWidth = sz * 0.025f)
        },

        // Creative & Arts
        LogoIconItem(
            key = "art_palette",
            nameAr = "لوحة ألوان إبداعية",
            nameEn = "Creative Studio",
            category = "إبداع وفنون"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val palette = Path().apply {
                moveTo(w * 0.5f, h * 0.15f)
                cubicTo(w * 0.85f, h * 0.15f, w * 0.88f, h * 0.6f, w * 0.75f, h * 0.78f)
                cubicTo(w * 0.68f, h * 0.88f, w * 0.52f, h * 0.88f, w * 0.45f, h * 0.75f)
                cubicTo(w * 0.4f, h * 0.68f, w * 0.3f, h * 0.68f, w * 0.25f, h * 0.75f)
                cubicTo(w * 0.12f, h * 0.8f, w * 0.12f, h * 0.45f, w * 0.22f, h * 0.28f)
                close()
            }
            drawPath(palette, Brush.linearGradient(listOf(primary, secondary)))
            // Color spots
            drawCircle(Color(0xFFEF4444), radius = sz * 0.045f, center = Offset(w * 0.38f, h * 0.3f))
            drawCircle(Color(0xFFF59E0B), radius = sz * 0.045f, center = Offset(w * 0.55f, h * 0.28f))
            drawCircle(Color(0xFF10B981), radius = sz * 0.045f, center = Offset(w * 0.7f, h * 0.4f))
            drawCircle(Color(0xFF3B82F6), radius = sz * 0.045f, center = Offset(w * 0.68f, h * 0.58f))
        },

        LogoIconItem(
            key = "camera_aperture",
            nameAr = "عدسة تصوير سينمائي",
            nameEn = "Camera Lens",
            category = "إبداع وفنون"
        ) { primary, secondary, sz ->
            val w = sz
            val h = sz
            val center = Offset(w * 0.5f, h * 0.5f)
            val r = sz * 0.36f
            drawCircle(primary, radius = r, center = center, style = Stroke(width = sz * 0.04f))
            // Aperture blades
            for (i in 0..5) {
                val angle = i * 60.0
                val rad = Math.toRadians(angle)
                val p1 = Offset(
                    (center.x + r * Math.cos(rad)).toFloat(),
                    (center.y + r * Math.sin(rad)).toFloat()
                )
                val radInner = Math.toRadians(angle + 40.0)
                val p2 = Offset(
                    (center.x + r * 0.45f * Math.cos(radInner)).toFloat(),
                    (center.y + r * 0.45f * Math.sin(radInner)).toFloat()
                )
                drawLine(secondary, p1, p2, strokeWidth = sz * 0.03f, cap = StrokeCap.Round)
            }
            drawCircle(secondary, radius = sz * 0.12f, center = center)
        }
    )

    fun getIcon(key: String): LogoIconItem {
        return icons.firstOrNull { it.key == key } ?: icons.first()
    }
}
