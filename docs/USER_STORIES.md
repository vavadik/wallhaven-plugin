# Wallhaven DMS Plugin — User Stories (V1)

---

## Authentication

### US-01 · API key entry
**As a user**, I want to enter my Wallhaven API key in the plugin settings  
**so that** I can access restricted purity levels and my personal collections.

**Acceptance criteria:**
- A password-style text field labelled "API Key" is present in Settings.
- The key is stored in DMS plugin data and sent as `?apikey=` on every API request when set.
- The field accepts an empty value (no key = degraded mode, see US-02).

---

### US-02 · Degraded mode without API key
**As a user**, I want the plugin to work without an API key  
**so that** I can get started immediately with no account required.

**Acceptance criteria:**
- When no API key is set, search mode works with purity locked to `sfw`.
- The Collection source mode and Sketchy/NSFW purity options are visually disabled with an inline note ("Requires API key").
- No error is thrown; the plugin fetches SFW wallpapers silently.

---

## Source Mode

### US-03 · Search mode
**As a user**, I want to search for wallpapers by keywords or tags  
**so that** I can display wallpapers that match my interests.

**Acceptance criteria:**
- A "Source" dropdown lets me select "Search".
- A text field for the search query appears when Search is selected.
- The query is passed as `q=` to `GET /api/v1/search` with `sorting=random`.
- An empty query returns random wallpapers from the full catalogue.

---

### US-04 · Collection mode
**As a user**, I want to pull wallpapers from one of my Wallhaven collections  
**so that** I only see wallpapers I have already curated.

**Acceptance criteria:**
- A "Source" dropdown option "Collection" is available (disabled without API key — US-02).
- When Collection is selected, username and collection fields appear.
- Wallpapers are fetched from `GET /api/v1/collections/<user>/<id>` using the pagination-based random strategy (see US-05 and US-06).

---

### US-05 · Collection list dropdown
**As a user**, I want to pick my collection from a dropdown populated from my account  
**so that** I don't need to look up collection IDs manually.

**Acceptance criteria:**
- After I type a username and focus out (or press Enter), the plugin calls `GET /api/v1/collections/<username>` and populates a dropdown with collection names.
- Each dropdown item displays the collection label and image count.
- If the fetch fails or no API key is set, the field degrades to a plain text input for the collection ID.
- A loading indicator is shown while the collections are being fetched.

---

### US-06 · Random image from collection via pagination
**As a user**, I want each "next" action in collection mode to pick a genuinely random image  
**so that** I see varied wallpapers and not just the first page repeatedly.

**Acceptance criteria:**
- On first fetch (or after settings change / 1-hour expiry), the plugin probes page 1 to read `last_page` and `per_page` from `meta`.
- A random page number `[1, last_page]` is chosen, then a random item within that page's `data` array.
- The probe result is cached in `state.json` and reused until stale.

---

## Filters

### US-07 · Purity filter
**As a user**, I want to choose the purity level of fetched wallpapers  
**so that** I control whether SFW, Sketchy, or NSFW content appears on my desktop.

**Acceptance criteria:**
- A "Purity" dropdown with options SFW / Sketchy / NSFW is shown in Settings.
- Sketchy and NSFW options are disabled without an API key (US-02).
- The selected purity is passed as `purity=` on every fetch request.

---

### US-08 · Sorting preference (search mode)
**As a user**, I want to choose how search results are sorted  
**so that** I can prefer popular, recent, or random wallpapers.

**Acceptance criteria:**
- A "Sorting" dropdown is shown when source mode is Search, with options: `random`, `date_added`, `relevance`, `views`, `favorites`, `toplist`.
- The selected value is passed as `sorting=` to the search endpoint.
- Default is `random`.

---

## Behaviour

### US-09 · Auto-refresh interval
**As a user**, I want the wallpaper to change automatically on a timer  
**so that** my desktop refreshes without manual interaction.

**Acceptance criteria:**
- A numeric "Refresh Interval (seconds)" field is in Settings. Default: `1800`. Value `0` disables auto-refresh.
- A background timer fires at the configured interval and advances to the next wallpaper (same logic as pressing Next at the end of history).
- Changing the interval in settings takes effect at the next tick without restarting DMS.

---

### US-10 · History buffer size
**As a user**, I want to configure how many past wallpapers are retained locally  
**so that** I can balance disk usage against how far back I can navigate.

