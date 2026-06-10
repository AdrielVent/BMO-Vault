package com.goldengoalsoccer.bmovault.data.youtube

data class YouTubeSearchResult(
    val videoId: String,
    val title: String,
    val channelTitle: String,
    val thumbnailUrl: String?,
)

data class YouTubeStreamInfo(
    val videoId: String,
    val title: String,
    val streamUrl: String,
)
