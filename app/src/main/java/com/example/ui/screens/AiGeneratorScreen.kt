package com.example.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.Psychology
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.data.AiBrandConcept
import com.example.data.LogoEntity
import com.example.ui.AiUiState
import com.example.ui.LogoViewModel
import com.example.ui.components.LogoCanvasView
import com.example.ui.components.parseColorHex

@Composable
fun AiGeneratorScreen(
    viewModel: LogoViewModel,
    onApplyConcept: () -> Unit,
    modifier: Modifier = Modifier
) {
    val aiState by viewModel.aiState.collectAsStateWithLifecycle()

    var companyName by remember { mutableStateOf("") }
    var selectedIndustry by remember { mutableStateOf("تقنية وبرمجيات") }
    var selectedStyle by remember { mutableStateOf("فاخر وملكي") }
    var additionalNotes by remember { mutableStateOf("") }

    val industries = listOf(
        "تقنية وبرمجيات",
        "مقاهي ومطاعم",
        "عقارات وهندسة",
        "فاخر وذهب",
        "صحة وجمال",
        "تجارة وتسويق",
        "سيارات ونقل"
    )

    val styles = listOf(
        "فاخر وملكي",
        "عصري وبسيط (Minimalist)",
        "تقني مستقبلي",
        "تراثي عربي كلاسيك",
        "طبيعي حيوي"
    )

    Column(
        modifier = modifier
            .fillMaxSize()
            .background(Color(0xFF090D16))
            .verticalScroll(rememberScrollState())
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        // AI Title Header
        Card(
            modifier = Modifier
                .fillMaxWidth()
                .shadow(12.dp, RoundedCornerShape(18.dp)),
            shape = RoundedCornerShape(18.dp),
            colors = CardDefaults.cardColors(containerColor = Color(0xFF1E293B))
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Box(
                    modifier = Modifier
                        .size(48.dp)
                        .clip(CircleShape)
                        .background(
                            Brush.linearGradient(listOf(Color(0xFFF59E0B), Color(0xFFD97706)))
                        ),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Default.AutoAwesome,
                        contentDescription = "AI",
                        tint = Color(0xFF0F172A),
                        modifier = Modifier.size(26.dp)
                    )
                }

                Spacer(modifier = Modifier.width(14.dp))

                Column {
                    Text(
                        text = "مبتكر الهويات التجارية بالذكاء الاصطناعي",
                        color = Color.White,
                        fontWeight = FontWeight.Bold,
                        fontSize = 15.sp
                    )
                    Text(
                        text = "يولد شعارات احترافية، سلوجانات تسويقية، ودلالات الألوان",
                        color = Color(0xFF94A3B8),
                        fontSize = 12.sp
                    )
                }
            }
        }

        // Input: Company Name
        OutlinedTextField(
            value = companyName,
            onValueChange = { companyName = it },
            label = { Text("اسم المشروع أو الشركة التجاري") },
            placeholder = { Text("مثال: سنابل الخير، Falcon Logistics، رواء...") },
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = Color(0xFFF59E0B),
                unfocusedBorderColor = Color(0xFF334155),
                focusedTextColor = Color.White,
                unfocusedTextColor = Color.White
            ),
            modifier = Modifier.fillMaxWidth().testTag("ai_company_name_input")
        )

        // Industry Chips
        Text("قطاع النشاط التجاري", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            items(industries) { ind ->
                val isSelected = selectedIndustry == ind
                FilterChip(
                    selected = isSelected,
                    onClick = { selectedIndustry = ind },
                    label = { Text(ind, fontSize = 12.sp) },
                    colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = Color(0xFFF59E0B),
                        selectedLabelColor = Color(0xFF0F172A),
                        containerColor = Color(0xFF1E293B),
                        labelColor = Color(0xFFCBD5E1)
                    )
                )
            }
        }

        // Style Preference
        Text("الأسلوب والشخصية البصرية المرجوة", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            items(styles) { st ->
                val isSelected = selectedStyle == st
                FilterChip(
                    selected = isSelected,
                    onClick = { selectedStyle = st },
                    label = { Text(st, fontSize = 12.sp) },
                    colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = Color(0xFFF59E0B),
                        selectedLabelColor = Color(0xFF0F172A),
                        containerColor = Color(0xFF1E293B),
                        labelColor = Color(0xFFCBD5E1)
                    )
                )
            }
        }

        // Additional notes
        OutlinedTextField(
            value = additionalNotes,
            onValueChange = { additionalNotes = it },
            label = { Text("ملاحظات إضافية (اختياري)") },
            placeholder = { Text("مثال: استهداف عملاء النخبة، التركيز على السرعة...") },
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = Color(0xFFF59E0B),
                unfocusedBorderColor = Color(0xFF334155),
                focusedTextColor = Color.White,
                unfocusedTextColor = Color.White
            ),
            modifier = Modifier.fillMaxWidth().testTag("ai_notes_input")
        )

        // Generate Action Button
        Button(
            onClick = {
                viewModel.generateAiBrand(
                    companyName = companyName,
                    industry = selectedIndustry,
                    styleVibe = selectedStyle,
                    description = additionalNotes
                )
            },
            modifier = Modifier
                .fillMaxWidth()
                .height(52.dp)
                .testTag("ai_generate_submit_btn"),
            colors = ButtonDefaults.buttonColors(containerColor = Color(0xFFF59E0B)),
            shape = RoundedCornerShape(14.dp)
        ) {
            if (aiState is AiUiState.Loading) {
                CircularProgressIndicator(
                    color = Color(0xFF0F172A),
                    modifier = Modifier.size(24.dp),
                    strokeWidth = 2.5.dp
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text("جاري ابتكار الهوية والشعار...", color = Color(0xFF0F172A), fontWeight = FontWeight.Bold)
            } else {
                Icon(
                    imageVector = Icons.Default.AutoAwesome,
                    contentDescription = null,
                    tint = Color(0xFF0F172A)
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text("ابتكار الشعار والهوية الآن", color = Color(0xFF0F172A), fontWeight = FontWeight.Bold, fontSize = 15.sp)
            }
        }

        // AI Result Card
        when (val state = aiState) {
            is AiUiState.Success -> {
                AiBrandResultView(
                    concept = state.concept,
                    onApply = { chosenSlogan ->
                        viewModel.applyAiConcept(state.concept, chosenSlogan)
                        onApplyConcept()
                    }
                )
            }
            is AiUiState.Error -> {
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(12.dp),
                    colors = CardDefaults.cardColors(containerColor = Color(0xFF7F1D1D))
                ) {
                    Text(
                        text = "عذراً: ${state.message}",
                        color = Color.White,
                        modifier = Modifier.padding(16.dp)
                    )
                }
            }
            else -> {}
        }

        Spacer(modifier = Modifier.height(60.dp))
    }
}