**Acceptance criteria:**
- A numeric "History Size" field is in Settings. Default: `10`. Minimum: `2`.
- When the history exceeds the limit, the oldest image file is deleted and its ID removed from `state.json`.

---

## DankBar Widget

### US-11 · Bar pill icon
**As a user**, I want to see a wallpaper icon in the DankBar  
**so that** I know the plugin is active and I can access its controls.

**Acceptance criteria:**
- A single wallpaper icon is displayed in both horizontal and vertical bar layouts.
- Clicking the icon opens the popout (US-12).
- When the plugin has an auth error (401), the icon shows a small warning overlay.

---

### US-12 · Current wallpaper thumbnail in popout
**As a user**, I want to see a thumbnail of the currently active wallpaper when I open the popout  
**so that** I can confirm what is set without looking at the desktop.

**Acceptance criteria:**
- The popout displays a centred, larger thumbnail of the current image.
- The wallpaper ID and source mode are shown beneath the thumbnail (e.g. `#12345678 · collection`).

---

### US-13 · Prev/next thumbnail previews
**As a user**, I want to see thumbnails of the previous and next wallpapers in the popout  
**so that** I can preview before navigating.

**Acceptance criteria:**
- A smaller "previous" thumbnail is shown to the left of the current thumbnail; it is greyed out / hidden when at the start of history.
- A smaller "next" thumbnail is shown to the right; it displays the prefetched image (US-17) or a loading placeholder if the prefetch is still in progress.

---

### US-14 · Next button
**As a user**, I want a Next button in the popout  
**so that** I can advance to the next wallpaper on demand.

**Acceptance criteria:**
- Pressing Next when not at the end of local history advances `currentIndex` and applies that image.
- Pressing Next at the end of history fetches a new image from the API, appends it to history, and applies it.
- The button shows a loading state while a network fetch is in progress.

---

### US-15 · Previous button
**As a user**, I want a Prev button in the popout  
**so that** I can return to a wallpaper I liked.

**Acceptance criteria:**
- Pressing Prev decrements `currentIndex` and applies that image immediately (no network request).
- The button is disabled (greyed out) when `currentIndex` is `0`.

---

### US-16 · Save to favourites
**As a user**, I want to save the current wallpaper to a local folder  
**so that** I can keep wallpapers I want to preserve permanently.

**Acceptance criteria:**
- A Save (♥) button is shown in the popout controls.
- Pressing it copies the current image file to `favouritesPath` (setting from US-18), using the original filename (`<id>.<ext>`).
- If the destination directory does not exist, it is created.
- After a successful save the button shows a brief confirmation state (e.g. filled heart icon) for ~2 seconds.
- If the copy fails (e.g. path not writable), an inline error message is shown in the popout.

---

## Storage & Fetching

### US-17 · Prefetch next image
**As a user**, I want the next image to be downloaded in the background after each wallpaper change  
**so that** navigating to Next is instant without a visible loading delay.

**Acceptance criteria:**
- After every wallpaper change (manual or auto), the plugin immediately begins downloading the next candidate.
- The prefetched file is written to the cache directory but `currentIndex` is not advanced.
- If the prefetch is still in progress when Next is pressed, the UI shows a loading state until it completes.

---

### US-18 · Favourites path configuration
**As a user**, I want to choose where saved favourites are stored  
**so that** I can organise them within my existing file structure.

**Acceptance criteria:**
- A "Favourites Path" text field is shown in Settings. Default: `~/Pictures/Wallhaven`.
- `~` is expanded to `$HOME` at runtime.
- The path is used by the Save action (US-16).

---

### US-19 · Wallpaper restore on startup
**As a user**, I want the plugin to restore the last active wallpaper when DMS starts  
**so that** my wallpaper persists across reboots and session restarts.

**Acceptance criteria:**
- On `Component.onCompleted`, the daemon reads `state.json`, finds the current image path, and calls `set-wallpaper` without fetching a new image.
- If `state.json` is missing or history is empty, an immediate fetch is triggered instead.

---

## Error Handling

### US-20 · API error resilience
**As a user**, I want the plugin to handle network and API errors gracefully  
**so that** my current wallpaper is preserved and the plugin does not crash.

**Acceptance criteria:**
- On network timeout or non-200 response: keep the current wallpaper, log the error, retry on the next timer tick.
- On 401 Unauthorized: show a persistent warning overlay on the bar pill icon; do not keep retrying automatically.
- On image download failure: log and skip; attempt one retry; if it fails again wait for the next interval.
- None of the above errors produce a blank desktop or crash DMS.
