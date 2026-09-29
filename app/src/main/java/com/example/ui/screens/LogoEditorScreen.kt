package com.example.ui.screens

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Category
import androidx.compose.material.icons.filled.ColorLens
import androidx.compose.material.icons.filled.Download
import androidx.compose.material.icons.filled.FormatPaint
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Save
import androidx.compose.material.icons.filled.Security
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.TextFields
import androidx.compose.material.icons.filled.ViewQuilt
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.ScrollableTabRow
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.data.LogoEntity
import com.example.ui.LogoViewModel
import com.example.ui.components.LogoCanvasView
import com.example.ui.components.LogoDesignOptions
import com.example.ui.components.LogoIconLibrary
import com.example.ui.components.parseColorHex
import com.example.utils.LogoExporter

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LogoEditorScreen(
    viewModel: LogoViewModel,
    logo: LogoEntity,
    onNavigateToMockups: () -> Unit,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    var selectedEditorTab by remember { mutableIntStateOf(0) }
    var showExportDialog by remember { mutableStateOf(false) }

    val editorTabs = listOf(
        Pair("النص", Icons.Default.TextFields),
        Pair("الأيقونة", Icons.Default.Category),
        Pair("الإطار", Icons.Default.Security),
        Pair("الألوان", Icons.Default.Palette),
        Pair("التخطيط", Icons.Default.ViewQuilt)
    )

    Column(
        modifier = modifier
            .fillMaxSize()
            .background(Color(0xFF090D16))
    ) {
        // Top Action Bar
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 8.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "محرر الشعارات التجاري",
                color = Color.White,
                fontWeight = FontWeight.Bold,
                fontSize = 18.sp
            )

            Row(verticalAlignment = Alignment.CenterVertically) {
                // Mockup quick button
                IconButton(
                    onClick = onNavigateToMockups,
                    modifier = Modifier.testTag("preview_mockups_btn")
                ) {
                    Icon(
                        imageVector = Icons.Default.Visibility,
                        contentDescription = "معاينة موك أب",
                        tint = Color(0xFF38BDF8)
                    )
                }

                // Save button
                IconButton(
                    onClick = {
                        viewModel.saveCurrentLogo {
                            Toast.makeText(context, "تم حفظ الشعار بنجاح! 💾", Toast.LENGTH_SHORT).show()
                        }
                    },
                    modifier = Modifier.testTag("save_logo_btn")
                ) {
                    Icon(
                        imageVector = Icons.Default.Save,
                        contentDescription = "حفظ",
                        tint = Color(0xFF10B981)
                    )
                }

                // Export & Share button
                Button(
                    onClick = { showExportDialog = true },
                    colors = ButtonDefaults.buttonColors(containerColor = Color(0xFFF59E0B)),
                    shape = RoundedCornerShape(12.dp),
                    contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                    modifier = Modifier.testTag("export_logo_btn")
                ) {
                    Icon(
                        imageVector = Icons.Default.Download,
                        contentDescription = "تصدير",
                        tint = Color(0xFF0F172A),
                        modifier = Modifier.size(16.dp)
                    )
                    Spacer(modifier = Modifier.width(4.dp))
                    Text(
                        text = "تصدير",
                        color = Color(0xFF0F172A),
                        fontWeight = FontWeight.Bold,
                        fontSize = 13.sp
                    )
                }
            }
        }

        // Live Logo Canvas Preview
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 24.dp, vertical = 8.dp),
            contentAlignment = Alignment.Center
        ) {
            Card(
                modifier = Modifier
                    .size(240.dp)
                    .shadow(16.dp, RoundedCornerShape(20.dp)),
                shape = RoundedCornerShape(20.dp),
                colors = CardDefaults.cardColors(containerColor = Color(0xFF131B2A))
            ) {
                LogoCanvasView(
                    logo = logo,
                    modifier = Modifier.fillMaxSize(),
                    showBorder = true
                )
            }
        }

        // Editor Sub-tabs
        ScrollableTabRow(
            selectedTabIndex = selectedEditorTab,
            edgePadding = 12.dp,
            containerColor = Color(0xFF131B2A),
            contentColor = Color(0xFFF59E0B)
        ) {
            editorTabs.forEachIndexed { index, tab ->
                Tab(
                    selected = selectedEditorTab == index,
                    onClick = { selectedEditorTab = index },
                    text = { Text(tab.first, fontWeight = FontWeight.Bold, fontSize = 13.sp) },
                    icon = { Icon(tab.second, contentDescription = tab.first, modifier = Modifier.size(16.dp)) }
                )
            }
        }

        // Editor Controls Content
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .weight(1f)
                .background(Color(0xFF0F172A))
                .padding(16.dp)
        ) {
            when (selectedEditorTab) {
                0 -> TextEditorTab(logo, viewModel)
                1 -> IconEditorTab(logo, viewModel)
                2 -> BadgeEditorTab(logo, viewModel)
                3 -> ColorsEditorTab(logo, viewModel)
                4 -> LayoutEditorTab(logo, viewModel)
            }
        }
    }

    // Export Dialog
    if (showExportDialog) {
        ExportDialog(
            logo = logo,
            onDismiss = { showExportDialog = false },
            onShare = { transparent ->
                LogoExporter.shareLogo(context, logo, transparent)
                showExportDialog = false
            },
            onSaveGallery = { transparent ->
                LogoExporter.saveToGallery(context, logo, transparent)
                showExportDialog = false
            }
        )
    }
}

