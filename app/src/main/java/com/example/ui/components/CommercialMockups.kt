package com.example.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.BusinessCenter
import androidx.compose.material.icons.filled.Coffee
import androidx.compose.material.icons.filled.CorporateFare
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.PhoneIphone
import androidx.compose.material.icons.filled.Store
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ScrollableTabRow
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.data.LogoEntity

data class MockupType(
    val id: Int,
    val titleAr: String,
    val titleEn: String,
    val icon: ImageVector
)

val mockupTypes = listOf(
    MockupType(0, "بطاقة عمل", "Business Card", Icons.Default.BusinessCenter),
    MockupType(1, "واجهة متجر", "Storefront", Icons.Default.Store),
    MockupType(2, "كوب قهوة", "Coffee Cup", Icons.Default.Coffee),
    MockupType(3, "أيقونة تطبيق", "App Icon", Icons.Default.PhoneIphone),
    MockupType(4, "ورق رسمي", "Letterhead", Icons.Default.Description),
    MockupType(5, "لوحة شركة", "Signage", Icons.Default.CorporateFare)
)

@Composable
fun CommercialMockupViewer(
    logo: LogoEntity,
    modifier: Modifier = Modifier
) {
    var selectedMockupIndex by remember { mutableIntStateOf(0) }

    Column(modifier = modifier.fillMaxWidth()) {
        ScrollableTabRow(
            selectedTabIndex = selectedMockupIndex,
            edgePadding = 16.dp,
            containerColor = Color.Transparent,
            contentColor = Color(0xFFF59E0B)
        ) {
            mockupTypes.forEachIndexed { index, item ->
                Tab(
                    selected = selectedMockupIndex == index,
                    onClick = { selectedMockupIndex = index },
                    text = { Text(item.titleAr, fontWeight = FontWeight.Bold, fontSize = 13.sp) },
                    icon = { Icon(item.icon, contentDescription = item.titleAr, modifier = Modifier.size(18.dp)) }
                )
            }
        }

        Spacer(modifier = Modifier.height(16.dp))

        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp),
            contentAlignment = Alignment.Center
        ) {
            when (selectedMockupIndex) {
                0 -> BusinessCardMockup(logo)
                1 -> StorefrontMockup(logo)
                2 -> CoffeeCupMockup(logo)
                3 -> AppIconMockup(logo)
                4 -> LetterheadMockup(logo)
                else -> SignageMockup(logo)
            }
        }
    }
}

