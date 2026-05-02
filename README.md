# Wallhaven

A plugin for **[Dank Material Shell](https://github.com/AvengeMedia/DankMaterialShell)** (DMS) that pulls wallpapers from [Wallhaven](https://wallhaven.cc/) and applies them as your desktop background. It adds a bar widget with prev/next navigation, thumbnail previews, optional auto-refresh, and saves favourites to a folder you choose.

## Features

- **Search mode** — Keyword/tag queries with Wallhaven sorting (random, newest, views, favourites, top rated, relevance). Leave the query empty for random picks from the catalogue.
- **Collection mode** — Browse a user’s Wallhaven collections (requires an API key). Choose random picks or walk the collection in API order.
- **Content filters** — SFW / Sketchy / NSFW purity levels (Sketchy and NSFW need an API key per Wallhaven’s rules).
- **History** — Local ring buffer of recent images so you can go **Previous** / **Next** without re-downloading; configurable history size.
- **Prefetch** — The next candidate can be fetched in the background for smoother “Next”.
- **Auto-refresh** — Optional timer to advance wallpapers on an interval (default 30 minutes; set to `0` to disable).
- **Favourites** — Copy the current wallpaper to a configurable directory (default `~/Pictures/Wallhaven`).
- **Desktop integration** — Wallpapers are applied via `dms ipc call wallpaper set` (see `set-wallpaper`).

Shell scripts **`fetch-wallpaper`** and **`set-wallpaper`** implement API access, caching under `~/.local/share/dms/plugins/wallhavenPlugin/cache`, and IPC to DMS.

## Requirements

- **Dank Material Shell** running with plugin support enabled.
- **Bash**, **`curl`**, and **`jq`** on `PATH` (used by `fetch-wallpaper` and settings helpers).
- Optional: a **[Wallhaven API key](https://wallhaven.cc/settings/account)** for collections, non-SFW purity, and higher rate limits.

## Installation

1. Create the plugins directory if it does not exist:

   ```bash
   mkdir -p ~/.config/DankMaterialShell/plugins/
   ```

2. Clone this repository into that folder:

   ```bash
   cd ~/.config/DankMaterialShell/plugins/
   git clone https://github.com/vavadik/wallhaven-plugin.git
   ```

3. Restart or reload DMS so it discovers the new plugin, then enable **Wallhaven** in the shell’s plugin settings and add the widget to your bar if prompted.

The plugin loads from `plugin.json` at:

`~/.config/DankMaterialShell/plugins/wallhaven-plugin/`

Ensure `fetch-wallpaper` and `set-wallpaper` stay executable (`chmod +x` if your clone strips execute bits).

## Configuration

Open the plugin’s settings panel in DMS to configure:

| Area | Notes |
|------|--------|
| **Authentication** | Paste your Wallhaven API key; without it, search is SFW-only and collection mode is unavailable. |
| **Source** | **Search** (query + sorting) or **Collection** (username, pick a collection from the list). |
| **Filters** | Purity toggles; sorting chips apply to search mode. |
| **Behaviour** | `refreshInterval` (seconds, `0` = off), `historySize` (cached wallpapers for navigation). |
| **Favourites** | `favouritesPath` for saved copies. |

State and downloaded images live under `~/.local/share/dms/plugins/wallhavenPlugin/cache` (see `WallhavenDaemon.qml`).

## Repository

Upstream: [github.com/vavadik/wallhaven-plugin](https://github.com/vavadik/wallhaven-plugin)

Wallhaven API documentation: [wallhaven.cc/help/api](https://wallhaven.cc/help/api)
