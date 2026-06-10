package com.goldengoalsoccer.bmovault.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.goldengoalsoccer.bmovault.data.youtube.YouTubeSearchResult
import com.goldengoalsoccer.bmovault.playback.TrackItem
import com.goldengoalsoccer.bmovault.ui.components.BMOCard
import com.goldengoalsoccer.bmovault.ui.theme.LocalBMOTheme
import com.goldengoalsoccer.bmovault.viewmodel.LibraryUiState
import com.goldengoalsoccer.bmovault.viewmodel.YouTubeUiState

@Composable
fun LibraryScreen(
    youtubeState: YouTubeUiState,
    libraryState: LibraryUiState,
    onQueryChange: (String) -> Unit,
    onSearch: () -> Unit,
    onPlayTrack: (TrackItem) -> Unit,
    onPlayYouTube: (YouTubeSearchResult) -> Unit,
    contentPadding: PaddingValues,
    modifier: Modifier = Modifier,
) {
    val tokens = LocalBMOTheme.current

    LazyColumn(
        modifier = modifier.fillMaxSize(),
        contentPadding = contentPadding,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
            Text(
                text = "Library",
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
                modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp),
            )
        }

        item {
            BMOCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp),
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(
                        text = "Search YouTube",
                        style = MaterialTheme.typography.titleMedium,
                        color = tokens.textPrimary,
                    )
                    OutlinedTextField(
                        value = youtubeState.query,
                        onValueChange = onQueryChange,
                        modifier = Modifier.fillMaxWidth(),
                        label = { Text("Query") },
                        singleLine = true,
                    )
                    Button(
                        onClick = onSearch,
                        enabled = !youtubeState.isLoading && youtubeState.query.isNotBlank(),
                    ) {
                        Text(if (youtubeState.isLoading) "Searching…" else "Search")
                    }
                    youtubeState.error?.let {
                        Text(text = it, color = MaterialTheme.colorScheme.error)
                    }
                    if (youtubeState.isLoading) {
                        CircularProgressIndicator()
                    }
                }
            }
        }

        items(youtubeState.results) { result ->
            BMOCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .clickable { onPlayYouTube(result) },
            ) {
                Column {
                    Text(result.title, color = tokens.textPrimary, fontWeight = FontWeight.SemiBold)
                    Text(result.channelTitle, color = tokens.textSecondary)
                    if (libraryState.resolvingId == result.videoId) {
                        CircularProgressIndicator(modifier = Modifier.padding(top = 8.dp))
                    }
                }
            }
        }

        libraryState.resolveError?.let { err ->
            item {
                Text(
                    text = err,
                    color = MaterialTheme.colorScheme.error,
                    modifier = Modifier.padding(horizontal = 20.dp),
                )
            }
        }

        item {
            Text(
                text = "Offline Shelf",
                style = MaterialTheme.typography.titleLarge,
                color = tokens.textPrimary,
                modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp),
            )
        }

        items(libraryState.offlineTracks) { track ->
            BMOCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .clickable { onPlayTrack(track) },
            ) {
                Column {
                    Text(track.title, color = tokens.textPrimary, fontWeight = FontWeight.SemiBold)
                    Text(track.artist, color = tokens.textSecondary)
                }
            }
        }
    }
}
