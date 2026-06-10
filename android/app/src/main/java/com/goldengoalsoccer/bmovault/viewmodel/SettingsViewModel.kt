package com.goldengoalsoccer.bmovault.viewmodel

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import com.goldengoalsoccer.bmovault.BMOVaultApp
import com.goldengoalsoccer.bmovault.ui.theme.BMOThemeMode
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

data class SettingsUiState(
    val themeMode: BMOThemeMode = BMOThemeMode.CLASSIC,
    val apiKeyDraft: String = "",
    val hasApiKey: Boolean = false,
    val savedMessage: String? = null,
)

class SettingsViewModel(application: Application) : AndroidViewModel(application) {

    private val securePrefs = BMOVaultApp.instance.securePreferences

    private val _state = MutableStateFlow(loadState())
    val state: StateFlow<SettingsUiState> = _state.asStateFlow()

    private fun loadState(): SettingsUiState {
        val key = securePrefs.getYouTubeApiKey()
        return SettingsUiState(
            themeMode = BMOThemeMode.from(securePrefs.getThemeMode()),
            apiKeyDraft = key.orEmpty(),
            hasApiKey = !key.isNullOrBlank(),
        )
    }

    fun setThemeMode(mode: BMOThemeMode) {
        securePrefs.setThemeMode(mode.storageKey)
        _state.update { it.copy(themeMode = mode) }
    }

    fun updateApiKeyDraft(value: String) {
        _state.update { it.copy(apiKeyDraft = value, savedMessage = null) }
    }

    fun saveApiKey() {
        val key = _state.value.apiKeyDraft.trim()
        if (key.isNotEmpty()) {
            securePrefs.setYouTubeApiKey(key)
            _state.update {
                it.copy(hasApiKey = true, savedMessage = "API key saved securely")
            }
        }
    }

    fun clearApiKey() {
        securePrefs.clearYouTubeApiKey()
        _state.update {
            it.copy(apiKeyDraft = "", hasApiKey = false, savedMessage = "API key removed")
        }
    }
}
