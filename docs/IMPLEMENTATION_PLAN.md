# Wallhaven DMS Plugin — Implementation Plan

Legend: `[ ]` not started · `[~]` in progress · `[x]` done

---

## Phase 1 — Plugin Scaffold & Shell Layer

Establish the file structure and the two bash scripts that all QML components depend on.

| # | Task | Stories | Status |
|---|------|---------|--------|
| 1.1 | Update `plugin.json` (id, name, component/settings paths) | — | [x] |
| 1.2 | Write `set-wallpaper` script — wraps `dms ipc call wallpaper set` | US-19 | [x] |
| 1.3 | Write `fetch-wallpaper` script — search mode, outputs local file path | US-03 | [x] |
| 1.4 | Extend `fetch-wallpaper` for collection mode with pagination probe | US-04, US-06 | [x] |
| 1.5 | `state.json` helpers in `fetch-wallpaper` — read/write history + probe cache | US-06, US-10 | [x] |

**Exit criteria:** Running `fetch-wallpaper` from the terminal downloads an image and prints its path; running `set-wallpaper <path>` changes the desktop background.

---

## Phase 2 — Settings UI

Build `WallhavenSettings.qml` top to bottom. Each group can be developed and tested independently inside the DMS settings panel.

| # | Task | Stories | Status |
|---|------|---------|--------|
| 2.1 | `PluginSettings` skeleton with `pluginId` wired up | — | [x] |
| 2.2 | API key field (password-style `StringSetting`) | US-01 | [x] |
| 2.3 | Source mode dropdown (`search` / `collection`) | US-03, US-04 | [x] |
| 2.4 | Search query field (visible when `sourceMode = "search"`) | US-03 | [x] |
| 2.5 | Sorting dropdown (visible when `sourceMode = "search"`) | US-08 | [x] |
| 2.6 | Collection username field + live collection dropdown fetch | US-04, US-05 | [x] |
| 2.7 | Purity dropdown with API-key guard (disable Sketchy/NSFW when no key) | US-07, US-02 | [x] |
| 2.8 | Refresh interval field | US-09 | [x] |
| 2.9 | History size field | US-10 | [x] |
| 2.10 | Favourites path field | US-18 | [x] |
| 2.11 | Inline warnings for degraded mode (no API key) | US-02 | [x] |

**Exit criteria:** All settings render correctly in the DMS settings panel, values persist across reloads, and degraded-mode warnings appear/disappear based on the API key field.

---

## Phase 3 — Daemon (Background Logic)

`WallhavenDaemon.qml` owns the timer, fetch orchestration, and state mutations. No visible UI — testable by watching the wallpaper change.

| # | Task | Stories | Status |
|---|------|---------|--------|
| 3.1 | `WallhavenDaemon.qml` skeleton — load `pluginData`, expose state properties | — | [x] |
| 3.2 | Startup restore — read `state.json`, call `set-wallpaper` on `Component.onCompleted` | US-19 | [x] |
| 3.3 | First-run bootstrap — trigger immediate fetch when history is empty | US-19 | [x] |
| 3.4 | `fetchNext()` function — calls `fetch-wallpaper`, appends to history, trims oldest, applies wallpaper | US-09, US-14 | [x] |
| 3.5 | Auto-refresh timer — fires `fetchNext()` at `refreshInterval`; disabled when interval = 0 | US-09 | [x] |
| 3.6 | `navigatePrev()` / `navigateNext()` — in-history navigation + `fetchNext()` at boundary | US-14, US-15 | [x] |
| 3.7 | Prefetch — after every wallpaper change, call `fetch-wallpaper` and store result without advancing index | US-17 | [x] |
| 3.8 | Error handling — 401 flag, retry logic, keep-current-on-error | US-20 | [x] |

**Exit criteria:** Wallpaper changes automatically on the configured interval; Prev/Next work via IPC or direct function calls; startup restores last wallpaper; errors are logged and do not crash.

---

## Phase 4 — Widget UI

`WallhavenWidget.qml` — DankBar pill and popout. Depends on Phase 3 state properties being available.

| # | Task | Stories | Status |
|---|------|---------|--------|
| 4.1 | `PluginComponent` skeleton with `horizontalBarPill` and `verticalBarPill` | — | [x] |
| 4.2 | Bar pill — wallpaper icon, 401 warning overlay | US-11 | [x] |
| 4.3 | Popout shell — `DankPopout` with three-section layout | — | [x] |
| 4.4 | Current wallpaper thumbnail — `CachingImage` bound to daemon's current image path | US-12 | [x] |
| 4.5 | Info line — wallpaper ID + source mode label | US-12 | [x] |
| 4.6 | Prev thumbnail — smaller, greyed out at history start | US-13 | [x] |
| 4.7 | Next thumbnail — smaller, shows prefetched image or loading placeholder | US-13, US-17 | [x] |
| 4.8 | Prev button — calls `navigatePrev()`, disabled at index 0 | US-15 | [x] |
| 4.9 | Next button — calls `navigateNext()`, shows loading state during fetch | US-14 | [x] |
| 4.10 | Save button — copies current file to `favouritesPath`, confirmation state, inline error | US-16 | [x] |

**Exit criteria:** Popout opens on pill click; thumbnails update when wallpaper changes; Prev/Next/Save buttons work; all edge-case states (disabled Prev, loading Next, save error) render correctly.

---

## Phase 5 — Integration & Polish

End-to-end validation across all components together.

| # | Task | Stories | Status |
|---|------|---------|--------|
| 5.1 | Wire daemon instance into widget — shared state via singleton or property binding | — | [x] |
| 5.2 | Validate `~` expansion in `favouritesPath` and cache directory paths | US-18 | [x] |
| 5.3 | Smoke-test collection mode end-to-end (probe → random page → download → set) | US-04, US-05, US-06 | [~] |
| 5.4 | Smoke-test search mode end-to-end (query → download → set → prefetch) | US-03 | [~] |
| 5.5 | Smoke-test degraded mode (no API key — SFW search works, collection/NSFW blocked) | US-02 | [~] |
| 5.6 | Verify history trimming — oldest file deleted when `historySize` exceeded | US-10 | [~] |
| 5.7 | Verify startup restore across a simulated DMS restart | US-19 | [~] |
| 5.8 | Simulate 401 / network-down — confirm warning icon and no crash | US-20 | [~] |
| 5.9 | Update `docs/REQUIREMENTS.md` architecture section with final file list | — | [x] |

**Exit criteria:** All user stories pass their acceptance criteria in a live DMS session.

---

## Dependency Graph

```
Phase 1 (scripts + state)
    └─► Phase 2 (settings UI)       — settings read/write wired, no script deps
    └─► Phase 3 (daemon)            — calls Phase 1 scripts
            └─► Phase 4 (widget)   — binds to Phase 3 state
                    └─► Phase 5    — full integration
```

Phase 2 and Phase 3 can be developed in parallel once Phase 1 is complete.

---

## File Checklist

| File | Phase | Status |
|------|-------|--------|
| `plugin.json` | 1 | [~] exists, needs update |
| `set-wallpaper` | 1 | [ ] |
| `fetch-wallpaper` | 1 | [ ] |
| `WallhavenSettings.qml` | 2 | [ ] |
| `WallhavenDaemon.qml` | 3 | [ ] |
| `WallhavenWidget.qml` | 4 | [x] |
