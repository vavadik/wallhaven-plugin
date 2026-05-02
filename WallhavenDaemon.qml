import QtQuick
import Quickshell
import Quickshell.Io

// Logic-only container instantiated from WallhavenWidget.
// Owns all Process / Timer objects; exposes state properties the widget binds to.
Item {
    id: root
    visible: false

    // Provided by the parent widget
    required property var pluginData

    // ── public state (widget binds to these) ─────────────────────────────────
    property string currentPath: ""   // currently active wallpaper
    property string prevPath:    ""   // previous history entry (thumbnail)
    property string nextPath:    ""   // prefetched next entry (thumbnail)
    property bool   hasPrev:     false
    property bool   hasNext:     false
    property bool   isFetching:  false
    property bool   authError:   false

    // ── public API ────────────────────────────────────────────────────────────
    function navigateNext() {
        if (mainProcess.running) return
        root._doPrefetch = true
        root.isFetching  = true
        mainProcess.command = _buildArgs("next")
        mainProcess.running = true
    }

    function navigatePrev() {
        if (mainProcess.running) return
        root._doPrefetch = false
        root.isFetching  = true
        mainProcess.command = _buildArgs("prev")
        mainProcess.running = true
    }

    // ── internal ──────────────────────────────────────────────────────────────
    property bool   _doPrefetch: false
    property string _cacheDir:   Quickshell.env("HOME") +
                                 "/.local/share/dms/plugins/wallhavenPlugin/cache"
    property string _scriptPath: Qt.resolvedUrl("fetch-wallpaper")
                                   .toString().replace("file://", "")

    function _buildArgs(command) {
        const pd   = root.pluginData ?? {}
        const mode = pd.sourceMode ?? "search"
        const hist = Math.max(2, parseInt(pd.historySize ?? "10") || 10)

        var args = [
            "bash", root._scriptPath, command,
            "--cache-dir",    root._cacheDir,
            "--mode",         mode,
            "--purity",       pd.purity   ?? "sfw",
            "--history-size", String(hist)
        ]

        if (pd.apiKey)        args.push("--api-key",       pd.apiKey)

        if (mode === "search") {
            args.push("--sorting", pd.sorting ?? "random")
            if (pd.searchQuery)    args.push("--query", pd.searchQuery)
        } else {
            args.push("--user",          pd.collectionUser  ?? "")
            args.push("--collection-id", pd.collectionId    ?? "")
            const cr = pd.collectionRandom
            const collectionRandom =
                cr === undefined || cr === true || cr === "true"
            args.push("--collection-random", collectionRandom ? "true" : "false")
        }

        return args
    }

    function _parseMainOutput(text) {
        const lines = text.trim().split(/\n/).map(l => l.trimEnd().replace(/\r$/, ""))
        if (lines.length < 5) {
            console.log("Wallhaven: unexpected output length:", lines.length)
            return
        }
        root.currentPath = lines[0] ?? ""
        root.prevPath    = lines[1] ?? ""
        root.nextPath    = lines[2] ?? ""
        root.hasPrev     = lines[3] === "1"
        root.hasNext     = lines[4] === "1"
    }

    function _applyPrefetchStdout(raw) {
        const path = raw.trim()
        if (path) {
            root.nextPath = path
            root.hasNext = true
        }
    }

    // ── startup ───────────────────────────────────────────────────────────────
    Component.onCompleted: {
        console.log("=== Wallhaven Plugin Started ===")
        console.log("Cache dir:", root._cacheDir)
        console.log("Script:   ", root._scriptPath)
        root._doPrefetch    = true
        mainProcess.command = root._buildArgs("restore")
        mainProcess.running = true
    }

    // ── main process: next / prev / restore ───────────────────────────────────
    Process {
        id: mainProcess
        running: false

        // Without waitForEnd, streamFinished can fire after the first read chunk — we only
        // got line 1 of print_state and skipped parsing; prefetch (one line) still updated nextPath.
        stdout: StdioCollector {
            id: mainStdoutCollector
            waitForEnd: true
        }

        onExited: exitCode => {
            root.isFetching = false
            root._parseMainOutput(mainStdoutCollector.text)
            if (exitCode === 3) {
                root.authError = true
                console.log("Wallhaven: auth error — check API key (exit 3)")
            } else if (exitCode === 2) {
                console.log("Wallhaven: network/API error (exit 2) — retaining current wallpaper")
            } else if (exitCode !== 0) {
                console.log("Wallhaven: script error, exit code:", exitCode)
            } else {
                root.authError = false
                if (root._doPrefetch) prefetchDelay.restart()
            }
        }
    }

    // ── prefetch process ──────────────────────────────────────────────────────
    Process {
        id: prefetchProcess
        running: false

        stdout: StdioCollector {
            id: prefetchStdoutCollector
            waitForEnd: true
        }

        onExited: exitCode => {
            if (exitCode !== 0)
                console.log("Wallhaven: prefetch error, exit code:", exitCode)
            else
                root._applyPrefetchStdout(prefetchStdoutCollector.text)
        }
    }

    // ── slight delay before prefetch so main process fully finishes ───────────
    Timer {
        id: prefetchDelay
        interval: 500
        repeat:   false
        onTriggered: {
            if (!prefetchProcess.running) {
                prefetchProcess.command = root._buildArgs("prefetch")
                prefetchProcess.running = true
            }
        }
    }

    // ── auto-refresh timer ────────────────────────────────────────────────────
    Timer {
        id: refreshTimer

        readonly property int intervalMs: {
            const s = parseInt(root.pluginData.refreshInterval ?? "1800")
            return (!isNaN(s) && s > 0) ? s * 1000 : 0
        }

        interval: intervalMs > 0 ? intervalMs : 3600000   // fallback never reached when running=false
        running:  intervalMs > 0
        repeat:   true

        onTriggered: root.navigateNext()
    }
}
