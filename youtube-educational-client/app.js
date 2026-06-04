const YOUTUBE_NOCOOKIE_ORIGIN = "https://www.youtube-nocookie.com";
const VIDEO_ID_PATTERN = /^[A-Za-z0-9_-]{11}$/;

const state = {
  query: "",
  nextPageToken: "",
  prevPageToken: "",
  currentVideo: null
};

const elements = {
  playerFrame: document.querySelector("#playerFrame"),
  nowTitle: document.querySelector("#nowTitle"),
  nowChannel: document.querySelector("#nowChannel"),
  searchForm: document.querySelector("#searchForm"),
  queryInput: document.querySelector("#queryInput"),
  maxResults: document.querySelector("#maxResults"),
  directForm: document.querySelector("#directForm"),
  directInput: document.querySelector("#directInput"),
  status: document.querySelector("#status"),
  results: document.querySelector("#results"),
  prevPage: document.querySelector("#prevPage"),
  nextPage: document.querySelector("#nextPage"),
  openOnYouTube: document.querySelector("#openOnYouTube"),
  copyLink: document.querySelector("#copyLink"),
  playerPlaceholder: document.querySelector("#playerPlaceholder")
};

boot();

async function boot() {
  await loadConfig();

  elements.searchForm.addEventListener("submit", (event) => {
    event.preventDefault();
    state.query = elements.queryInput.value.trim();
    searchVideos();
  });

  elements.directForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const videoId = parseVideoId(elements.directInput.value.trim());

    if (!videoId) {
      setStatus("Paste a valid YouTube URL or 11-character video ID.");
      return;
    }

    loadEmbed({ videoId, title: "Direct video", channelTitle: "Official embedded player" });
  });

  elements.prevPage.addEventListener("click", () => searchVideos(state.prevPageToken));
  elements.nextPage.addEventListener("click", () => searchVideos(state.nextPageToken));
  elements.copyLink.addEventListener("click", copyCurrentVideoLink);
  updatePlayerActions();
}

async function loadConfig() {
  try {
    const response = await fetch("/api/config");
    const config = await response.json();

    if (!config.hasApiKey) {
      setStatus("Set YOUTUBE_API_KEY before using search. Direct video links still work.");
    }
  } catch {
    setStatus("Local server config could not be loaded.");
  }
}

async function searchVideos(pageToken = "") {
  if (!state.query) {
    setStatus("Type a search first.");
    return;
  }

  setLoading(true);
  setStatus("Searching official API...");
  elements.results.replaceChildren();

  const params = new URLSearchParams({
    q: state.query,
    maxResults: elements.maxResults.value
  });

  if (pageToken) {
    params.set("pageToken", pageToken);
  }

  try {
    const response = await fetch(`/api/search?${params.toString()}`);
    const payload = await response.json();

    if (!response.ok) {
      setStatus(payload.error || "Search failed.");
      setLoading(false);
      return;
    }

    state.nextPageToken = payload.nextPageToken || "";
    state.prevPageToken = payload.prevPageToken || "";
    renderResults(payload.items || []);
    updatePager();
    setStatus((payload.items || []).length ? "Results loaded." : "No embeddable videos found.");
  } catch {
    setStatus("Search could not reach the local server.");
  } finally {
    setLoading(false);
  }
}

function renderResults(items) {
  const fragment = document.createDocumentFragment();

  for (const item of items) {
    const card = document.createElement("button");
    card.className = "card";
    card.type = "button";
    card.addEventListener("click", () => loadEmbed(item));

    if (item.thumbnailUrl) {
      const image = document.createElement("img");
      image.src = item.thumbnailUrl;
      image.alt = "";
      image.loading = "lazy";
      card.append(image);
    }

    const content = document.createElement("div");
    content.className = "card-content";

    const title = document.createElement("h3");
    title.textContent = decodeEntities(item.title);

    const channel = document.createElement("p");
    channel.textContent = item.channelTitle;

    content.append(title, channel);
    card.append(content);
    fragment.append(card);
  }

  if (!items.length) {
    const empty = document.createElement("p");
    empty.className = "empty";
    empty.textContent = "No results yet. Try a school topic, channel name, or lesson keyword.";
    fragment.append(empty);
  }

  elements.results.replaceChildren(fragment);
}

