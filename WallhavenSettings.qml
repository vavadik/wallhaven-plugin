import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "wallhavenPlugin"

    // ── local mirror properties ───────────────────────────────────────────────
    // PluginSettings has no pluginData object — all values come from loadValue().
    // We mirror them here so chip/display bindings stay reactive.
    property bool   hasApiKey:     false
    property string sourceMode:    "search"
    property string purity:        "sfw"
    property string sorting:       "random"
    property string collectionUser:  ""
    property string collectionId:    ""
    property string collectionLabel: ""

    function togglePurity(val) {
        const parts = root.purity.split(',').filter(p => p.length > 0)
        const idx   = parts.indexOf(val)
        if (idx === -1) {
            parts.push(val)
        } else {
            if (parts.length === 1) return   // keep at least one selected
            parts.splice(idx, 1)
        }
        root.saveSetting("purity", parts.join(','))
    }

    function _sync() {
        const key = !!(root.loadValue("apiKey", ""))
        root.hasApiKey  = key
        root.sourceMode = root.loadValue("sourceMode", "search")
        // Clamp to sfw-only when there is no API key
        let p = root.loadValue("purity", "sfw")
        if (!key) p = "sfw"
        root.purity     = p
        root.sorting    = root.loadValue("sorting",    "random")
        root.collectionUser  = root.loadValue("collectionUser",  "")
        root.collectionId    = root.loadValue("collectionId",    "")
        root.collectionLabel = root.loadValue("collectionLabel", "")
    }

    // Initial load (callLater so pluginService is already set)
    Component.onCompleted: Qt.callLater(root._sync)

    // Re-sync when pluginService is assigned by the host
    onPluginServiceChanged: if (pluginService) Qt.callLater(root._sync)

    // Re-sync when any setting changes (catches StringSetting saves like the API key)
    Connections {
        target: root.pluginService
        enabled: root.pluginService !== null
        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId) root._sync()
        }
    }

    // collection fetch state
    property bool   collectionsLoading: false
    property string collectionsError:   ""

    function saveSetting(key, value) {
        root.saveValue(key, value)   // PluginSettings.saveValue — checks permissions + emits settingChanged
        // Eagerly mirror so chips respond without waiting for the pluginDataChanged round-trip
        if      (key === "sourceMode")      root.sourceMode      = value
        else if (key === "purity")          root.purity          = value
        else if (key === "sorting")         root.sorting         = value
        else if (key === "collectionId")    root.collectionId    = value
        else if (key === "collectionLabel") root.collectionLabel = value
    }

    function fetchCollections() {
        const user = root.collectionUser
        if (!user) return
        root.collectionsLoading = true
        root.collectionsError   = ""
        collectionsModel.clear()
        collectionsProcess.command = [
            "bash", "-c",
            `
            URL="https://wallhaven.cc/api/v1/collections/$1"
            [[ -n "$2" ]] && URL+="?apikey=$2"
            curl -sf --max-time 15 "$URL" \
              | jq '[.data[]? | {id: (.id | tostring), label: .label, count: .count}]'
            `,
            "--",
            user,
            root.loadValue("apiKey", "")
        ]
        collectionsProcess.running = true
    }

    // ── non-visual: collections fetch process ────────────────────────────────
    Process {
        id: collectionsProcess
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text.trim())
                    list.forEach(c => collectionsModel.append({
                        collId:    c.id,
                        collLabel: c.label,
                        collCount: c.count
                    }))
                } catch (e) {
                    root.collectionsError = "Failed to parse response"
                }
            }
        }

        onExited: exitCode => {
            root.collectionsLoading = false
            if (exitCode === 3)
                root.collectionsError = "Invalid API key (401)"
            else if (exitCode !== 0 && root.collectionsError === "")
                root.collectionsError = "Request failed (exit " + exitCode + ")"
        }
    }

    ListModel { id: collectionsModel }

    // ════════════════════════════════════════════════════════════════════════
    // Header
    // ════════════════════════════════════════════════════════════════════════

    StyledText {
        width: parent.width
        text: "Wallhaven"
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Bold
        color: Theme.surfaceText
    }

    // ════════════════════════════════════════════════════════════════════════
    // Authentication
    // ════════════════════════════════════════════════════════════════════════

    StyledText {
        width: parent.width
        text: "Authentication"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.DemiBold
        color: Theme.surfaceText
        topPadding: Theme.spacingS
    }

    Row {
        width: parent.width
        spacing: Theme.spacingXS

        StyledText {
            text: "API Key"
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            color: Theme.surfaceVariantText
            anchors.verticalCenter: parent.verticalCenter
        }

        StyledText {
            text: "· Get your key →"
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.primary
            anchors.verticalCenter: parent.verticalCenter

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                onClicked: Qt.openUrlExternally("https://wallhaven.cc/settings/account")
            }
        }
    }

    StringSetting {
        settingKey:   "apiKey"
        label:        "API Key"
        description:  "Optional — required for collections and non-SFW content."
        defaultValue: ""
        placeholder:  "Paste your API key here"
    }

    // degraded-mode banner
    Rectangle {
        visible: !root.hasApiKey
        width:   parent.width
        height:  warningRow.implicitHeight + Theme.spacingS * 2
        radius:  Theme.cornerRadius
        color:   Theme.withAlpha(Theme.error, 0.12)

        Row {
            id: warningRow
            anchors { left: parent.left; right: parent.right; top: parent.top
                      margins: Theme.spacingS }
            spacing: Theme.spacingXS

            DankIcon {
                name: "warning"
                size: Theme.iconSize - 4
                color: Theme.error
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                width: parent.width - Theme.iconSize
                text: "No API key — search is SFW-only and collections are unavailable."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.error
                wrapMode: Text.WordWrap
            }
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // Source
    // ════════════════════════════════════════════════════════════════════════

    StyledText {
        width: parent.width
        text: "Source"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.DemiBold
        color: Theme.surfaceText
        topPadding: Theme.spacingS
    }

    // source mode chips ──────────────────────────────────────────────────────
    Column {
        width: parent.width
        spacing: Theme.spacingXS

        StyledText {
            text: "Mode"
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            color: Theme.surfaceVariantText
        }

        Row {
            spacing: Theme.spacingXS

            Repeater {
                model: ListModel {
                    ListElement { chipValue: "search";     chipLabel: "Search"     }
                    ListElement { chipValue: "collection"; chipLabel: "Collection" }
                }

                delegate: Rectangle {
                    property bool sel: root.sourceMode === chipValue
                    property bool dis: chipValue === "collection" && !root.hasApiKey

                    width:  modeText.implicitWidth + 24
                    height: 30
                    radius: 15
                    color:  sel ? Theme.primary
                               : Theme.withAlpha(Theme.surfaceContainerHigh, 0.6)
                    opacity: dis ? 0.4 : 1.0

                    Behavior on color { ColorAnimation { duration: 100 } }

                    StyledText {
                        id: modeText
                        anchors.centerIn: parent
                        text:  chipLabel
                        font.pixelSize: Theme.fontSizeSmall
                        color: sel ? "white" : Theme.surfaceText
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true
                        enabled: !parent.dis
                        onClicked: root.saveSetting("sourceMode", chipValue)
                    }
                }
            }
        }
    }

    // ── search fields (visible when mode = "search") ─────────────────────────

    StringSetting {
        visible:      root.sourceMode === "search"
        settingKey:   "searchQuery"
        label:        "Search Query"
        description:  "Keywords or tags. Use +tag for AND logic (e.g. +forest +night)."
        defaultValue: ""
        placeholder:  "Leave empty for random from all wallpapers"
    }

    // sorting chips (search mode only) ──────────────────────────────────────
    Column {
        visible: root.sourceMode === "search"
        width:   parent.width
        spacing: Theme.spacingXS

        StyledText {
            text: "Sorting"
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            color: Theme.surfaceVariantText
        }

        Flow {
            width:   parent.width
            spacing: Theme.spacingXS

            Repeater {
                model: ListModel {
                    ListElement { chipValue: "random";     chipLabel: "Random"    }
                    ListElement { chipValue: "date_added"; chipLabel: "Newest"    }
                    ListElement { chipValue: "views";      chipLabel: "Views"     }
                    ListElement { chipValue: "favorites";  chipLabel: "Favorites" }
                    ListElement { chipValue: "toplist";    chipLabel: "Top Rated" }
                    ListElement { chipValue: "relevance";  chipLabel: "Relevance" }
                }

                delegate: Rectangle {
                    property bool sel: root.sorting === chipValue

                    width:  sortText.implicitWidth + 24
                    height: 30
                    radius: 15
                    color:  sel ? Theme.primary
                               : Theme.withAlpha(Theme.surfaceContainerHigh, 0.6)

                    Behavior on color { ColorAnimation { duration: 100 } }

                    StyledText {
                        id: sortText
                        anchors.centerIn: parent
                        text:  chipLabel
                        font.pixelSize: Theme.fontSizeSmall
                        color: sel ? "white" : Theme.surfaceText
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape:  Qt.PointingHandCursor
                        preventStealing: true
                        onClicked:    root.saveSetting("sorting", chipValue)
                    }
                }
            }
        }
    }

    // ── collection fields (visible when mode = "collection") ─────────────────

    Column {
        visible: root.sourceMode === "collection"
        width:   parent.width
        spacing: Theme.spacingS

        // guard: no API key
        Rectangle {
            visible: !root.hasApiKey
            width:   parent.width
            height:  noKeyText.implicitHeight + Theme.spacingS * 2
            radius:  Theme.cornerRadius
            color:   Theme.withAlpha(Theme.error, 0.12)

            StyledText {
                id: noKeyText
                anchors { left: parent.left; right: parent.right; top: parent.top
                          margins: Theme.spacingS }
                text: "An API key is required for collection mode."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.error
                wrapMode: Text.WordWrap
            }
        }

        // fields: only active when key is present
        Column {
            visible: root.hasApiKey
            width:   parent.width
            spacing: Theme.spacingS

            StringSetting {
                settingKey:   "collectionUser"
                label:        "Wallhaven Username"
                description:  "Username whose collections you want to browse."
                defaultValue: ""
                placeholder:  "username"
            }

            ToggleSetting {
                settingKey:    "collectionRandom"
                label:         "Random order"
                description:   "When on, wallpapers are chosen at random from the collection. When off, they follow the collection’s API order (page by page, top to bottom)."
                defaultValue:  true
            }

            // fetch button + error
            Row {
                width:   parent.width
                spacing: Theme.spacingS

                DankButton {
                    text:     root.collectionsLoading ? "Loading…" : "Load Collections"
                    iconName: root.collectionsLoading ? "" : "refresh"
                    enabled:  !root.collectionsLoading && root.collectionUser !== ""
                    onClicked: root.fetchCollections()
                }

                StyledText {
                    visible: root.collectionsError !== ""
                    text:    root.collectionsError
                    color:   Theme.error
                    font.pixelSize: Theme.fontSizeSmall
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // currently selected collection label
            Rectangle {
                visible: root.collectionId !== ""
                width:   parent.width
                height:  selText.implicitHeight + Theme.spacingS * 2
                radius:  Theme.cornerRadius
                color:   Theme.withAlpha(Theme.primary, 0.15)

                StyledText {
                    id: selText
                    anchors { left: parent.left; right: parent.right; top: parent.top
                              margins: Theme.spacingS }
                    text: "Selected: " + (root.collectionLabel || root.collectionId || "")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primary
                    elide: Text.ElideRight
                }
            }

            // fetched collection list
            Column {
                visible: collectionsModel.count > 0
                width:   parent.width
                spacing: 2

                Repeater {
                    model: collectionsModel

                    delegate: Rectangle {
                        width:  parent.width
                        height: 44
                        radius: Theme.cornerRadius
                        color:  (root.collectionId === collId) ?
                                Theme.withAlpha(Theme.primary, 0.2) :
                                collArea.containsMouse ?
                                Theme.withAlpha(Theme.surfaceContainerHigh, 0.5) :
                                "transparent"

                        Row {
                            anchors { fill: parent; margins: Theme.spacingS }
                            spacing: Theme.spacingS

                            StyledText {
                                text:  collLabel
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                width: parent.width - countBadge.implicitWidth - Theme.spacingS
                            }

                            StyledText {
                                id: countBadge
                                text:  collCount + " imgs"
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: collArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape:  Qt.PointingHandCursor
                            preventStealing: true
                            onClicked: {
                                root.saveSetting("collectionId",    collId)
                                root.saveSetting("collectionLabel", collLabel)
                            }
                        }
                    }
                }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // Filters
    // ════════════════════════════════════════════════════════════════════════

    StyledText {
        width: parent.width
        text: "Filters"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.DemiBold
        color: Theme.surfaceText
        topPadding: Theme.spacingS
    }

    // purity chips ───────────────────────────────────────────────────────────
    Column {
        width:   parent.width
        spacing: Theme.spacingXS

        StyledText {
            text: "Purity"
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            color: Theme.surfaceVariantText
        }

        Row {
            spacing: Theme.spacingXS

            Repeater {
                model: ListModel {
                    ListElement { chipValue: "sfw";     chipLabel: "SFW"     }
                    ListElement { chipValue: "sketchy"; chipLabel: "Sketchy" }
                    ListElement { chipValue: "nsfw";    chipLabel: "NSFW"    }
                }

                delegate: Rectangle {
                    property bool sel: root.purity.split(',').indexOf(chipValue) !== -1
                    property bool dis: chipValue !== "sfw" && !root.hasApiKey

                    width:  purText.implicitWidth + 24
                    height: 30
                    radius: 15
                    color:  sel ? Theme.primary
                               : Theme.withAlpha(Theme.surfaceContainerHigh, 0.6)
                    opacity: dis ? 0.4 : 1.0

                    Behavior on color { ColorAnimation { duration: 100 } }

                    StyledText {
                        id: purText
                        anchors.centerIn: parent
                        text:  chipLabel
                        font.pixelSize: Theme.fontSizeSmall
                        color: sel ? "white" : Theme.surfaceText
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape:  Qt.PointingHandCursor
                        preventStealing: true
                        enabled:      !parent.dis
                        onClicked:    root.togglePurity(chipValue)
                    }
                }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // Behaviour
    // ════════════════════════════════════════════════════════════════════════

    StyledText {
        width: parent.width
        text: "Behaviour"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.DemiBold
        color: Theme.surfaceText
        topPadding: Theme.spacingS
    }

    StringSetting {
        settingKey:   "refreshInterval"
        label:        "Refresh Interval (seconds)"
        description:  "Seconds between automatic wallpaper changes. Set to 0 to disable."
        defaultValue: "1800"
        placeholder:  "1800"
    }

    StringSetting {
        settingKey:   "historySize"
        label:        "History Size"
        description:  "Number of past wallpapers to keep on disk for Prev/Next navigation."
        defaultValue: "10"
        placeholder:  "10"
    }

    // ════════════════════════════════════════════════════════════════════════
    // Favourites
    // ════════════════════════════════════════════════════════════════════════

    StyledText {
        width: parent.width
        text: "Favourites"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.DemiBold
        color: Theme.surfaceText
        topPadding: Theme.spacingS
    }

    StringSetting {
        settingKey:   "favouritesPath"
        label:        "Favourites Path"
        description:  "Directory where saved wallpapers are copied. Created automatically if it doesn't exist."
        defaultValue: "~/Pictures/Wallhaven"
        placeholder:  "~/Pictures/Wallhaven"
    }
}
