package com.example.data

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "saved_logos")
data class LogoEntity(
    @PrimaryKey(autoGenerate = true)
    val id: Long = 0,
    val name: String,
    val slogan: String = "",
    val industry: String = "General",
    val layoutType: String = "ICON_TOP", // ICON_TOP, ICON_LEFT, BADGE_EMBLEM, MONOGRAM, MINIMAL_TEXT, CIRCULAR_STAMP
    val iconKey: String = "crown",
    val iconCategory: String = "Luxury",
    val iconColorHex: String = "#F59E0B",
    val iconSecondaryColorHex: String = "#FCD34D",
    val iconScale: Float = 1.0f,
    val iconOffsetY: Float = 0f,
    val textColorHex: String = "#FFFFFF",
    val sloganColorHex: String = "#94A3B8",
    val fontStyleKey: String = "MODERN_SANS", // MODERN_SANS, LUXURY_SERIF, BOLD_TECH, GEOMETRIC, CALLIGRAPHY_ARABIC, ELEGANT_SCRIPT
    val textLetterSpacing: Float = 2.0f,
    val isTextUppercase: Boolean = true,
    val badgeBorderShape: String = "NONE", // NONE, CIRCLE, HEXAGON, SHIELD, ROUNDED_SQUARE, DIAMOND, ELEGANT_RING
    val badgeBorderColorHex: String = "#F59E0B",
    val badgeBorderSize: Float = 3.0f,
    val bgType: String = "GRADIENT_LINEAR", // SOLID, GRADIENT_LINEAR, GRADIENT_RADIAL, TRANSPARENT, DARK_GRID
    val bgColorPrimaryHex: String = "#0F172A",
    val bgColorSecondaryHex: String = "#1E293B",
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis()
)
