package com.goldengoalsoccer.bmovault.playback

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Binder
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import com.goldengoalsoccer.bmovault.MainActivity
import com.goldengoalsoccer.bmovault.R

/**
 * Media3 / ExoPlayer foreground service for background audio playback.
 */
class PlaybackService : Service() {

    private var exoPlayer: ExoPlayer? = null

    inner class PlaybackBinder : Binder() {
        val service: PlaybackService get() = this@PlaybackService
    }

    private val binder = PlaybackBinder()

    val player: Player
        get() = exoPlayer ?: error("Player not initialized")

    override fun onCreate() {
        super.onCreate()
        ensureChannel()
        exoPlayer = ExoPlayer.Builder(this).build()
    }

    override fun onBind(intent: Intent?): IBinder = binder

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_PLAY -> {
                play(
                    streamUrl = intent.getStringExtra(EXTRA_STREAM_URL).orEmpty(),
                    title = intent.getStringExtra(EXTRA_TITLE).orEmpty(),
                    artist = intent.getStringExtra(EXTRA_ARTIST).orEmpty(),
                )
            }
            ACTION_TOGGLE -> togglePlayPause()
        }
        startForeground(NOTIFICATION_ID, buildNotification())
        return START_STICKY
    }

    fun play(streamUrl: String, title: String, artist: String) {
        val player = exoPlayer ?: return
        val item = MediaItem.Builder()
            .setUri(streamUrl)
            .setMediaMetadata(
                androidx.media3.common.MediaMetadata.Builder()
                    .setTitle(title)
                    .setArtist(artist)
                    .build(),
            )
            .build()
        player.setMediaItem(item)
        player.prepare()
        player.play()
        startForeground(NOTIFICATION_ID, buildNotification())
    }

    fun togglePlayPause() {
        val player = exoPlayer ?: return
        if (player.isPlaying) player.pause() else player.play()
    }

    override fun onDestroy() {
        exoPlayer?.release()
        exoPlayer = null
        super.onDestroy()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        val channel = NotificationChannel(
            CHANNEL_ID,
            getString(R.string.playback_channel_name),
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = getString(R.string.playback_channel_description)
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildNotification(): Notification {
        val launchIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val title = exoPlayer?.mediaMetadata?.title?.toString() ?: getString(R.string.app_name)
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(exoPlayer?.mediaMetadata?.artist)
            .setSmallIcon(R.drawable.ic_launcher_foreground)
            .setContentIntent(launchIntent)
            .setOngoing(exoPlayer?.isPlaying == true)
            .build()
    }

    companion object {
        const val ACTION_PLAY = "com.goldengoalsoccer.bmovault.PLAY"
        const val ACTION_TOGGLE = "com.goldengoalsoccer.bmovault.TOGGLE"
        const val EXTRA_STREAM_URL = "stream_url"
        const val EXTRA_TITLE = "title"
        const val EXTRA_ARTIST = "artist"
        private const val CHANNEL_ID = "bmo_playback"
        private const val NOTIFICATION_ID = 42
    }
}
