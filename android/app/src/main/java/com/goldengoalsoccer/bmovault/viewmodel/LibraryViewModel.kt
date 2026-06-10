package com.goldengoalsoccer.bmovault.viewmodel

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.goldengoalsoccer.bmovault.BMOVaultApp
import com.goldengoalsoccer.bmovault.data.youtube.YouTubeSearchResult
import com.goldengoalsoccer.bmovault.playback.TrackItem
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class LibraryUiState(
    val offlineTracks: List<TrackItem> = emptyList(),
    val resolvingId: String? = null,
    val resolveError: String? = null,
)

class LibraryViewModel(application: Application) : AndroidViewModel(application) {

    private val apiClient = BMOVaultApp.instance.youTubeApiClient

    private val _state = MutableStateFlow(
        LibraryUiState(
            offlineTracks = listOf(
                TrackItem(
                    id = "demo-1",
                    title = "BMO Vault Demo",
                    artist = "Offline Shelf",
                    streamUrl = "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3",
                ),
            ),
        ),
    )
    val state: StateFlow<LibraryUiState> = _state.asStateFlow()

    fun playYouTubeResult(
        result: YouTubeSearchResult,
        onReady: (TrackItem) -> Unit,
    ) {
        viewModelScope.launch {
            _state.update { it.copy(resolvingId = result.videoId, resolveError = null) }
            apiClient.resolveStreamUrl(result.videoId)
                .onSuccess { info ->
                    val track = TrackItem(
                        id = info.videoId,
                        title = info.title,
                        artist = result.channelTitle,
                        streamUrl = info.streamUrl,
                        artworkUrl = result.thumbnailUrl,
                    )
                    _state.update {
                        it.copy(
                            resolvingId = null,
                            offlineTracks = it.offlineTracks + track,
                        )
                    }
                    onReady(track)
                }
                .onFailure { err ->
                    _state.update {
                        it.copy(resolvingId = null, resolveError = err.message)
                    }
                }
        }
    }
}
