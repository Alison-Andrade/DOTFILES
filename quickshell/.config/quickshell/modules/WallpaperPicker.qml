import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

Item {
    id: root

    implicitWidth: 312
    implicitHeight: 210

    property string folderPath: Quickshell.env("HOME") + "/Imagens/wallpaper"

    // FolderListModel watches the directory and updates the grid as files change.
    FolderListModel {
        id: wallpaperModel

        folder: "file://" + root.folderPath.split("/").map(encodeURIComponent).join("/")
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]
        caseSensitive: false
        showDirs: false
        showHidden: true
        sortField: FolderListModel.Name
        sortCaseSensitive: false
    }

    Process {
        id: hyprpaperProc
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim()) console.warn(text.trim())
            }
        }
    }

    function applyWallpaper(path) {
        if (hyprpaperProc.running) return
        hyprpaperProc.command = ["python3", Quickshell.shellPath("modules/wallpaper.py"), path]
        hyprpaperProc.running = true
    }

    GridView {
        id: grid

        anchors.fill: parent
        clip: true
        cellWidth: 98
        cellHeight: 64
        model: wallpaperModel

        delegate: Item {
            id: wallpaperItem

            required property string filePath
            required property url fileUrl

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: 4
                clip: true
                color: Theme.backgroundColor
                border.color: mouseArea.containsMouse ? Theme.foregroundColor : "transparent"
                border.width: mouseArea.containsMouse ? 2 : 0
                
                Behavior on border.color {
                    ColorAnimation { duration: 150 }
                }

                Image { 
                    anchors.fill: parent
                    source: wallpaperItem.fileUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: 196
                    sourceSize.height: 128
                }

                MouseArea {
                    id: mouseArea

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !hyprpaperProc.running
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.applyWallpaper(wallpaperItem.filePath)
                }
            }
        }
    }


}
