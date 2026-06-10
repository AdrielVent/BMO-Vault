package com.goldengoalsoccer.bmovault.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.goldengoalsoccer.bmovault.navigation.BMOTab
import com.goldengoalsoccer.bmovault.playback.PlaybackViewModel
import com.goldengoalsoccer.bmovault.ui.components.BMOBackground
import com.goldengoalsoccer.bmovault.ui.components.BMOCommandDock
import com.goldengoalsoccer.bmovault.ui.screens.ApiKeyGateScreen
import com.goldengoalsoccer.bmovault.ui.screens.CartridgesScreen
import com.goldengoalsoccer.bmovault.ui.screens.LibraryScreen
import com.goldengoalsoccer.bmovault.ui.screens.SettingsScreen
import com.goldengoalsoccer.bmovault.ui.theme.BMOVaultTheme
import com.goldengoalsoccer.bmovault.viewmodel.LibraryViewModel
import com.goldengoalsoccer.bmovault.viewmodel.SettingsViewModel
import com.goldengoalsoccer.bmovault.viewmodel.YouTubeViewModel

@Composable
fun BMOVaultRoot(
    settingsViewModel: SettingsViewModel = viewModel(),
    youtubeViewModel: YouTubeViewModel = viewModel(),
    libraryViewModel: LibraryViewModel = viewModel(),
    playbackViewModel: PlaybackViewModel = viewModel(),
) {
    val settings by settingsViewModel.state.collectAsState()
    val youtube by youtubeViewModel.state.collectAsState()
    val library by libraryViewModel.state.collectAsState()
    val playback by playbackViewModel.state.collectAsState()

    var selectedTab by rememberSaveable { mutableStateOf(BMOTab.Library) }
  val dockClearance = 96.dp

    BMOVaultTheme(mode = settings.themeMode) {
        BMOBackground(themeMode = settings.themeMode) {
            Box(Modifier.fillMaxSize()) {
                when {
                    !settings.hasApiKey && selectedTab != BMOTab.Settings -> {
                        ApiKeyGateScreen(
                            apiKeyDraft = settings.apiKeyDraft,
                            onApiKeyChange = settingsViewModel::updateApiKeyDraft,
                            onSave = {
                                settingsViewModel.saveApiKey()
                                youtubeViewModel.refreshApiKeyStatus()
                            },
                            onOpenSettings = { selectedTab = BMOTab.Settings },
                        )
                    }
                    selectedTab == BMOTab.Library -> {
                        LibraryScreen(
                            youtubeState = youtube,
                            libraryState = library,
                            onQueryChange = youtubeViewModel::updateQuery,
                            onSearch = youtubeViewModel::search,
                            onPlayTrack = playbackViewModel::play,
                            onPlayYouTube = { result ->
                                libraryViewModel.playYouTubeResult(result) { track ->
                                    playbackViewModel.play(track)
                                }
                            },
                            contentPadding = androidx.compose.foundation.layout.PaddingValues(
                                bottom = dockClearance,
                            ),
                        )
                    }
                    selectedTab == BMOTab.Cartridges -> {
                        CartridgesScreen(
                            contentPadding = androidx.compose.foundation.layout.PaddingValues(
                                bottom = dockClearance,
                            ),
                        )
                    }
                    selectedTab == BMOTab.Settings -> {
                        SettingsScreen(
                            state = settings,
                            onThemeSelected = settingsViewModel::setThemeMode,
                            onApiKeyChange = settingsViewModel::updateApiKeyDraft,
                            onSaveApiKey = {
                                settingsViewModel.saveApiKey()
                                youtubeViewModel.refreshApiKeyStatus()
                            },
                            onClearApiKey = {
                                settingsViewModel.clearApiKey()
                                youtubeViewModel.refreshApiKeyStatus()
                            },
                            contentPadding = androidx.compose.foundation.layout.PaddingValues(
                                bottom = dockClearance,
                            ),
                        )
                    }
                }

                BMOCommandDock(
                    selectedTab = selectedTab,
                    playbackState = playback,
                    onTabSelected = { selectedTab = it },
                    modifier = Modifier.align(Alignment.BottomCenter),
                )
            }
        }
    }
}
