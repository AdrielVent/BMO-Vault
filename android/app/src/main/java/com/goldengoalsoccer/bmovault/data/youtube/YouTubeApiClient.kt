package com.goldengoalsoccer.bmovault.data.youtube

import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.net.URLEncoder
import java.nio.charset.StandardCharsets

/**
 * Fetches YouTube Data API v3 search results using the runtime BYOK key.
 */
class YouTubeApiClient(
    private val httpClient: OkHttpClient = OkHttpClient(),
) {
    fun search(apiKey: String, query: String, maxResults: Int = 12): Result<List<YouTubeSearchResult>> {
        if (apiKey.isBlank()) {
            return Result.failure(MissingApiKeyException())
        }
        val encoded = URLEncoder.encode(query, StandardCharsets.UTF_8.toString())
        val url = "https://www.googleapis.com/youtube/v3/search" +
            "?part=snippet&type=video&maxResults=$maxResults&q=$encoded&key=$apiKey"

        return runCatching {
            val request = Request.Builder().url(url).get().build()
            val response = httpClient.newCall(request).execute()
            val body = response.body?.string().orEmpty()
            if (!response.isSuccessful) {
                throw YouTubeApiException("YouTube API ${response.code}: $body")
            }
            val json = JSONObject(body)
            val items = json.optJSONArray("items") ?: return@runCatching emptyList()
            buildList {
                for (i in 0 until items.length()) {
                    val item = items.getJSONObject(i)
                    val id = item.optJSONObject("id")?.optString("videoId") ?: continue
                    val snippet = item.optJSONObject("snippet") ?: continue
                    val thumbs = snippet.optJSONObject("thumbnails")
                    val thumbUrl = thumbs?.optJSONObject("medium")?.optString("url")
                        ?: thumbs?.optJSONObject("default")?.optString("url")
                    add(
                        YouTubeSearchResult(
                            videoId = id,
                            title = snippet.optString("title"),
                            channelTitle = snippet.optString("channelTitle"),
                            thumbnailUrl = thumbUrl,
                        ),
                    )
                }
            }
        }
    }

    /**
     * Resolves a playable stream URL via a public Invidious-compatible instance.
     */
    fun resolveStreamUrl(videoId: String): Result<YouTubeStreamInfo> = runCatching {
        val url = "https://vid.puffyan.us/api/v1/videos/$videoId"
        val request = Request.Builder().url(url).get().build()
        val response = httpClient.newCall(request).execute()
        val body = response.body?.string().orEmpty()
        if (!response.isSuccessful) {
            throw YouTubeApiException("Stream resolver ${response.code}")
        }
        val json = JSONObject(body)
        val title = json.optString("title", videoId)
        val adaptive = json.optJSONArray("adaptiveFormats")
        val progressive = json.optJSONArray("formatStreams")
        val streamUrl = findAudioUrl(adaptive) ?: findAudioUrl(progressive)
            ?: throw YouTubeApiException("No playable stream found")
        YouTubeStreamInfo(videoId = videoId, title = title, streamUrl = streamUrl)
    }

    private fun findAudioUrl(array: org.json.JSONArray?): String? {
        if (array == null) return null
        for (i in 0 until array.length()) {
            val format = array.getJSONObject(i)
            val type = format.optString("type")
            val url = format.optString("url")
            if (url.isNotBlank() && type.contains("audio", ignoreCase = true)) {
                return url
            }
        }
        for (i in 0 until array.length()) {
            val url = array.getJSONObject(i).optString("url")
            if (url.isNotBlank()) return url
        }
        return null
    }
}

class MissingApiKeyException : Exception("YouTube API key not configured")
class YouTubeApiException(message: String) : Exception(message)
