import http from "node:http";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const rootDir = path.dirname(fileURLToPath(import.meta.url));
const host = process.env.HOST || "127.0.0.1";
const port = Number(process.env.PORT || 8787);
const youtubeApiKey = process.env.YOUTUBE_API_KEY || "";
const searchEndpoint = "https://www.googleapis.com/youtube/v3/search";
const requestTimeoutMS = 10_000;

const mimeTypes = new Map([
  [".html", "text/html; charset=utf-8"],
  [".css", "text/css; charset=utf-8"],
  [".js", "text/javascript; charset=utf-8"],
  [".json", "application/json; charset=utf-8"]
]);

const perMinuteRequests = new Map();

const server = http.createServer(async (request, response) => {
  try {
    const requestURL = new URL(request.url || "/", `http://${request.headers.host || `${host}:${port}`}`);
    applySecurityHeaders(response);

    if (requestURL.pathname === "/api/config") {
      sendJSON(response, {
        hasApiKey: Boolean(youtubeApiKey),
        playerHost: "https://www.youtube-nocookie.com",
        apiProvider: "Official YouTube Data API"
      });
      return;
    }

    if (requestURL.pathname === "/api/search") {
      await handleSearch(request, response, requestURL);
      return;
    }

    await serveStatic(response, requestURL.pathname);
  } catch (error) {
    sendJSON(response, { error: "Unexpected server error." }, 500);
  }
});

server.listen(port, host, () => {
  console.log(`Educational video client ready at http://${host}:${port}`);
});

async function handleSearch(request, response, requestURL) {
  if (request.method !== "GET") {
    sendJSON(response, { error: "Search only accepts GET requests." }, 405);
    return;
  }

  if (!youtubeApiKey) {
    sendJSON(response, { error: "Set YOUTUBE_API_KEY to use official search." }, 503);
    return;
  }

  if (!isAllowedBySimpleLimit(request.socket.remoteAddress || "local")) {
    sendJSON(response, { error: "Please slow down and try again shortly." }, 429);
    return;
  }

  const query = (requestURL.searchParams.get("q") || "").trim();
  const pageToken = (requestURL.searchParams.get("pageToken") || "").trim();
  const maxResults = clamp(Number(requestURL.searchParams.get("maxResults") || 8), 1, 25);

  if (query.length < 2 || query.length > 120) {
    sendJSON(response, { error: "Search text must be 2 to 120 characters." }, 400);
    return;
  }

  if (!/^[A-Za-z0-9_-]{0,256}$/.test(pageToken)) {
    sendJSON(response, { error: "Invalid page token." }, 400);
    return;
  }

  const apiURL = new URL(searchEndpoint);
  apiURL.searchParams.set("part", "snippet");
  apiURL.searchParams.set("type", "video");
  apiURL.searchParams.set("videoEmbeddable", "true");
  apiURL.searchParams.set("safeSearch", "strict");
  apiURL.searchParams.set("order", "relevance");
  apiURL.searchParams.set("relevanceLanguage", "en");
  apiURL.searchParams.set("regionCode", "US");
  apiURL.searchParams.set("maxResults", String(maxResults));
  apiURL.searchParams.set("q", query);
  apiURL.searchParams.set("key", youtubeApiKey);
  apiURL.searchParams.set(
    "fields",
    "nextPageToken,prevPageToken,pageInfo(totalResults,resultsPerPage),items(id/videoId,snippet(title,channelTitle,description,publishedAt,thumbnails/default/url,thumbnails/medium/url,thumbnails/high/url))"
  );

  if (pageToken) {
    apiURL.searchParams.set("pageToken", pageToken);
  }

  let apiResponse;
  let payload;

  try {
    apiResponse = await fetch(apiURL, {
      headers: { Accept: "application/json" },
      signal: AbortSignal.timeout(requestTimeoutMS)
    });
    payload = await apiResponse.json();
  } catch {
    sendJSON(response, { error: "Official API search timed out. Try again." }, 504);
    return;
  }

  if (!apiResponse.ok) {
    sendJSON(response, { error: payload?.error?.message || "Official API search failed." }, apiResponse.status);
    return;
  }

  sendJSON(response, {
    nextPageToken: payload.nextPageToken || "",
    prevPageToken: payload.prevPageToken || "",
    pageInfo: payload.pageInfo || {},
    items: Array.isArray(payload.items) ? payload.items.map(sanitizeVideo).filter(Boolean) : []
  });
}

function sanitizeVideo(item) {
  const videoId = item?.id?.videoId;
  const snippet = item?.snippet;

  if (!/^[A-Za-z0-9_-]{11}$/.test(videoId || "") || !snippet) {
    return null;
  }

  return {
    videoId,
    title: String(snippet.title || "Untitled"),
    channelTitle: String(snippet.channelTitle || "Unknown channel"),
    description: String(snippet.description || ""),
    publishedAt: String(snippet.publishedAt || ""),
    thumbnailUrl: safeThumbnailURL(snippet.thumbnails)
  };
}

function safeThumbnailURL(thumbnails) {
  const candidate =
    thumbnails?.medium?.url ||
    thumbnails?.default?.url ||
    thumbnails?.high?.url ||
    "";

  try {
    const url = new URL(candidate);
    return url.protocol === "https:" && url.hostname.endsWith("ytimg.com") ? url.href : "";
  } catch {
    return "";
  }
}

async function serveStatic(response, pathname) {
  const safePath = pathname === "/" ? "/index.html" : pathname;
  const resolved = path.normalize(path.join(rootDir, safePath));

  if (!resolved.startsWith(rootDir)) {
    sendText(response, "Not found", 404);
    return;
  }

  const extension = path.extname(resolved).toLowerCase();
  const contentType = mimeTypes.get(extension);

  if (!contentType) {
    sendText(response, "Not found", 404);
    return;
  }

  try {
    const file = await readFile(resolved);
    response.writeHead(200, { "Content-Type": contentType });
    response.end(file);
  } catch {
    sendText(response, "Not found", 404);
  }
}

function applySecurityHeaders(response) {
  response.setHeader(
    "Content-Security-Policy",
    [
      "default-src 'self'",
      "script-src 'self'",
      "style-src 'self'",
      "img-src 'self' https://i.ytimg.com data:",
      "connect-src 'self'",
      "frame-src https://www.youtube-nocookie.com",
      "base-uri 'none'",
      "form-action 'self'",
      "object-src 'none'"
    ].join("; ")
  );
  response.setHeader("X-Content-Type-Options", "nosniff");
  response.setHeader("Referrer-Policy", "strict-origin-when-cross-origin");
  response.setHeader("Cache-Control", "no-store");
  response.setHeader("Permissions-Policy", "camera=(), microphone=(), geolocation=()");
}

function sendJSON(response, payload, status = 200) {
  response.writeHead(status, { "Content-Type": "application/json; charset=utf-8" });
  response.end(JSON.stringify(payload));
}

function sendText(response, text, status = 200) {
  response.writeHead(status, { "Content-Type": "text/plain; charset=utf-8" });
  response.end(text);
}

function clamp(value, minimum, maximum) {
  if (!Number.isFinite(value)) {
    return minimum;
  }
  return Math.max(minimum, Math.min(maximum, value));
}

function isAllowedBySimpleLimit(key) {
  const now = Date.now();
  const bucket = perMinuteRequests.get(key) || [];
  const recent = bucket.filter((timestamp) => now - timestamp < 60_000);
  recent.push(now);
  perMinuteRequests.set(key, recent);
  return recent.length <= 60;
}