@Composable
fun TextEditorTab(logo: LogoEntity, viewModel: LogoViewModel) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        // Brand Name Field
        OutlinedTextField(
            value = logo.name,
            onValueChange = { viewModel.updateName(it) },
            label = { Text("اسم الشركة / العلامة التجارية") },
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = Color(0xFFF59E0B),
                unfocusedBorderColor = Color(0xFF334155),
                focusedTextColor = Color.White,
                unfocusedTextColor = Color.White
            ),
            modifier = Modifier.fillMaxWidth().testTag("brand_name_input")
        )

        // Slogan Field
        OutlinedTextField(
            value = logo.slogan,
            onValueChange = { viewModel.updateSlogan(it) },
            label = { Text("الشعار اللفظي / السلوجان (اختياري)") },
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = Color(0xFFF59E0B),
                unfocusedBorderColor = Color(0xFF334155),
                focusedTextColor = Color.White,
                unfocusedTextColor = Color.White
            ),
            modifier = Modifier.fillMaxWidth().testTag("slogan_input")
        )

        // Uppercase Switch
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("أحرف كبيرة (Uppercase)", color = Color(0xFFCBD5E1), fontSize = 14.sp)
            Switch(
                checked = logo.isTextUppercase,
                onCheckedChange = { viewModel.toggleUppercase(it) },
                colors = SwitchDefaults.colors(
                    checkedThumbColor = Color(0xFF0F172A),
                    checkedTrackColor = Color(0xFFF59E0B)
                )
            )
        }

        // Letter Spacing Slider
        Column {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text("تباعد الأحرف", color = Color(0xFFCBD5E1), fontSize = 13.sp)
                Text("${logo.textLetterSpacing.toInt()}", color = Color(0xFFF59E0B), fontSize = 13.sp)
            }
            Slider(
                value = logo.textLetterSpacing,
                onValueChange = { viewModel.updateLetterSpacing(it) },
                valueRange = 0f..8f,
                colors = SliderDefaults.colors(
                    thumbColor = Color(0xFFF59E0B),
                    activeTrackColor = Color(0xFFF59E0B)
                )
            )
        }

        // Font Style Picker
        Text("نمط الخط والطباعة", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            items(LogoDesignOptions.fontStyles) { fontOpt ->
                val isSelected = logo.fontStyleKey == fontOpt.key
                FilterChip(
                    selected = isSelected,
                    onClick = { viewModel.updateFontStyle(fontOpt.key) },
                    label = { Text(fontOpt.nameAr) },
                    colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = Color(0xFFF59E0B),
                        selectedLabelColor = Color(0xFF0F172A),
                        containerColor = Color(0xFF1E293B),
                        labelColor = Color(0xFFCBD5E1)
                    )
                )
            }
        }

        // Text Colors
        Text("ألوان الخطوط", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
        val textPalette = listOf("#FFFFFF", "#FCD34D", "#38BDF8", "#34D399", "#FB7185", "#C084FC", "#94A3B8")
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            textPalette.forEach { hex ->
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(parseColorHex(hex))
                        .border(
                            width = if (logo.textColorHex == hex) 3.dp else 1.dp,
                            color = if (logo.textColorHex == hex) Color(0xFFF59E0B) else Color(0xFF475569),
                            shape = CircleShape
                        )
                        .clickable { viewModel.updateTextColor(hex) }
                )
            }
        }
        Spacer(modifier = Modifier.height(48.dp))
    }
}

