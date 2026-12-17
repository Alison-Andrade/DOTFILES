pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import "." as Modules

Item {
    id: root

    property bool expanded: false
    property bool pinned: false
    property bool calendarOpen: false
    property string mode: "calendar"
    readonly property var calendarLocale: Qt.locale("pt_BR")
    readonly property bool hovering: hoverHandler.hovered
    // O relógio aberto no calendário mostra as notificações: conta como lidas.
    readonly property bool showingNotifications: expanded && mode === "calendar"
    readonly property var bellGlyphs: ({
        bell: String.fromCodePoint(0xf009a),
        unread: String.fromCodePoint(0xf116b),
        dnd: String.fromCodePoint(0xf00a0)
    })
    readonly property real targetWidth: expanded ? expandedLoader.implicitWidth + 24 : collapsedRow.implicitWidth + 16
    readonly property real targetHeight: expanded ? expandedLoader.implicitHeight + 20 : 28

    implicitWidth: targetWidth
    implicitHeight: targetHeight
    clip: true

    HoverHandler { id: hoverHandler }

    onExpandedChanged: {
        if (!expanded) {
            root.pinned = false
            root.calendarOpen = false
            root.mode = "calendar"
        }
    }
    onModeChanged: root.calendarOpen = false
    onShowingNotificationsChanged: NotificationService.centerOpen = showingNotifications

    Behavior on implicitWidth {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    Behavior on implicitHeight {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    onHoveringChanged: {
        if (hovering) {
            collapseTimer.stop()
            root.expanded = true
        } else if (!root.pinned || root.mode === "wallpaper") {
            collapseTimer.start()
        }
    }

    Timer {
        id: collapseTimer
        interval: 250
        onTriggered: {
            if (!root.hovering && (!root.pinned || root.mode === "wallpaper")) root.expanded = false
        }
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.mode === "calendar" ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                // Direito liga e desliga o "não perturbe", menos em cima da faixa de notificações.
                const band = expandedLoader.item?.notificationBand ?? null
                if (!band?.visible || mouse.y < band.mapToItem(hoverArea, 0, 0).y) NotificationService.toggleDnd()
            } else if (root.mode === "calendar") {
                root.openCalendar()
            }
        }
    }

    focus: expanded
    Keys.onEscapePressed: root.expanded = false

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Here, not in the picker: the picker is unloaded when the menu closes, which would kill a
    // wallpaper.py still writing hyprpaper.conf.
    Process {
        id: wallpaperProc
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim()) console.warn(text.trim())
            }
        }
    }

    function applyWallpaper(path) {
        if (wallpaperProc.running) return
        wallpaperProc.command = ["python3", Quickshell.shellPath("modules/wallpaper.py"), path]
        wallpaperProc.running = true
    }

    function selectMode(newMode) {
        if (newMode === "calendar") {
            root.openCalendar()
            return
        }
        if (root.expanded && root.mode === newMode) {
            root.expanded = false
            return
        }
        collapseTimer.stop()
        root.mode = newMode
        root.pinned = true
        root.expanded = true
        root.forceActiveFocus()
    }

    // Atalho global: abre o relógio fixado, com as notificações, ou fecha se já estiver assim.
    function toggleNotifications() {
        if (root.expanded && root.pinned && root.mode === "calendar") root.expanded = false
        else root.openCalendar()
    }

    function openCalendar() {
        if (root.calendarOpen) return
        collapseTimer.stop()
        root.mode = "calendar"
        root.calendarOpen = true
        root.pinned = true
        root.expanded = true
        root.forceActiveFocus()
    }

    // --- ESTADO RECOLHIDO ---
    RowLayout {
        id: collapsedRow
        anchors.centerIn: parent
        spacing: 6
        opacity: root.expanded ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 100 } }
        
        Modules.Clock {}

        // Aparece quando há notificações guardadas; em destaque se alguma não foi lida.
        Text {
            visible: NotificationService.dnd || NotificationService.count > 0
            text: NotificationService.dnd ? root.bellGlyphs.dnd
                : NotificationService.unread > 0 ? root.bellGlyphs.unread : root.bellGlyphs.bell
            color: NotificationService.unread > 0 && !NotificationService.dnd
                ? Theme.accentColor : Theme.foregroundColor
            opacity: NotificationService.dnd ? 0.6 : 1
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }
    }

    // Por cima do relógio (que tem o próprio clique): esquerdo abre o calendário,
    // direito liga e desliga o "não perturbe".
    MouseArea {
        objectName: "clockOpenCalendar"
        anchors.fill: collapsedRow
        enabled: !root.expanded
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) NotificationService.toggleDnd()
            else root.openCalendar()
        }
    }

    // --- ESTADO EXPANDIDO ---
    // Carregado só aberto e durante o fade de saída: fechado, nada disto ocupa memória.
    Loader {
        id: expandedLoader
        anchors.centerIn: parent
        active: root.expanded || opacity > 0
        opacity: root.expanded ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 100 } }

        sourceComponent: ColumnLayout {
            // Para o clique direito no relógio saber onde fica a faixa de notificações.
            readonly property Item notificationBand: notificationColumn
            spacing: 8

            Text {
                visible: root.mode === "wallpaper"
                Layout.fillWidth: true
                text: "Selecionar wallpaper"
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                font.bold: true
            }

            // Loaded only while open: see WallpaperPicker.previews.
            Loader {
                active: root.mode === "wallpaper"
                visible: active
                Layout.preferredWidth: 312
                Layout.preferredHeight: 210

                sourceComponent: Modules.WallpaperPicker {
                    busy: wallpaperProc.running
                    onWallpaperChosen: path => root.applyWallpaper(path)
                }
            }

            RowLayout {
                spacing: 16
                visible: root.mode === "calendar"

                ColumnLayout {
                    Layout.preferredWidth: 208
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 14

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "hh:mm")
                        color: Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize + 14
                        font.bold: true
                    }

                    Modules.SpotifyControls {
                        Layout.fillWidth: true
                        onOpenRequested: {
                            collapseTimer.stop()
                            root.expanded = false
                        }
                        onInteracted: {
                            collapseTimer.stop()
                            root.pinned = true
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    Layout.topMargin: 4
                    Layout.bottomMargin: 4
                    color: Theme.hoverColor
                }

                Modules.MonthCalendar {
                    id: monthCalendar
                    objectName: "clockMonthCalendar"
                    today: clock.date
                    visible: root.calendarOpen
                    Layout.preferredWidth: 312
                    Layout.alignment: Qt.AlignVCenter
                    // Sempre abre no mês atual.
                    onVisibleChanged: if (visible) reset()
                    onCloseRequested: root.expanded = false
                }

                Item {
                    visible: !root.calendarOpen
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: calendarLayout.implicitWidth
                    implicitHeight: calendarLayout.implicitHeight

                    RowLayout {
                        id: calendarLayout

                        spacing: 10

                        Repeater {
                            model: 5

                            delegate: ColumnLayout {
                                id: dayCol
                                required property int index

                                readonly property date dayDate: {
                                    const d = new Date(clock.date)
                                    d.setDate(d.getDate() + (index - 2))
                                    return d
                                }
                                readonly property bool isToday: index === 2
                                readonly property var holiday: Modules.Holidays.holidayAt(dayDate)
                                readonly property bool isHoliday: holiday !== null && !holiday.optional

                                spacing: 4

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.calendarLocale.toString(dayCol.dayDate, "ddd").replace(".", "").toUpperCase()
                                    color: dayCol.isToday ? Theme.foregroundColor : Theme.hoverColor
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 3
                                    font.bold: dayCol.isToday
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    radius: 10
                                    color: dayCol.isToday ? Theme.accentColor : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: dayCol.dayDate.getDate()
                                        color: dayCol.isToday ? Theme.backgroundColor
                                            : dayCol.isHoliday ? Theme.dangerColor : Theme.foregroundColor
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 2
                                        font.bold: dayCol.isToday || dayCol.isHoliday
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: calendarArea
                        objectName: "clockPreviewCalendar"

                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        anchors.fill: parent

                        onClicked: {
                            root.openCalendar()
                        }
                    }
                }
            }

            // --- NOTIFICAÇÕES ---
            ColumnLayout {
                id: notificationColumn
                visible: root.mode === "calendar"
                    && (NotificationService.count > 0 || NotificationService.dnd)
                Layout.fillWidth: true
                Layout.preferredWidth: 400
                Layout.topMargin: 4
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.hoverColor
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "Notificações" + (NotificationService.count > 0 ? " · " + NotificationService.count : "")
                        color: Theme.foregroundColor
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 1
                        font.bold: true
                    }

                    Modules.MenuButton {
                        text: "Não perturbe"
                        selected: NotificationService.dnd
                        onClicked: NotificationService.toggleDnd()
                    }

                    Modules.MenuButton {
                        text: "Limpar"
                        enabled: NotificationService.count > 0
                        onClicked: NotificationService.clearAll()
                    }
                }

                ListView {
                    id: notificationList
                    objectName: "clockNotificationList"
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, 300)
                    visible: count > 0
                    spacing: 6
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: Controls.ScrollBar { }

                    model: ScriptModel {
                        values: NotificationService.history
                    }

                    delegate: Modules.NotificationCard {
                        id: notificationCard
                        required property var modelData
                        notification: modelData
                        width: notificationList.width
                        // Abrir o app pela ação padrão fecha o relógio.
                        onActivated: if (notificationCard.defaultAction) root.expanded = false
                    }

                    remove: Transition {
                        NumberAnimation { property: "opacity"; to: 0; duration: 120 }
                    }
                    displaced: Transition {
                        NumberAnimation { property: "y"; duration: 160; easing.type: Easing.OutCubic }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: NotificationService.count === 0
                    text: "Não perturbe ativo: os popups estão pausados."
                    wrapMode: Text.WordWrap
                    color: Theme.foregroundColor
                    opacity: 0.65
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                }
            }
        }
    }
}
