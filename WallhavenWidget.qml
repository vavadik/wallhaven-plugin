import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    function expandPath(path) {
        if (path && path.startsWith("~/"))
            return Quickshell.env("HOME") + path.substring(1)
        return path || ""
    }

    // ── Daemon state forwarded onto root ──────────────────────────────────────
    // Components (popoutContent, bar pills) are instantiated in a context where
    // child ids are not tracked reactively — only root.xxx properties are safe.
    readonly property string currentPath: daemon.currentPath
    readonly property string prevPath:    daemon.prevPath
    readonly property string nextPath:    daemon.nextPath
    readonly property bool   hasPrev:     daemon.hasPrev
    readonly property bool   hasNext:     daemon.hasNext
    readonly property bool   isFetching:  daemon.isFetching
    readonly property bool   authError:   daemon.authError

    function navigateNext() { daemon.navigateNext() }
    function navigatePrev() { daemon.navigatePrev() }

    // ── Save state ────────────────────────────────────────────────────────────
    property string _favDir:   expandPath(pluginData.favouritesPath ?? "~/Pictures/Wallhaven")
    property string saveState: ""   // "" | "saving" | "saved" | "error"
    property string saveError: ""

    function doSave() {
        if (root.saveState === "saving" || !root.currentPath) return
        root.saveState = "saving"
        root.saveError = ""
        saveProcess.command = [
            "bash", "-c",
            'mkdir -p "$1" && cp -- "$2" "$1/$(basename "$2")"',
            "--", root._favDir, root.currentPath
        ]
        saveProcess.running = true
    }

    // ── Daemon ────────────────────────────────────────────────────────────────
    WallhavenDaemon {
        id: daemon
        pluginData: root.pluginData
    }

    // ── Save process ──────────────────────────────────────────────────────────
    Process {
        id: saveProcess
        running: false
        onExited: exitCode => {
            root.saveState = exitCode === 0 ? "saved" : "error"
            if (exitCode !== 0)
                root.saveError = "Copy failed (exit " + exitCode + ")"
            saveResetTimer.restart()
        }
    }

    Timer {
        id: saveResetTimer
        interval: 3000
        repeat: false
        onTriggered: { root.saveState = ""; root.saveError = "" }
    }

    // ── Popout ────────────────────────────────────────────────────────────────
    popoutWidth:  380
    popoutHeight: 440

    popoutContent: Component {
        Column {
            width: parent.width
            spacing: Theme.spacingM

            // Header
            Item {
                width: parent.width
                height: 36

                StyledText {
                    text: "Wallhaven"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                    color: Theme.surfaceText
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    width: 32; height: 32; radius: 16
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    color: closeArea.containsMouse ? Theme.errorHover : "transparent"

                    DankIcon {
                        anchors.centerIn: parent
                        name: "close"
                        size: Theme.iconSize - 4
                        color: closeArea.containsMouse ? Theme.error : Theme.surfaceText
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPressed: { if (closePopout) closePopout() }
                    }
                }
            }

            // Auth error banner
            Rectangle {
                visible: root.authError
                width: parent.width
                height: authRow.implicitHeight + Theme.spacingS * 2
                radius: Theme.cornerRadius
                color: Theme.withAlpha(Theme.error, 0.12)

                Row {
                    id: authRow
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
                        width: parent.width - (Theme.iconSize - 4) - parent.spacing
                        text: "API authentication failed — check your API key in settings."
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.error
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // Three-thumbnail strip
            Row {
                id: thumbStrip
                width: parent.width
                spacing: Theme.spacingS

                readonly property int sideW: Math.floor((width - spacing * 2) / 4)
                readonly property int midW:  width - spacing * 2 - sideW * 2

                // Prev thumbnail
                Rectangle {
                    width:  thumbStrip.sideW
                    height: 90
                    radius: Theme.cornerRadius
                    color:  Theme.surfaceContainer
                    border.color: Theme.outlineLight
                    border.width: 1
                    clip:    true
                    opacity: root.hasPrev ? 1.0 : 0.35

                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        source: root.prevPath !== "" ? "file://" + root.prevPath : ""
                        visible: root.hasPrev && root.prevPath !== ""
                    }

                    DankIcon {
                        anchors.centerIn: parent
                        name: "image"
                        size: 24
                        color: Theme.surfaceVariantText
                        visible: !root.hasPrev || root.prevPath === ""
                    }
                }

                // Current thumbnail
                Rectangle {
                    width:  thumbStrip.midW
                    height: 90
                    radius: Theme.cornerRadius
                    color:  Theme.surfaceContainer
                    border.color: Theme.primary
                    border.width: 2
                    clip:   true

                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        source: root.currentPath !== "" ? "file://" + root.currentPath : ""
                        visible: root.currentPath !== ""
                    }

                    DankIcon {
                        anchors.centerIn: parent
                        name: "image"
                        size: 32
                        color: Theme.surfaceVariantText
                        visible: root.currentPath === ""
                    }
                }

                // Next thumbnail
                Rectangle {
                    width:  thumbStrip.sideW
                    height: 90
                    radius: Theme.cornerRadius
                    color:  Theme.surfaceContainer
                    border.color: Theme.outlineLight
                    border.width: 1
                    clip:   true

                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        source: root.nextPath !== "" ? "file://" + root.nextPath : ""
                        visible: !root.isFetching && root.hasNext && root.nextPath !== ""
                    }

                    DankIcon {
                        anchors.centerIn: parent
                        name: "hourglass_empty"
                        size: 24
                        color: Theme.surfaceVariantText
                        visible: root.isFetching
                    }

                    DankIcon {
                        anchors.centerIn: parent
                        name: "image"
                        size: 24
                        color: Theme.surfaceVariantText
                        visible: !root.isFetching && (!root.hasNext || root.nextPath === "")
                    }
                }
            }

            // Thumbnail labels
            Row {
                width: parent.width
                spacing: Theme.spacingS

                StyledText {
                    width: thumbStrip.sideW
                    text: "Previous"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    horizontalAlignment: Text.AlignHCenter
                }

                StyledText {
                    width: thumbStrip.midW
                    text: "Current"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.primary
                    horizontalAlignment: Text.AlignHCenter
                }

                StyledText {
                    width: thumbStrip.sideW
                    text: "Next"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            // Info line
            Rectangle {
                visible: root.currentPath !== ""
                width:  parent.width
                height: infoCol.implicitHeight + Theme.spacingS * 2
                radius: Theme.cornerRadius
                color:  Theme.withAlpha(Theme.surfaceContainerHigh, 0.4)

                Column {
                    id: infoCol
                    anchors { left: parent.left; right: parent.right; top: parent.top
                              margins: Theme.spacingS }
                    spacing: 2

                    StyledText {
                        width: parent.width
                        text: root.currentPath !== ""
                            ? root.currentPath.split('/').pop().replace(/\.[^.]+$/, '')
                            : "—"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                    }

                    StyledText {
                        text: {
                            if ((root.pluginData.sourceMode ?? "search") !== "collection")
                                return "Search"
                            const cr = root.pluginData.collectionRandom
                            const random =
                                cr === undefined || cr === true || cr === "true"
                            const label = root.pluginData.collectionLabel
                                ?? root.pluginData.collectionId ?? ""
                            return random ? ("Collection · " + label)
                                : ("Collection · " + label + " · in order")
                        }
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }
            }

            // Navigation buttons
            Row {
                width: parent.width
                spacing: Theme.spacingS

                DankButton {
                    width: (parent.width - Theme.spacingS) / 2
                    text: "Previous"
                    iconName: "skip_previous"
                    enabled: root.hasPrev && !root.isFetching
                    backgroundColor: Theme.withAlpha(Theme.surfaceContainerHigh, 0.4)
                    textColor: root.hasPrev && !root.isFetching
                        ? Theme.surfaceText : Theme.surfaceVariantText
                    onClicked: root.navigatePrev()
                }

                DankButton {
                    width: (parent.width - Theme.spacingS) / 2
                    text: root.isFetching ? "Loading…" : "Next"
                    iconName: root.isFetching ? "" : "skip_next"
                    enabled: !root.isFetching
                    backgroundColor: Theme.withAlpha(Theme.surfaceContainerHigh, 0.4)
                    textColor: Theme.surfaceText
                    onClicked: root.navigateNext()
                }
            }

            // Save button
            DankButton {
                width: parent.width
                text: root.saveState === "saving" ? "Saving…"
                    : root.saveState === "saved"  ? "Saved!"
                    : root.saveState === "error"  ? "Copy failed"
                    : "Save to Favourites"
                iconName: root.saveState === "saved" ? "check"
                        : root.saveState === "error" ? "error"
                        : "favorite"
                enabled: root.saveState === "" && root.currentPath !== ""
                backgroundColor: root.saveState === "saved" ? Theme.withAlpha(Theme.primary, 0.2)
                               : root.saveState === "error" ? Theme.withAlpha(Theme.error, 0.15)
                               : Theme.withAlpha(Theme.surfaceContainerHigh, 0.4)
                textColor: root.saveState === "saved" ? Theme.primary
                         : root.saveState === "error" ? Theme.error
                         : Theme.surfaceText
                onClicked: root.doSave()
            }

            // Save error detail
            StyledText {
                visible: root.saveState === "error" && root.saveError !== ""
                width: parent.width
                text: root.saveError
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.error
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    // ── Bar pills ─────────────────────────────────────────────────────────────

    horizontalBarPill: Component {
        Item {
            implicitWidth: barIcon.implicitWidth + Theme.spacingXS * 2
            implicitHeight: barIcon.implicitHeight

            DankIcon {
                id: barIcon
                anchors.centerIn: parent
                name: "image"
                size: Theme.iconSize - 2
                color: root.authError ? Theme.error : Theme.surfaceText
            }
        }
    }

    verticalBarPill: Component {
        Item {
            implicitWidth: Theme.iconSize
            implicitHeight: Theme.iconSize

            DankIcon {
                anchors.centerIn: parent
                name: "image"
                size: Theme.iconSize - 2
                color: root.authError ? Theme.error : Theme.surfaceText
            }
        }
    }
}