@Composable
fun BusinessCardMockup(logo: LogoEntity) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(1.68f)
            .shadow(16.dp, RoundedCornerShape(14.dp)),
        shape = RoundedCornerShape(14.dp),
        colors = CardDefaults.cardColors(containerColor = Color(0xFF141923))
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.linearGradient(
                        listOf(Color(0xFF182232), Color(0xFF0F141E), Color(0xFF0A0D14))
                    )
                )
                .border(1.dp, Color(0xFF334155).copy(alpha = 0.6f), RoundedCornerShape(14.dp))
                .padding(20.dp)
        ) {
            // Gold edge accent
            Box(
                modifier = Modifier
                    .width(4.dp)
                    .height(48.dp)
                    .clip(RoundedCornerShape(2.dp))
                    .background(Color(0xFFF59E0B))
                    .align(Alignment.TopStart)
            )

            // Logo in the center
            Box(
                modifier = Modifier
                    .size(130.dp)
                    .align(Alignment.Center)
            ) {
                LogoCanvasView(
                    logo = logo.copy(bgType = "TRANSPARENT", badgeBorderSize = 1.5f),
                    showBorder = false
                )
            }

            // Bottom details
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .align(Alignment.BottomCenter),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.Bottom
            ) {
                Column {
                    Text(
                        text = "المدير العام / CEO",
                        color = Color(0xFF94A3B8),
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Medium
                    )
                    Text(
                        text = "+966 50 123 4567",
                        color = Color(0xFFCBD5E1),
                        fontSize = 11.sp,
                        fontFamily = FontFamily.Monospace
                    )
                }

                Column(horizontalAlignment = Alignment.End) {
                    Text(
                        text = "contact@${logo.name.lowercase().replace("\\s+".toRegex(), "")}.com",
                        color = Color(0xFF94A3B8),
                        fontSize = 10.sp
                    )
                    Text(
                        text = "www.${logo.name.lowercase().replace("\\s+".toRegex(), "")}.com",
                        color = Color(0xFF38BDF8),
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }
}

@Composable
fun StorefrontMockup(logo: LogoEntity) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(1.4f)
            .shadow(16.dp, RoundedCornerShape(16.dp)),
        shape = RoundedCornerShape(16.dp)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.verticalGradient(
                        listOf(Color(0xFF1E293B), Color(0xFF0F172A), Color(0xFF020617))
                    )
                )
        ) {
            // Modern wood/concrete architectural facade line
            Column(modifier = Modifier.fillMaxSize()) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .weight(0.7f)
                        .background(
                            Brush.linearGradient(
                                listOf(Color(0xFF2B2520), Color(0xFF1C1814))
                            )
                        ),
                    contentAlignment = Alignment.Center
                ) {
                    // Backlight aura behind logo
                    Box(
                        modifier = Modifier
                            .size(180.dp)
                            .clip(CircleShape)
                            .background(
                                Brush.radialGradient(
                                    listOf(Color(0xFFF59E0B).copy(alpha = 0.25f), Color.Transparent)
                                )
                            )
                    )

                    // 3D Mounted Signboard
                    Card(
                        modifier = Modifier
                            .size(150.dp)
                            .shadow(24.dp, RoundedCornerShape(18.dp)),
                        shape = RoundedCornerShape(18.dp),
                        colors = CardDefaults.cardColors(containerColor = Color(0xFF111827))
                    ) {
                        LogoCanvasView(
                            logo = logo,
                            modifier = Modifier.fillMaxSize(),
                            showBorder = true
                        )
                    }
                }

                // Glass shop window with reflection
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .weight(0.3f)
                        .background(Color(0xFF0B111E).copy(alpha = 0.95f))
                        .border(1.dp, Color(0xFF334155))
                        .padding(horizontal = 16.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = "WELCOME • أهلاً بكم",
                        color = Color(0xFF64748B),
                        fontSize = 11.sp,
                        letterSpacing = 3.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }
}

@Composable
fun CoffeeCupMockup(logo: LogoEntity) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(1.3f)
            .shadow(16.dp, RoundedCornerShape(16.dp)),
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = Color(0xFF181512))
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.radialGradient(
                        listOf(Color(0xFF2C241D), Color(0xFF120E0A))
                    )
                ),
            contentAlignment = Alignment.Center
        ) {
            // Stylized cup
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center
            ) {
                // Lid
                Box(
                    modifier = Modifier
                        .width(130.dp)
                        .height(18.dp)
                        .clip(RoundedCornerShape(topStart = 8.dp, topEnd = 8.dp))
                        .background(Color(0xFF262626))
                )

                // Cup Body (Kraft paper look)
                Box(
                    modifier = Modifier
                        .width(120.dp)
                        .height(150.dp)
                        .clip(RoundedCornerShape(bottomStart = 16.dp, bottomEnd = 16.dp))
                        .background(
                            Brush.verticalGradient(
                                listOf(Color(0xFFD4A373), Color(0xFFBC8A5F), Color(0xFFA47148))
                            )
                        )
                        .padding(12.dp),
                    contentAlignment = Alignment.Center
                ) {
                    // Stamped Logo in circular kraft stamp
                    Box(
                        modifier = Modifier
                            .size(76.dp)
                            .clip(CircleShape)
                            .background(Color(0xFF22150D).copy(alpha = 0.85f))
                            .border(1.dp, Color(0xFFD4A373).copy(alpha = 0.6f), CircleShape)
                            .padding(4.dp)
                    ) {
                        LogoCanvasView(
                            logo = logo.copy(bgType = "TRANSPARENT"),
                            modifier = Modifier.fillMaxSize(),
                            showBorder = false
                        )
                    }
                }
            }
        }
    }
}

