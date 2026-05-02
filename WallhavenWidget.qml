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

    property string _favDir:   expandPath(pluginData.favouritesPath ?? "~/Pictures/Wallhaven")
    property string saveState: ""   // "" | "saving" | "saved" | "error"
    property string saveError: ""

    function doSave() {
        if (root.saveState === "saving" || !daemon.currentPath) return
        root.saveState = "saving"
        root.saveError = ""
        saveProcess.command = [
            "bash", "-c",
            'mkdir -p "$1" && cp -- "$2" "$1/$(basename "$2")"',
            "--", root._favDir, daemon.currentPath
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
                visible: daemon.authError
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
                    opacity: daemon.hasPrev ? 1.0 : 0.35

                    CachingImage {
                        anchors.fill: parent
                        imagePath: daemon.prevPath !== "" ? "file://" + daemon.prevPath : ""
                        maxCacheSize: 400
                        fillMode: Image.PreserveAspectCrop
                        visible: daemon.hasPrev && daemon.prevPath !== ""
                    }

                    DankIcon {
                        anchors.centerIn: parent
                        name: "image"
                        size: 24
                        color: Theme.surfaceVariantText
                        visible: !daemon.hasPrev || daemon.prevPath === ""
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

                    CachingImage {
                        anchors.fill: parent
                        imagePath: daemon.currentPath !== "" ? "file://" + daemon.currentPath : ""
                        maxCacheSize: 400
                        fillMode: Image.PreserveAspectCrop
                        visible: daemon.currentPath !== ""
                    }

                    DankIcon {
                        anchors.centerIn: parent
                        name: "image"
                        size: 32
                        color: Theme.surfaceVariantText
                        visible: daemon.currentPath === ""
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

                    CachingImage {
                        anchors.fill: parent
                        imagePath: daemon.nextPath !== "" ? "file://" + daemon.nextPath : ""
                        maxCacheSize: 400
                        fillMode: Image.PreserveAspectCrop
                        visible: !daemon.isFetching && daemon.hasNext && daemon.nextPath !== ""
                    }

                    // Loading placeholder
                    DankIcon {
                        anchors.centerIn: parent
                        name: "hourglass_empty"
                        size: 24
                        color: Theme.surfaceVariantText
                        visible: daemon.isFetching
                    }

                    // Empty placeholder
                    DankIcon {
                        anchors.centerIn: parent
                        name: "image"
                        size: 24
                        color: Theme.surfaceVariantText
                        visible: !daemon.isFetching && (!daemon.hasNext || daemon.nextPath === "")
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
                visible: daemon.currentPath !== ""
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
                        text: daemon.currentPath !== ""
                            ? daemon.currentPath.split('/').pop().replace(/\.[^.]+$/, '')
                            : "—"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                    }

                    StyledText {
                        text: (pluginData.sourceMode ?? "search") === "collection"
                            ? "Collection · " + (pluginData.collectionLabel
                                ?? pluginData.collectionId ?? "")
                            : "Search"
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
                    enabled: daemon.hasPrev && !daemon.isFetching
                    backgroundColor: Theme.withAlpha(Theme.surfaceContainerHigh, 0.4)
                    textColor: daemon.hasPrev && !daemon.isFetching
                        ? Theme.surfaceText : Theme.surfaceVariantText
                    onClicked: daemon.navigatePrev()
                }

                DankButton {
                    width: (parent.width - Theme.spacingS) / 2
                    text: daemon.isFetching ? "Loading…" : "Next"
                    iconName: daemon.isFetching ? "" : "skip_next"
                    enabled: !daemon.isFetching
                    backgroundColor: Theme.withAlpha(Theme.surfaceContainerHigh, 0.4)
                    textColor: Theme.surfaceText
                    onClicked: daemon.navigateNext()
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
                enabled: root.saveState === "" && daemon.currentPath !== ""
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
                color: daemon.authError ? Theme.error : Theme.surfaceText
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
                color: daemon.authError ? Theme.error : Theme.surfaceText
            }
        }
    }
}
