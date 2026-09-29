package com.example

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Brush
import androidx.compose.material.icons.filled.Dashboard
import androidx.compose.material.icons.filled.Folder
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.ui.LogoViewModel
import com.example.ui.screens.AiGeneratorScreen
import com.example.ui.screens.LogoEditorScreen
import com.example.ui.screens.MockupsScreen
import com.example.ui.screens.SavedLogosScreen
import com.example.ui.screens.TemplatesScreen
import com.example.ui.theme.MyApplicationTheme

enum class MainTab(val titleAr: String, val icon: ImageVector, val tag: String) {
    TEMPLATES("القوالب", Icons.Default.Dashboard, "tab_templates"),
    EDITOR("المحرر", Icons.Default.Brush, "tab_editor"),
    AI("المساعد الذكي", Icons.Default.AutoAwesome, "tab_ai"),
    MOCKUPS("موك أب", Icons.Default.Visibility, "tab_mockups"),
    SAVED("شعاراتي", Icons.Default.Folder, "tab_saved")
}

class MainActivity : ComponentActivity() {
    private val viewModel: LogoViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            MyApplicationTheme {
                CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
                    LogoCraftApp(viewModel = viewModel)
                }
            }
        }
    }
}

@Composable
fun LogoCraftApp(viewModel: LogoViewModel) {
    var currentTab by remember { mutableStateOf(MainTab.TEMPLATES) }
    var navigationStack by remember { mutableStateOf(listOf(MainTab.TEMPLATES)) }

    val currentLogo by viewModel.currentLogo.collectAsStateWithLifecycle()

    fun navigateTo(tab: MainTab) {
        if (currentTab != tab) {
            navigationStack = navigationStack + tab
            currentTab = tab
        }
    }

    // Handle Back Press to pop screen stack
    BackHandler(enabled = navigationStack.size > 1) {
        navigationStack = navigationStack.dropLast(1)
        currentTab = navigationStack.lastOrNull() ?: MainTab.TEMPLATES
    }

    Scaffold(
        modifier = Modifier.fillMaxSize(),
        bottomBar = {
            NavigationBar(
                containerColor = Color(0xFF131B2A),
                contentColor = Color(0xFFF59E0B),
                modifier = Modifier
                    .windowInsetsPadding(WindowInsets.navigationBars)
                    .testTag("bottom_nav_bar")
            ) {
                MainTab.values().forEach { tab ->
                    val isSelected = currentTab == tab
                    NavigationBarItem(
                        selected = isSelected,
                        onClick = { navigateTo(tab) },
                        icon = {
                            Icon(
                                imageVector = tab.icon,
                                contentDescription = tab.titleAr,
                                modifier = Modifier.size(20.dp)
                            )
                        },
                        label = {
                            Text(
                                text = tab.titleAr,
                                fontSize = 11.sp,
                                fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Normal
                            )
                        },
                        colors = NavigationBarItemDefaults.colors(
                            selectedIconColor = Color(0xFF0F172A),
                            selectedTextColor = Color(0xFFF59E0B),
                            indicatorColor = Color(0xFFF59E0B),
                            unselectedIconColor = Color(0xFF94A3B8),
                            unselectedTextColor = Color(0xFF94A3B8)
                        ),
                        modifier = Modifier.testTag(tab.tag)
                    )
                }
            }
        }
    ) { innerPadding ->
        when (currentTab) {
            MainTab.TEMPLATES -> {
                TemplatesScreen(
                    onSelectTemplate = { selectedTemplate ->
                        viewModel.loadLogo(selectedTemplate)
                        navigateTo(MainTab.EDITOR)
                    },
                    onNavigateToAi = {
                        navigateTo(MainTab.AI)
                    },
                    modifier = Modifier.padding(innerPadding)
                )
            }
            MainTab.EDITOR -> {
                LogoEditorScreen(
                    viewModel = viewModel,
                    logo = currentLogo,
                    onNavigateToMockups = {
                        navigateTo(MainTab.MOCKUPS)
                    },
                    modifier = Modifier.padding(innerPadding)
                )
            }
            MainTab.AI -> {
                AiGeneratorScreen(
                    viewModel = viewModel,
                    onApplyConcept = {
                        navigateTo(MainTab.EDITOR)
                    },
                    modifier = Modifier.padding(innerPadding)
                )
            }
            MainTab.MOCKUPS -> {
                MockupsScreen(
                    logo = currentLogo,
                    onNavigateToEditor = {
                        navigateTo(MainTab.EDITOR)
                    },
                    modifier = Modifier.padding(innerPadding)
                )
            }
            MainTab.SAVED -> {
                SavedLogosScreen(
                    viewModel = viewModel,
                    onOpenInEditor = { savedLogo ->
                        viewModel.loadLogo(savedLogo)
                        navigateTo(MainTab.EDITOR)
                    },
                    onNavigateToCreate = {
                        navigateTo(MainTab.TEMPLATES)
                    },
                    modifier = Modifier.padding(innerPadding)
                )
            }
        }
    }
}