@Composable
fun AppIconMockup(logo: LogoEntity) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(1.4f)
            .shadow(16.dp, RoundedCornerShape(16.dp)),
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = Color(0xFF0F172A))
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.linearGradient(
                        listOf(Color(0xFF1E1B4B), Color(0xFF0F172A), Color(0xFF020617))
                    )
                ),
            contentAlignment = Alignment.Center
        ) {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center
            ) {
                // App squircle badge
                Card(
                    modifier = Modifier
                        .size(105.dp)
                        .shadow(20.dp, RoundedCornerShape(24.dp)),
                    shape = RoundedCornerShape(24.dp)
                ) {
                    LogoCanvasView(
                        logo = logo,
                        modifier = Modifier.fillMaxSize(),
                        showBorder = false
                    )
                }

                Spacer(modifier = Modifier.height(12.dp))

                Text(
                    text = logo.name,
                    color = Color.White,
                    fontWeight = FontWeight.Bold,
                    fontSize = 15.sp
                )

                Text(
                    text = "Commercial Edition",
                    color = Color(0xFF94A3B8),
                    fontSize = 11.sp
                )
            }
        }
    }
}

@Composable
fun LetterheadMockup(logo: LogoEntity) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(1.25f)
            .shadow(16.dp, RoundedCornerShape(14.dp)),
        shape = RoundedCornerShape(14.dp),
        colors = CardDefaults.cardColors(containerColor = Color(0xFFF8FAFC))
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(20.dp)
        ) {
            // Header with logo
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .align(Alignment.TopCenter),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Box(modifier = Modifier.size(68.dp)) {
                    LogoCanvasView(
                        logo = logo.copy(bgType = "TRANSPARENT"),
                        modifier = Modifier.fillMaxSize(),
                        showBorder = false
                    )
                }

                Column(horizontalAlignment = Alignment.End) {
                    Text(
                        text = "وثيقة رسمية معتمدة",
                        color = Color(0xFF0F172A),
                        fontWeight = FontWeight.Bold,
                        fontSize = 12.sp
                    )
                    Text(
                        text = "Ref: #LC-${System.currentTimeMillis() % 10000}",
                        color = Color(0xFF64748B),
                        fontSize = 10.sp,
                        fontFamily = FontFamily.Monospace
                    )
                }
            }

            // Divider line
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(2.dp)
                    .background(Color(0xFFE2E8F0))
                    .align(Alignment.TopCenter)
                    .padding(top = 74.dp)
            )

            // Mockup text lines
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .align(Alignment.Center)
                    .padding(top = 40.dp)
            ) {
                Box(modifier = Modifier.fillMaxWidth(0.85f).height(6.dp).clip(RoundedCornerShape(3.dp)).background(Color(0xFFCBD5E1)))
                Spacer(modifier = Modifier.height(8.dp))
                Box(modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)).background(Color(0xFFE2E8F0)))
                Spacer(modifier = Modifier.height(8.dp))
                Box(modifier = Modifier.fillMaxWidth(0.92f).height(6.dp).clip(RoundedCornerShape(3.dp)).background(Color(0xFFE2E8F0)))
                Spacer(modifier = Modifier.height(8.dp))
                Box(modifier = Modifier.fillMaxWidth(0.6f).height(6.dp).clip(RoundedCornerShape(3.dp)).background(Color(0xFFE2E8F0)))
            }

            // Bottom Stamp
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .align(Alignment.BottomCenter),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "الختم الرسمي والتوقيع المعتمد",
                    color = Color(0xFF94A3B8),
                    fontSize = 9.sp
                )

                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .border(1.5.dp, Color(0xFFF59E0B), CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Text(text = "SEAL", color = Color(0xFFF59E0B), fontSize = 8.sp, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@Composable
fun SignageMockup(logo: LogoEntity) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(1.5f)
            .shadow(16.dp, RoundedCornerShape(16.dp)),
        shape = RoundedCornerShape(16.dp)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.radialGradient(
                        listOf(Color(0xFF1E293B), Color(0xFF020617))
                    )
                ),
            contentAlignment = Alignment.Center
        ) {
            Card(
                modifier = Modifier
                    .fillMaxWidth(0.78f)
                    .height(95.dp)
                    .shadow(18.dp, RoundedCornerShape(12.dp)),
                shape = RoundedCornerShape(12.dp),
                colors = CardDefaults.cardColors(containerColor = Color(0xFF0F172A))
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .border(1.dp, Color(0xFF38BDF8).copy(alpha = 0.5f), RoundedCornerShape(12.dp))
                        .padding(horizontal = 16.dp),
                    contentAlignment = Alignment.Center
                ) {
                    LogoCanvasView(
                        logo = logo.copy(bgType = "TRANSPARENT", layoutType = "ICON_LEFT"),
                        modifier = Modifier.fillMaxSize(),
                        showBorder = false
                    )
                }
            }
        }
    }
}