@Composable
fun IconEditorTab(logo: LogoEntity, viewModel: LogoViewModel) {
    var selectedCat by remember { mutableStateOf("الكل") }

    val filteredIcons = remember(selectedCat) {
        if (selectedCat == "الكل") LogoIconLibrary.icons
        else LogoIconLibrary.icons.filter { it.category == selectedCat }
    }

    Column(
        modifier = Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        // Category Filter
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            items(LogoIconLibrary.categories) { cat ->
                val isSelected = selectedCat == cat
                FilterChip(
                    selected = isSelected,
                    onClick = { selectedCat = cat },
                    label = { Text(cat, fontSize = 12.sp) },
                    colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = Color(0xFFF59E0B),
                        selectedLabelColor = Color(0xFF0F172A),
                        containerColor = Color(0xFF1E293B),
                        labelColor = Color(0xFFCBD5E1)
                    )
                )
            }
        }

        // Icon Size & Scale Slider
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("حجم الأيقونة: ", color = Color(0xFFCBD5E1), fontSize = 12.sp)
            Slider(
                value = logo.iconScale,
                onValueChange = { viewModel.updateIconScale(it) },
                valueRange = 0.6f..1.5f,
                modifier = Modifier.weight(1f),
                colors = SliderDefaults.colors(
                    thumbColor = Color(0xFFF59E0B),
                    activeTrackColor = Color(0xFFF59E0B)
                )
            )
        }

        // Icons Grid
        LazyVerticalGrid(
            columns = GridCells.Fixed(4),
            modifier = Modifier.weight(1f),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            items(filteredIcons) { iconItem ->
                val isSelected = logo.iconKey == iconItem.key
                Card(
                    modifier = Modifier
                        .aspectRatio(1f)
                        .clickable { viewModel.updateIcon(iconItem.key, iconItem.category) }
                        .border(
                            width = if (isSelected) 2.dp else 1.dp,
                            color = if (isSelected) Color(0xFFF59E0B) else Color(0xFF334155),
                            shape = RoundedCornerShape(12.dp)
                        ),
                    shape = RoundedCornerShape(12.dp),
                    colors = CardDefaults.cardColors(
                        containerColor = if (isSelected) Color(0xFF1E293B) else Color(0xFF141A26)
                    )
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(8.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        androidx.compose.foundation.Canvas(modifier = Modifier.fillMaxSize()) {
                            iconItem.draw(
                                this,
                                parseColorHex(logo.iconColorHex),
                                parseColorHex(logo.iconSecondaryColorHex),
                                size.minDimension
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun BadgeEditorTab(logo: LogoEntity, viewModel: LogoViewModel) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Text("شكل الدرع والإطار الخارجي", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)

        // Badge Shapes list
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            items(LogoDesignOptions.badgeShapes) { shape ->
                val isSelected = logo.badgeBorderShape == shape.key
                FilterChip(
                    selected = isSelected,
                    onClick = { viewModel.updateBadgeBorder(shape.key, logo.badgeBorderColorHex, logo.badgeBorderSize) },
                    label = { Text(shape.nameAr) },
                    colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = Color(0xFFF59E0B),
                        selectedLabelColor = Color(0xFF0F172A),
                        containerColor = Color(0xFF1E293B),
                        labelColor = Color(0xFFCBD5E1)
                    )
                )
            }
        }

        // Thickness Slider
        if (logo.badgeBorderShape != "NONE") {
            Column {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text("سُمك الإطار", color = Color(0xFFCBD5E1), fontSize = 13.sp)
                    Text("${logo.badgeBorderSize.toInt()} px", color = Color(0xFFF59E0B), fontSize = 13.sp)
                }
                Slider(
                    value = logo.badgeBorderSize,
                    onValueChange = { viewModel.updateBadgeBorder(logo.badgeBorderShape, logo.badgeBorderColorHex, it) },
                    valueRange = 1f..6f,
                    colors = SliderDefaults.colors(
                        thumbColor = Color(0xFFF59E0B),
                        activeTrackColor = Color(0xFFF59E0B)
                    )
                )
            }

            // Border Colors
            Text("لون الإطار", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
            val badgeColors = listOf("#F59E0B", "#FCD34D", "#06B6D4", "#10B981", "#F43F5E", "#8B5CF6", "#FFFFFF")
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                badgeColors.forEach { hex ->
                    Box(
                        modifier = Modifier
                            .size(36.dp)
                            .clip(CircleShape)
                            .background(parseColorHex(hex))
                            .border(
                                width = if (logo.badgeBorderColorHex == hex) 3.dp else 1.dp,
                                color = if (logo.badgeBorderColorHex == hex) Color.White else Color(0xFF475569),
                                shape = CircleShape
                            )
                            .clickable {
                                viewModel.updateBadgeBorder(logo.badgeBorderShape, hex, logo.badgeBorderSize)
                            }
                    )
                }
            }
        }
        Spacer(modifier = Modifier.height(48.dp))
    }
}

@Composable
fun ColorsEditorTab(logo: LogoEntity, viewModel: LogoViewModel) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        // Color Harmonies Preset
        Text("بالتات ألوان تجارية جاهزة", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
        LazyRow(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            items(LogoDesignOptions.colorPresets) { preset ->
                Card(
                    modifier = Modifier
                        .clickable { viewModel.applyColorPreset(preset) }
                        .shadow(4.dp, RoundedCornerShape(12.dp)),
                    shape = RoundedCornerShape(12.dp),
                    colors = CardDefaults.cardColors(containerColor = Color(0xFF1E293B))
                ) {
                    Column(
                        modifier = Modifier.padding(10.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            Box(modifier = Modifier.size(20.dp).clip(CircleShape).background(parseColorHex(preset.primaryHex)))
                            Box(modifier = Modifier.size(20.dp).clip(CircleShape).background(parseColorHex(preset.secondaryHex)))
                            Box(modifier = Modifier.size(20.dp).clip(CircleShape).background(parseColorHex(preset.bgPrimaryHex)))
                        }
                        Spacer(modifier = Modifier.height(6.dp))
                        Text(preset.nameAr, color = Color(0xFFCBD5E1), fontSize = 11.sp, fontWeight = FontWeight.Medium)
                    }
                }
            }
        }

        // Background Style
        Text("نوع وتدرج الخلفية", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
        val bgTypes = listOf(
            Pair("GRADIENT_LINEAR", "تدرج خطي"),
            Pair("SOLID", "لون مصمت"),
            Pair("GRADIENT_RADIAL", "تدرج دائري"),
            Pair("DARK_GRID", "شبكة تقنية"),
            Pair("TRANSPARENT", "شفاف (PNG)")
        )
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            items(bgTypes) { (type, label) ->
                val isSelected = logo.bgType == type
                FilterChip(
                    selected = isSelected,
                    onClick = { viewModel.updateBackground(type, logo.bgColorPrimaryHex, logo.bgColorSecondaryHex) },
                    label = { Text(label, fontSize = 12.sp) },
                    colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = Color(0xFFF59E0B),
                        selectedLabelColor = Color(0xFF0F172A),
                        containerColor = Color(0xFF1E293B),
                        labelColor = Color(0xFFCBD5E1)
                    )
                )
            }
        }

        // Primary Icon Color
        Text("اللون الأساسي للأيقونة", color = Color(0xFFCBD5E1), fontSize = 13.sp)
        val colors1 = listOf("#F59E0B", "#06B6D4", "#10B981", "#EF4444", "#8B5CF6", "#EC4899", "#FFFFFF")
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            colors1.forEach { hex ->
                Box(
                    modifier = Modifier
                        .size(34.dp)
                        .clip(CircleShape)
                        .background(parseColorHex(hex))
                        .border(
                            width = if (logo.iconColorHex == hex) 3.dp else 1.dp,
                            color = if (logo.iconColorHex == hex) Color.White else Color(0xFF475569),
                            shape = CircleShape
                        )
                        .clickable { viewModel.updateIconColors(hex, logo.iconSecondaryColorHex) }
                )
            }
        }

        // Secondary Icon Color
        Text("اللون الثانوي للأيقونة", color = Color(0xFFCBD5E1), fontSize = 13.sp)
        val colors2 = listOf("#FCD34D", "#38BDF8", "#34D399", "#F87171", "#C4B5FD", "#F472B6", "#94A3B8")
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            colors2.forEach { hex ->
                Box(
                    modifier = Modifier
                        .size(34.dp)
                        .clip(CircleShape)
                        .background(parseColorHex(hex))
                        .border(
                            width = if (logo.iconSecondaryColorHex == hex) 3.dp else 1.dp,
                            color = if (logo.iconSecondaryColorHex == hex) Color.White else Color(0xFF475569),
                            shape = CircleShape
                        )
                        .clickable { viewModel.updateIconColors(logo.iconColorHex, hex) }
                )
            }
        }
        Spacer(modifier = Modifier.height(48.dp))
    }
}

