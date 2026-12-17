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

        folder: root.fileUrl(root.folderPath)
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]
        caseSensitive: false
        showDirs: false
        showHidden: true
        sortField: FolderListModel.Name
        sortCaseSensitive: false

        // Also fires once the folder is first read; a run per change keeps new files covered.
        onCountChanged: root.refreshPreviews()
    }

    // Applying lives with whoever loads the picker: the picker is unloaded when its menu closes.
    property bool busy: false
    signal wallpaperChosen(string path)

    // File name -> preview made by wallpaper_thumbs.py. Decoding the originals here would cost tens of
    // MB (and a spike of hundreds) that Qt keeps after the picker closes.
    property var previews: ({})
    property bool previewsStale: false

    function refreshPreviews() {
        if (previewProc.running) {
            root.previewsStale = true
            return
        }
        root.previewsStale = false
        previewProc.running = true
    }

    function fileUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    Process {
        id: previewProc
        command: ["python3", Quickshell.shellPath("modules/wallpaper_thumbs.py"), root.folderPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (text.trim()) root.previews = JSON.parse(text)
                } catch (error) {
                    console.warn("Miniaturas de wallpaper inválidas: " + error)
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim()) console.warn(text.trim())
            }
        }
        onRunningChanged: {
            if (!running && root.previewsStale) Qt.callLater(root.refreshPreviews)
        }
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
            required property string fileName
            readonly property string preview: root.previews[fileName] ?? ""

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
                    source: wallpaperItem.preview ? root.fileUrl(wallpaperItem.preview) : ""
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
                    enabled: !root.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.wallpaperChosen(wallpaperItem.filePath)
                }
            }
        }
    }


}
