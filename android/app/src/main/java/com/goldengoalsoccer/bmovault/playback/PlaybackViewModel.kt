package com.goldengoalsoccer.bmovault.playback

import android.app.Application
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.IBinder
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

class PlaybackViewModel(application: Application) : AndroidViewModel(application) {

    private val _state = MutableStateFlow(PlaybackUiState())
    val state: StateFlow<PlaybackUiState> = _state.asStateFlow()

    private var service: PlaybackService? = null
    private var pollJob: Job? = null

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            val playbackBinder = binder as? PlaybackService.PlaybackBinder ?: return
            service = playbackBinder.service
            attachPlayerListener(playbackBinder.service.player)
            refreshFromPlayer()
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            service = null
        }
    }

    init {
        bindService()
    }

    private fun bindService() {
        val ctx = getApplication<Application>()
        val intent = Intent(ctx, PlaybackService::class.java)
        ctx.startForegroundService(intent)
        ctx.bindService(intent, connection, Context.BIND_AUTO_CREATE)
    }

    private fun attachPlayerListener(player: Player) {
        player.addListener(object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) = refreshFromPlayer()
            override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) = refreshFromPlayer()
            override fun onPlaybackStateChanged(playbackState: Int) = refreshFromPlayer()
        })
        startPolling()
    }

    private fun startPolling() {
        pollJob?.cancel()
        pollJob = viewModelScope.launch {
            while (true) {
                refreshFromPlayer()
                delay(500)
            }
        }
    }

    private fun refreshFromPlayer() {
        val player = service?.player ?: return
        val item = player.currentMediaItem
        _state.update {
            PlaybackUiState(
                isActive = item != null,
                title = item?.mediaMetadata?.title?.toString().orEmpty(),
                artist = item?.mediaMetadata?.artist?.toString().orEmpty(),
                isPlaying = player.isPlaying,
                positionMs = player.currentPosition.coerceAtLeast(0L),
                durationMs = player.duration.coerceAtLeast(0L),
            )
        }
    }

    fun play(track: TrackItem) {
        val ctx = getApplication<Application>()
        val intent = Intent(ctx, PlaybackService::class.java).apply {
            action = PlaybackService.ACTION_PLAY
            putExtra(PlaybackService.EXTRA_STREAM_URL, track.streamUrl)
            putExtra(PlaybackService.EXTRA_TITLE, track.title)
            putExtra(PlaybackService.EXTRA_ARTIST, track.artist)
        }
        ctx.startForegroundService(intent)
        service?.play(
            streamUrl = track.streamUrl,
            title = track.title,
            artist = track.artist,
        )
        refreshFromPlayer()
    }

    fun togglePlayPause() {
        service?.togglePlayPause()
        refreshFromPlayer()
    }

    override fun onCleared() {
        pollJob?.cancel()
        val ctx = getApplication<Application>()
        ctx.unbindService(connection)
        super.onCleared()
    }
}
