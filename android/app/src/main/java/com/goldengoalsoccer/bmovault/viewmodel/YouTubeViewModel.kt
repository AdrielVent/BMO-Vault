package com.goldengoalsoccer.bmovault.viewmodel

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.goldengoalsoccer.bmovault.BMOVaultApp
import com.goldengoalsoccer.bmovault.data.youtube.MissingApiKeyException
import com.goldengoalsoccer.bmovault.data.youtube.YouTubeSearchResult
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class YouTubeUiState(
    val hasApiKey: Boolean = false,
    val query: String = "",
    val isLoading: Boolean = false,
    val results: List<YouTubeSearchResult> = emptyList(),
    val error: String? = null,
)

class YouTubeViewModel(application: Application) : AndroidViewModel(application) {

    private val securePrefs = BMOVaultApp.instance.securePreferences
    private val apiClient = BMOVaultApp.instance.youTubeApiClient

    private val _state = MutableStateFlow(
        YouTubeUiState(hasApiKey = !securePrefs.getYouTubeApiKey().isNullOrBlank()),
    )
    val state: StateFlow<YouTubeUiState> = _state.asStateFlow()

    fun refreshApiKeyStatus() {
        _state.update { it.copy(hasApiKey = !securePrefs.getYouTubeApiKey().isNullOrBlank()) }
    }

    fun updateQuery(value: String) {
        _state.update { it.copy(query = value, error = null) }
    }

    fun search() {
        val apiKey = securePrefs.getYouTubeApiKey()
        if (apiKey.isNullOrBlank()) {
            _state.update { it.copy(hasApiKey = false, error = null) }
            return
        }
        val query = _state.value.query.trim()
        if (query.isEmpty()) return

        viewModelScope.launch {
            _state.update { it.copy(isLoading = true, error = null) }
            apiClient.search(apiKey, query)
                .onSuccess { results ->
                    _state.update { it.copy(isLoading = false, results = results) }
                }
                .onFailure { err ->
                    val message = when (err) {
                        is MissingApiKeyException -> "Add your YouTube API key in Settings"
                        else -> err.message ?: "Search failed"
                    }
                    _state.update { it.copy(isLoading = false, error = message) }
                }
        }
    }
}