function loadEmbed(video) {
  if (!VIDEO_ID_PATTERN.test(video.videoId)) {
    setStatus("Invalid video ID.");
    return;
  }

  const src = new URL(`/embed/${video.videoId}`, YOUTUBE_NOCOOKIE_ORIGIN);
  src.searchParams.set("rel", "0");
  src.searchParams.set("modestbranding", "1");
  src.searchParams.set("playsinline", "1");
  src.searchParams.set("enablejsapi", "1");
  src.searchParams.set("origin", window.location.origin);

  state.currentVideo = {
    videoId: video.videoId,
    title: decodeEntities(video.title || "YouTube video"),
    channelTitle: video.channelTitle || "Official embedded player"
  };

  elements.playerFrame.src = src.href;
  elements.playerPlaceholder.hidden = true;
  elements.nowTitle.textContent = state.currentVideo.title;
  elements.nowChannel.textContent = state.currentVideo.channelTitle;
  updatePlayerActions();
  setStatus("Playing through the privacy-enhanced embedded player.");
}

function parseVideoId(value) {
  if (VIDEO_ID_PATTERN.test(value)) {
    return value;
  }

  try {
    const url = new URL(value);

    if (url.hostname.includes("youtu.be")) {
      const candidate = url.pathname.split("/").filter(Boolean)[0] || "";
      return VIDEO_ID_PATTERN.test(candidate) ? candidate : null;
    }

    if (url.hostname.includes("youtube.com")) {
      const fromWatch = url.searchParams.get("v") || "";
      if (VIDEO_ID_PATTERN.test(fromWatch)) {
        return fromWatch;
      }

      const parts = url.pathname.split("/").filter(Boolean);
      const embedIndex = parts.indexOf("embed");
      const candidate = embedIndex >= 0 ? parts[embedIndex + 1] : "";
      return VIDEO_ID_PATTERN.test(candidate) ? candidate : null;
    }
  } catch {
    return null;
  }

  return null;
}

function updatePager() {
  elements.prevPage.disabled = !state.prevPageToken;
  elements.nextPage.disabled = !state.nextPageToken;
}

function setStatus(message) {
  elements.status.textContent = message;
}

function setLoading(isLoading) {
  elements.searchForm.querySelector("button").disabled = isLoading;
  elements.status.classList.toggle("loading", isLoading);
}

function updatePlayerActions() {
  const videoURL = state.currentVideo ? makeWatchURL(state.currentVideo.videoId) : null;

  if (!videoURL) {
    elements.openOnYouTube.href = "#";
    elements.openOnYouTube.setAttribute("aria-disabled", "true");
    elements.openOnYouTube.classList.add("muted");
    elements.copyLink.disabled = true;
    return;
  }

  elements.openOnYouTube.href = videoURL;
  elements.openOnYouTube.setAttribute("aria-disabled", "false");
  elements.openOnYouTube.classList.remove("muted");
  elements.copyLink.disabled = false;
}

async function copyCurrentVideoLink() {
  if (!state.currentVideo) {
    return;
  }

  try {
    await navigator.clipboard.writeText(makeWatchURL(state.currentVideo.videoId));
    setStatus("Official YouTube link copied.");
  } catch {
    setStatus("Copy failed. Use Open on YouTube instead.");
  }
}

function makeWatchURL(videoId) {
  return `https://www.youtube.com/watch?v=${videoId}`;
}

function decodeEntities(value) {
  const textarea = document.createElement("textarea");
  textarea.innerHTML = value;
  return textarea.value;
}