@Composable
fun AiBrandResultView(
    concept: AiBrandConcept,
    onApply: (selectedSlogan: String) -> Unit
) {
    var selectedSlogan by remember(concept) {
        mutableStateOf(concept.slogans.firstOrNull() ?: "")
    }

    // Generated Logo Preview Entity
    val previewLogo = remember(concept, selectedSlogan) {
        LogoEntity(
            name = concept.brandName,
            slogan = selectedSlogan,
            iconKey = concept.recommendedIconKey,
            iconColorHex = concept.primaryColorHex,
            iconSecondaryColorHex = concept.secondaryColorHex,
            badgeBorderColorHex = concept.primaryColorHex,
            badgeBorderShape = concept.recommendedBadgeShape,
            fontStyleKey = concept.recommendedFontStyle,
            textColorHex = "#FFFFFF",
            sloganColorHex = concept.secondaryColorHex,
            bgType = "GRADIENT_LINEAR",
            bgColorPrimaryHex = concept.bgPrimaryHex,
            bgColorSecondaryHex = "#1E293B"
        )
    }

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .shadow(16.dp, RoundedCornerShape(20.dp)),
        shape = RoundedCornerShape(20.dp),
        colors = CardDefaults.cardColors(containerColor = Color(0xFF1E293B))
    ) {
        Column(
            modifier = Modifier.padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(
                    imageVector = Icons.Default.Check,
                    contentDescription = null,
                    tint = Color(0xFF10B981),
                    modifier = Modifier.size(20.dp)
                )
                Spacer(modifier = Modifier.width(6.dp))
                Text(
                    text = "تم ابتكار الهوية والشعار بنجاح!",
                    color = Color(0xFF10B981),
                    fontWeight = FontWeight.Bold,
                    fontSize = 15.sp
                )
            }

            // Live generated Logo Canvas
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(200.dp),
                contentAlignment = Alignment.Center
            ) {
                LogoCanvasView(
                    logo = previewLogo,
                    modifier = Modifier.size(190.dp),
                    showBorder = true
                )
            }

            // Brand Story
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(12.dp),
                colors = CardDefaults.cardColors(containerColor = Color(0xFF0F172A))
            ) {
                Column(modifier = Modifier.padding(12.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(imageVector = Icons.Default.Lightbulb, contentDescription = null, tint = Color(0xFFF59E0B), modifier = Modifier.size(16.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text("قصة الهوية والرسالة", color = Color(0xFFF59E0B), fontSize = 12.sp, fontWeight = FontWeight.Bold)
                    }
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(concept.brandStory, color = Color(0xFFCBD5E1), fontSize = 13.sp)
                }
            }

            // Color Psychology
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(12.dp),
                colors = CardDefaults.cardColors(containerColor = Color(0xFF0F172A))
            ) {
                Column(modifier = Modifier.padding(12.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(imageVector = Icons.Default.Psychology, contentDescription = null, tint = Color(0xFF38BDF8), modifier = Modifier.size(16.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text("سيكولوجية الألوان المختارة", color = Color(0xFF38BDF8), fontSize = 12.sp, fontWeight = FontWeight.Bold)
                    }
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(concept.colorPsychology, color = Color(0xFFCBD5E1), fontSize = 13.sp)

                    Spacer(modifier = Modifier.height(8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(modifier = Modifier.size(24.dp).clip(CircleShape).background(parseColorHex(concept.primaryColorHex)))
                        Box(modifier = Modifier.size(24.dp).clip(CircleShape).background(parseColorHex(concept.secondaryColorHex)))
                        Box(modifier = Modifier.size(24.dp).clip(CircleShape).background(parseColorHex(concept.bgPrimaryHex)))
                    }
                }
            }

            // Choose Tagline / Slogan
            Text("اختر السلوجان الأنسب لعلامتك:", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp)
            concept.slogans.forEach { sloganOption ->
                val isSelected = selectedSlogan == sloganOption
                Card(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { selectedSlogan = sloganOption },
                    shape = RoundedCornerShape(10.dp),
                    colors = CardDefaults.cardColors(
                        containerColor = if (isSelected) Color(0xFF334155) else Color(0xFF0F172A)
                    )
                ) {
                    Row(
                        modifier = Modifier.padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            modifier = Modifier
                                .size(16.dp)
                                .clip(CircleShape)
                                .background(if (isSelected) Color(0xFFF59E0B) else Color(0xFF475569))
                        )
                        Spacer(modifier = Modifier.width(10.dp))
                        Text(
                            text = sloganOption,
                            color = if (isSelected) Color.White else Color(0xFFCBD5E1),
                            fontSize = 13.sp,
                            fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Normal
                        )
                    }
                }
            }

            // Apply to Editor Button
            Button(
                onClick = { onApply(selectedSlogan) },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(48.dp)
                    .testTag("apply_ai_to_editor_btn"),
                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF10B981)),
                shape = RoundedCornerShape(12.dp)
            ) {
                Text(
                    text = "تطبيق على المحرر والتعديل بحرية 🎨",
                    color = Color.White,
                    fontWeight = FontWeight.Bold,
                    fontSize = 14.sp
                )
            }
        }
    }
}
