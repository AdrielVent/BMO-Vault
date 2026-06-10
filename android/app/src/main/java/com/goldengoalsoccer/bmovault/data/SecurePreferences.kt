package com.goldengoalsoccer.bmovault.data

import android.content.Context
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey

/**
 * BYOK secure storage — user-supplied YouTube API key never lives in build config.
 */
class SecurePreferences(context: Context) {

    private val masterKey = MasterKey.Builder(context)
        .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
        .build()

    private val prefs = EncryptedSharedPreferences.create(
        context,
        PREFS_FILE,
        masterKey,
        EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
        EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
    )

    fun getYouTubeApiKey(): String? =
        prefs.getString(KEY_YOUTUBE_API, null)?.trim()?.takeIf { it.isNotEmpty() }

    fun setYouTubeApiKey(key: String) {
        prefs.edit().putString(KEY_YOUTUBE_API, key.trim()).apply()
    }

    fun clearYouTubeApiKey() {
        prefs.edit().remove(KEY_YOUTUBE_API).apply()
    }

    fun getThemeMode(): String? = prefs.getString(KEY_THEME_MODE, null)

    fun setThemeMode(mode: String) {
        prefs.edit().putString(KEY_THEME_MODE, mode).apply()
    }

    companion object {
        private const val PREFS_FILE = "bmo_vault_secure"
        const val KEY_YOUTUBE_API = "YOUTUBE_API_KEY"
        const val KEY_THEME_MODE = "theme_mode"
    }
}
