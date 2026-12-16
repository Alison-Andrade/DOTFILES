pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris

Item {
    id: root

    property var player: {
        const spotify = Mpris.players.values.filter(entry =>
            entry.dbusName === "org.mpris.MediaPlayer2.spotify"
            || entry.dbusName.startsWith("org.mpris.MediaPlayer2.spotify.")
            || entry.identity.toLowerCase() === "spotify"
            || ["spotify", "com.spotify.client"].includes(entry.desktopEntry.toLowerCase()))
        return spotify.find(entry => entry.isPlaying) ?? spotify[0] ?? null
    }
    signal interacted()
    signal openRequested()

    implicitWidth: 208
    implicitHeight: content.implicitHeight

    function openSpotify() {
        root.openRequested()
        // Libera o foco da barra antes de ativar a janela do aplicativo.
        Qt.callLater(() => {
            if (root.player?.canRaise) {
                root.player.raise()
                return
            }
            const app = DesktopEntries.byId(root.player?.desktopEntry || "spotify")
                ?? DesktopEntries.byId("spotify-launcher")
                ?? DesktopEntries.byId("com.spotify.Client")
            if (app) app.execute()
            else Quickshell.execDetached(["spotify-launcher"])
        })
    }

    // Mantém os cliques do player separados da abertura do calendário.
    MouseArea {
        anchors.fill: parent
        onClicked: root.interacted()
    }

    component PlayerButton: Rectangle {
        id: button
        property string symbol
        property string label
        property bool primary: false
        signal clicked()

        implicitWidth: primary ? 36 : 28
        implicitHeight: 28
        radius: 4
        color: buttonArea.containsMouse || activeFocus ? Theme.hoverColor : "transparent"
        opacity: enabled ? 1 : 0.35
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (button.enabled) button.clicked()
        Keys.onSpacePressed: button.clicked()
        Keys.onReturnPressed: button.clicked()
        Keys.onEnterPressed: button.clicked()

        Text {
            anchors.centerIn: parent
            text: button.symbol
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        MouseArea {
            id: buttonArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    ColumnLayout {
        id: content
        width: parent.width
        spacing: 6

        Text {
            text: "  Spotify"
            color: Theme.foregroundColor
            opacity: spotifyArea.containsMouse || activeFocus ? 1 : 0.65
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
            font.underline: spotifyArea.containsMouse || activeFocus
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Abrir Spotify"
            Accessible.onPressAction: root.openSpotify()
            Keys.onSpacePressed: root.openSpotify()
            Keys.onReturnPressed: root.openSpotify()
            Keys.onEnterPressed: root.openSpotify()

            MouseArea {
                id: spotifyArea
                objectName: "spotifyOpenArea"
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openSpotify()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 4
                color: Theme.hoverColor
                clip: true

                Text {
                    anchors.centerIn: parent
                    visible: artwork.status !== Image.Ready
                    text: ""
                    color: Theme.foregroundColor
                    opacity: 0.65
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize + 2
                }

                Image {
                    id: artwork
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    sourceSize: Qt.size(40, 40)
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    objectName: "spotifyTrackTitle"
                    Layout.fillWidth: true
                    text: root.player ? (root.player.trackTitle || "Nenhuma faixa") : "Spotify fechado"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.foregroundColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                    font.bold: true
                }

                Text {
                    Layout.fillWidth: true
                    text: root.player ? (root.player.trackArtist || "Artista desconhecido") : "Abra o app para ouvir"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.foregroundColor
                    opacity: 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

            PlayerButton {
                objectName: "spotifyPrevious"
                symbol: ""
                label: "Faixa anterior"
                enabled: (root.player?.canControl && root.player?.canGoPrevious) ?? false
                onClicked: {
                    root.interacted()
                    root.player.previous()
                }
            }

            PlayerButton {
                objectName: "spotifyPlayPause"
                primary: true
                symbol: root.player?.isPlaying ? "" : ""
                label: root.player?.isPlaying ? "Pausar" : "Reproduzir"
                enabled: (root.player?.canControl && root.player?.canTogglePlaying) ?? false
                onClicked: {
                    root.interacted()
                    root.player.togglePlaying()
                }
            }

            PlayerButton {
                objectName: "spotifyNext"
                symbol: ""
                label: "Próxima faixa"
                enabled: (root.player?.canControl && root.player?.canGoNext) ?? false
                onClicked: {
                    root.interacted()
                    root.player.next()
                }
            }
        }
    }
}