@Composable
fun LayoutEditorTab(logo: LogoEntity, viewModel: LogoViewModel) {
    val layouts = listOf(
        Pair("ICON_TOP", "أيقونة بالأعلى (عمودي كلاسيك)"),
        Pair("ICON_LEFT", "أيقونة بالجانب (أفقي معاصر)"),
        Pair("MONOGRAM", "مونوغرام حرفي (رمز الحرف الأول)"),
        Pair("CIRCULAR_STAMP", "ختم دائري تجاري (شعار رسمي)")
    )

    Column(
        modifier = Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Text("توزيع وتخطيط عناصر الشعار", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)

        layouts.forEach { (type, label) ->
            val isSelected = logo.layoutType == type
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable { viewModel.updateLayout(type) }
                    .border(
                        width = if (isSelected) 2.dp else 1.dp,
                        color = if (isSelected) Color(0xFFF59E0B) else Color(0xFF334155),
                        shape = RoundedCornerShape(12.dp)
                    ),
                shape = RoundedCornerShape(12.dp),
                colors = CardDefaults.cardColors(
                    containerColor = if (isSelected) Color(0xFF1E293B) else Color(0xFF141A26)
                )
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(label, color = if (isSelected) Color.White else Color(0xFFCBD5E1), fontWeight = FontWeight.SemiBold)
                    if (isSelected) {
                        Text("مفعّل ✓", color = Color(0xFFF59E0B), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    }
                }
            }
        }
    }
}

