# Wallhaven DMS Plugin — Requirements (V1)

## Overview

A DMS shell plugin that fetches wallpapers from the [Wallhaven API](https://wallhaven.cc/help/api) and sets them as the desktop background. The plugin maintains a local image history for prev/next navigation and displays controls in a DankBar widget.

---

## Architecture

Follows the standard DMS plugin structure (see `dms-wallpaper-shuffler` as reference):

```
wallhaven-plugin/
├── plugin.json
├── WallhavenWidget.qml       # DankBar pill + popout UI
├── WallhavenSettings.qml     # Settings panel
├── WallhavenDaemon.qml       # Background timer and fetch logic
├── fetch-wallpaper           # Bash script: calls Wallhaven API, downloads image
├── set-wallpaper             # Bash script: calls `dms ipc call wallpaper set`
└── docs/
    ├── REQUIREMENTS.md
    ├── USER_STORIES.md
    └── IMPLEMENTATION_PLAN.md
```

---

## 1. Settings

Defined in `WallhavenSettings.qml` via `PluginSettings`. All settings are stored in DMS plugin data and accessible via `pluginData.<key>`.

### 1.1 Authentication

| Setting key | Type   | Default | Description |
|-------------|--------|---------|-------------|
| `apiKey`    | String | `""`    | Wallhaven API key. Optional — without it, only SFW content is accessible and user collections are unavailable. |

### 1.2 Source Mode

One active source mode at a time, selected via a dropdown.

| Setting key  | Type     | Default    | Options                                      |
|--------------|----------|------------|----------------------------------------------|
| `sourceMode` | Dropdown | `"search"` | `search` — keyword/tag query; `collection` — user's Wallhaven collection |

**Search mode fields** (visible when `sourceMode = "search"`):

| Setting key    | Type   | Default | Description |
|----------------|--------|---------|-------------|
| `searchQuery`  | String | `""`    | Keywords or tags (`tag1 tag2` or `+tag1 +tag2` for AND logic per Wallhaven API) |

**Collection mode fields** (visible when `sourceMode = "collection"`; requires API key):

| Setting key      | Type     | Default | Description |
|------------------|----------|---------|-------------|
| `collectionUser` | String   | `""`    | Wallhaven username whose collections to browse |
| `collectionId`   | Dropdown | `""`    | Collection ID, populated by fetching `GET /collections/{username}` after the username is entered. Falls back to manual text input if the fetch fails or no API key is set. |

### 1.3 Filters

| Setting key | Type     | Default  | Options |
|-------------|----------|----------|---------|
| `purity`    | Dropdown | `"sfw"`  | `sfw`, `sketchy`, `nsfw` (nsfw requires API key) |
| `sorting`   | Dropdown | `"random"` | `random`, `date_added`, `relevance`, `views`, `favorites`, `toplist` |

### 1.4 Behaviour

| Setting key       | Type    | Default | Description |
|-------------------|---------|---------|-------------|
| `refreshInterval` | Integer | `1800`  | Seconds between automatic wallpaper changes. Set to `0` to disable auto-refresh. |
| `historySize`     | Integer | `10`    | Maximum number of images kept in the local history buffer. Oldest images are deleted when the limit is exceeded. |

### 1.5 Favourites

| Setting key      | Type   | Default            | Description |
|------------------|--------|--------------------|-------------|
| `favouritesPath` | String | `~/Pictures/Wallhaven` | Directory where saved favourites are copied. Created on first save if it doesn't exist. |

---

## 2. DankBar Widget

Defined in `WallhavenWidget.qml`.

### 2.1 Bar Pill

Displays a single wallpaper icon in both horizontal and vertical bar layouts. No text or thumbnail inline — icon only.

```
󰸉          ← nerd-font wallpaper icon (or system "wallpaper" icon)
```

Clicking the pill opens the popout.

### 2.2 Popout

The popout contains three sections:

#### Thumbnail strip
Three images displayed side by side:
- **Previous** — thumbnail of the previous history entry (greyed out / smaller if at the beginning of history)
- **Current** — larger thumbnail of the active wallpaper
- **Next** — thumbnail of the next prefetched image (greyed out / smaller if not yet available)

The **next image is prefetched** in the background each time a new wallpaper is set, so its thumbnail is ready without delay.

#### Info line
Wallpaper ID and source mode indicator (e.g. `#12345678 · collection`).

#### Controls
Three icon buttons:
- **← Prev** — navigate to the previous image in local history. Disabled when at the oldest stored image.
- **→ Next** — navigate forward. If at the most recent image, fetches a new image from the API.
- **♥ Save** — copies the current image file to `favouritesPath`. Button shows a brief confirmation state (e.g. icon change) after save.

---

## 3. Image Fetching & Local Storage

### 3.1 Temp directory

All downloaded images are stored in a plugin-owned temp directory:

```
~/.local/share/dms/plugins/wallhavenPlugin/cache/
├── <wallhaven-id>.jpg        ← downloaded originals, named by ID
└── state.json                ← current position and history order
```

`state.json` schema:
```json
{
  "history":      ["id1", "id2", "id3"],   // oldest → newest, max historySize entries
  "currentIndex": 2,                       // index into history array
  "prefetchedId": "id4",                   // next candidate (not yet in history)
  "collectionProbe": {                     // cached pagination metadata
    "key": "user/collId:purity",
    "lastPage": 156,
    "fetchedAt": 1714600000
  }
}
```

### 3.2 Navigation logic

| Action | Behaviour |
|--------|-----------|
| **Next** (not at end of history) | Advance `currentIndex` by 1; display that image. |
| **Next** (at end of history) | Fetch one new image from the API; append its ID to history; trim oldest entry if `historySize` exceeded (delete the file too); advance `currentIndex`. |
| **Prev** | Decrement `currentIndex` by 1. Disabled/no-op at index 0. Does not fetch from API. |
| **Auto-refresh** | Same behaviour as **Next** (at end of history). |
| **Prefetch** | After setting a new current image, immediately fetch the next candidate and save it to the cache dir without updating `currentIndex`. |

### 3.3 API fetch strategy

**Search mode** — single request, API handles randomisation:
```
GET /api/v1/search?q=<query>&purity=<purity>&sorting=random&apikey=<key>
```
Pick any item from the returned `data` array (e.g. first). Each call returns a fresh random set.

**Collection mode** — uses pagination to achieve randomisation, since the collection endpoint does not support `sorting=random`:

1. **Probe request** — fetch page 1 to read `last_page` and `per_page` from the response `meta`. Cached in `state.json` per collection key (see below); re-fetched when settings change or after 1 hour.
2. **Random page** — pick `page = random(1, last_page)`.
3. **Fetch that page** — `GET /api/v1/collections/<user>/<id>?page=<page>&purity=<purity>&apikey=<key>`
4. **Random item** — pick `item = random(0, len(data) - 1)` from the returned array (last page may be partial).

`state.json` extended schema to support the probe cache:
```json
{
  "history": ["id1", "id2", "id3"],
  "currentIndex": 2,
  "collectionProbe": {
    "key": "lewdpatriot/935888:sfw",
    "lastPage": 156,
    "perPage": 24,
    "fetchedAt": 1714600000
  }
}
```

Downloaded file: the `path` field in the API response provides the full-resolution image URL. The file is saved as `~/.local/share/dms/plugins/wallhavenPlugin/cache/<id>.<ext>`.

### 3.4 `fetch-wallpaper` script interface

```
fetch-wallpaper <command> [--options]
```

Commands: `next` · `prev` · `restore` · `prefetch` · `info`

Required option: `--cache-dir <path>` (tilde-expanded)  
Common: `--mode <search|collection>`, `--api-key <key>`, `--purity <sfw|sketchy|nsfw>`, `--history-size <n>`  
Search: `--query <string>`, `--sorting <value>`  
Collection: `--user <username>`, `--collection-id <id>`

**Output for `next / prev / restore / info`** — 5 lines consumed by the QML daemon:
```
<current image path>
<previous image path>
<prefetched next path>
<has_prev: 1|0>
<has_next_prefetched: 1|0>
```

**Output for `prefetch`** — single line: downloaded image path.

Exit codes: `0` success · `1` usage error · `2` network/API error · `3` auth error (HTTP 401)

### 3.5 `set-wallpaper` script interface

```
set-wallpaper <image-path>
```
Calls `dms ipc call wallpaper set "<image-path>"`.

---

## 4. Authentication & Degraded Mode

| Condition | Available features |
|-----------|--------------------|
| No API key | Search mode (SFW only), sorting options (except those requiring auth) |
| API key set | All purity levels, collection mode, full sorting options |

If `purity=nsfw` or `purity=sketchy` is selected without an API key, the settings panel shows a warning label and the fetch falls back to `sfw`.

If `sourceMode=collection` is selected without an API key, the plugin displays a warning in the settings and disables the collection fields.

---

## 5. Daemon / Auto-refresh

Defined in `WallhavenDaemon.qml`.

- A `Timer` fires every `refreshInterval` seconds (disabled when `refreshInterval = 0`).
- On trigger: runs the same "Next at end of history" fetch logic.
- On plugin load: restores the last active wallpaper (re-applies it via `set-wallpaper`) without fetching a new one.

---

## 6. Error Handling

| Error | Behaviour |
|-------|-----------|
| API unreachable / timeout | Log error; keep current wallpaper; retry on next timer tick |
| API key invalid (401) | Show persistent warning icon in bar pill; do not crash |
| Image download fails | Skip this image; log; attempt one retry then wait for next interval |
| `favouritesPath` not writable | Show inline error in popout; do not silently fail |
| History empty on startup | Trigger an immediate fetch on first load |

---

## 7. Out of Scope for V1

- NSFW purity toggle in the bar popout (settings-only for now)
- Multiple simultaneous active modes
- Favouriting/starring on Wallhaven via API
- Search by resolution, ratio, or color
- Pagination tracking for non-random sorting (beyond basic duplicate avoidance)
- Multi-monitor support
