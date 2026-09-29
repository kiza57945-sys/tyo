package com.example.ui

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.data.AiBrandConcept
import com.example.data.GeminiLogoService
import com.example.data.LogoDatabase
import com.example.data.LogoEntity
import com.example.data.LogoRepository
import com.example.ui.components.LogoDesignOptions
import com.example.ui.components.LogoTemplates
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

sealed interface AiUiState {
    object Idle : AiUiState
    object Loading : AiUiState
    data class Success(val concept: AiBrandConcept) : AiUiState
    data class Error(val message: String) : AiUiState
}

class LogoViewModel(application: Application) : AndroidViewModel(application) {

    private val repository: LogoRepository
    private val geminiService = GeminiLogoService()

    val savedLogos: StateFlow<List<LogoEntity>>

    private val _currentLogo = MutableStateFlow<LogoEntity>(LogoTemplates.templates.first())
    val currentLogo: StateFlow<LogoEntity> = _currentLogo.asStateFlow()

    private val _aiState = MutableStateFlow<AiUiState>(AiUiState.Idle)
    val aiState: StateFlow<AiUiState> = _aiState.asStateFlow()

    private val _saveStatusMessage = MutableStateFlow<String?>(null)
    val saveStatusMessage: StateFlow<String?> = _saveStatusMessage.asStateFlow()

    init {
        val dao = LogoDatabase.getDatabase(application).logoDao()
        repository = LogoRepository(dao)
        savedLogos = repository.allLogos.stateIn(
            scope = viewModelScope,
            started = SharingStarted.WhileSubscribed(5000),
            initialValue = emptyList()
        )
    }

    fun updateName(name: String) {
        _currentLogo.value = _currentLogo.value.copy(name = name, updatedAt = System.currentTimeMillis())
    }

    fun updateSlogan(slogan: String) {
        _currentLogo.value = _currentLogo.value.copy(slogan = slogan, updatedAt = System.currentTimeMillis())
    }

    fun updateIcon(key: String, category: String) {
        _currentLogo.value = _currentLogo.value.copy(
            iconKey = key,
            iconCategory = category,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateIconColors(primaryHex: String, secondaryHex: String) {
        _currentLogo.value = _currentLogo.value.copy(
            iconColorHex = primaryHex,
            iconSecondaryColorHex = secondaryHex,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateIconScale(scale: Float) {
        _currentLogo.value = _currentLogo.value.copy(
            iconScale = scale.coerceIn(0.5f, 1.8f),
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateIconOffsetY(offset: Float) {
        _currentLogo.value = _currentLogo.value.copy(
            iconOffsetY = offset,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateTextColor(hex: String) {
        _currentLogo.value = _currentLogo.value.copy(
            textColorHex = hex,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateSloganColor(hex: String) {
        _currentLogo.value = _currentLogo.value.copy(
            sloganColorHex = hex,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateFontStyle(styleKey: String) {
        _currentLogo.value = _currentLogo.value.copy(
            fontStyleKey = styleKey,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateLetterSpacing(spacing: Float) {
        _currentLogo.value = _currentLogo.value.copy(
            textLetterSpacing = spacing,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun toggleUppercase(isUpper: Boolean) {
        _currentLogo.value = _currentLogo.value.copy(
            isTextUppercase = isUpper,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateBadgeBorder(shape: String, colorHex: String, size: Float) {
        _currentLogo.value = _currentLogo.value.copy(
            badgeBorderShape = shape,
            badgeBorderColorHex = colorHex,
            badgeBorderSize = size,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateBackground(type: String, primaryHex: String, secondaryHex: String) {
        _currentLogo.value = _currentLogo.value.copy(
            bgType = type,
            bgColorPrimaryHex = primaryHex,
            bgColorSecondaryHex = secondaryHex,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun applyColorPreset(preset: LogoDesignOptions.ColorPreset) {
        _currentLogo.value = _currentLogo.value.copy(
            iconColorHex = preset.primaryHex,
            iconSecondaryColorHex = preset.secondaryHex,
            badgeBorderColorHex = preset.primaryHex,
            textColorHex = if (preset.nameEn == "Monochrome") "#FFFFFF" else preset.secondaryHex,
            sloganColorHex = preset.secondaryHex,
            bgColorPrimaryHex = preset.bgPrimaryHex,
            bgColorSecondaryHex = preset.bgSecondaryHex,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun updateLayout(layoutType: String) {
        _currentLogo.value = _currentLogo.value.copy(
            layoutType = layoutType,
            updatedAt = System.currentTimeMillis()
        )
    }

    fun loadLogo(logo: LogoEntity) {
        _currentLogo.value = logo
    }

    fun saveCurrentLogo(onSaved: (Long) -> Unit = {}) {
        viewModelScope.launch {
            val logoToSave = _currentLogo.value.copy(updatedAt = System.currentTimeMillis())
            val id = repository.saveLogo(logoToSave)
            _currentLogo.value = logoToSave.copy(id = id)
            _saveStatusMessage.value = "تم حفظ الشعار في مشاريعك بنجاح! ✨"
            onSaved(id)
        }
    }

    fun clearStatusMessage() {
        _saveStatusMessage.value = null
    }

    fun deleteSavedLogo(id: Long) {
        viewModelScope.launch {
            repository.deleteLogo(id)
        }
    }

    fun generateAiBrand(
        companyName: String,
        industry: String,
        styleVibe: String,
        description: String
    ) {
        viewModelScope.launch {
            _aiState.value = AiUiState.Loading
            val result = geminiService.generateBrandConcept(companyName, industry, styleVibe, description)
            result.onSuccess { concept ->
                _aiState.value = AiUiState.Success(concept)
            }.onFailure { err ->
                _aiState.value = AiUiState.Error(err.message ?: "حدث خطأ غير متوقع")
            }
        }
    }

    fun applyAiConcept(concept: AiBrandConcept, selectedSlogan: String? = null) {
        val sloganToUse = selectedSlogan ?: concept.slogans.firstOrNull() ?: ""
        _currentLogo.value = _currentLogo.value.copy(
            name = concept.brandName,
            slogan = sloganToUse,
            iconKey = concept.recommendedIconKey,
            iconColorHex = concept.primaryColorHex,
            iconSecondaryColorHex = concept.secondaryColorHex,
            badgeBorderColorHex = concept.primaryColorHex,
            badgeBorderShape = concept.recommendedBadgeShape,
            fontStyleKey = concept.recommendedFontStyle,
            textColorHex = "#FFFFFF",
            sloganColorHex = concept.secondaryColorHex,
            bgColorPrimaryHex = concept.bgPrimaryHex,
            bgType = "GRADIENT_LINEAR",
            updatedAt = System.currentTimeMillis()
        )
    }
}