@Composable
fun ExportDialog(
    logo: LogoEntity,
    onDismiss: () -> Unit,
    onShare: (transparent: Boolean) -> Unit,
    onSaveGallery: (transparent: Boolean) -> Unit
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Text("حفظ وتصدير الشعار التجاري", fontWeight = FontWeight.Bold, fontSize = 17.sp, color = Color.White)
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(
                    "اختر صيغة التصدير المناسبة لاستخدامك التجاري:",
                    color = Color(0xFF94A3B8),
                    fontSize = 13.sp
                )

                // Option 1: PNG Transparent
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(10.dp),
                    colors = CardDefaults.cardColors(containerColor = Color(0xFF1E293B))
                ) {
                    Column(modifier = Modifier.padding(12.dp)) {
                        Text("صيغة PNG بخلفية شفافة", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                        Text("مثالية للطباعة على الأكياس، الكروت، ومواقع الويب", color = Color(0xFF94A3B8), fontSize = 11.sp)
                        Spacer(modifier = Modifier.height(8.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Button(
                                onClick = { onSaveGallery(true) },
                                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFFF59E0B)),
                                shape = RoundedCornerShape(8.dp),
                                modifier = Modifier.weight(1f)
                            ) {
                                Text("حفظ بالمعرض", color = Color(0xFF0F172A), fontSize = 12.sp, fontWeight = FontWeight.Bold)
                            }
                            OutlinedButton(
                                onClick = { onShare(true) },
                                shape = RoundedCornerShape(8.dp),
                                modifier = Modifier.weight(1f)
                            ) {
                                Text("مشاركة PNG", color = Color(0xFF38BDF8), fontSize = 12.sp)
                            }
                        }
                    }
                }

                // Option 2: JPG with Full Branding
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(10.dp),
                    colors = CardDefaults.cardColors(containerColor = Color(0xFF1E293B))
                ) {
                    Column(modifier = Modifier.padding(12.dp)) {
                        Text("صيغة عالية الدقة بألوان الهوية", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                        Text("مثالية لصور الحسابات، السوشيال ميديا، والبروفايل", color = Color(0xFF94A3B8), fontSize = 11.sp)
                        Spacer(modifier = Modifier.height(8.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Button(
                                onClick = { onSaveGallery(false) },
                                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF10B981)),
                                shape = RoundedCornerShape(8.dp),
                                modifier = Modifier.weight(1f)
                            ) {
                                Text("حفظ بالمعرض", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                            }
                            OutlinedButton(
                                onClick = { onShare(false) },
                                shape = RoundedCornerShape(8.dp),
                                modifier = Modifier.weight(1f)
                            ) {
                                Text("مشاركة JPG", color = Color(0xFF38BDF8), fontSize = 12.sp)
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) {
                Text("إغلاق", color = Color(0xFF94A3B8))
            }
        },
        containerColor = Color(0xFF0F172A)
    )
}
