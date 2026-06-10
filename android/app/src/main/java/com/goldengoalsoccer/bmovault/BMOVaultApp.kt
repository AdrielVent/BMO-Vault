package com.goldengoalsoccer.bmovault

import android.app.Application
import com.goldengoalsoccer.bmovault.data.SecurePreferences
import com.goldengoalsoccer.bmovault.data.youtube.YouTubeApiClient

class BMOVaultApp : Application() {

    lateinit var securePreferences: SecurePreferences
        private set

    lateinit var youTubeApiClient: YouTubeApiClient
        private set

  override fun onCreate() {
    super.onCreate()
    instance = this
    securePreferences = SecurePreferences(this)
    youTubeApiClient = YouTubeApiClient()
  }

  companion object {
    lateinit var instance: BMOVaultApp
      private set
  }
}
