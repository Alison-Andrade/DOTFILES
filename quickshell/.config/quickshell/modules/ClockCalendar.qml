pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import "." as Modules

Item {
    id: root

    property bool expanded: false
    property bool pinned: false
    property bool calendarOpen: false
    property string mode: "calendar"
    readonly property var calendarLocale: Qt.locale("pt_BR")
    readonly property bool hovering: hoverHandler.hovered
    readonly property real targetWidth: expanded ? expandedColumn.implicitWidth + 24 : collapsedRow.implicitWidth + 16
    readonly property real targetHeight: expanded ? expandedColumn.implicitHeight + 20 : 28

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
        cursorShape: root.mode === "calendar" ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (root.mode === "calendar") root.openCalendar()
        }
    }

    focus: expanded
    Keys.onEscapePressed: root.expanded = false

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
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

    function openCalendar() {
        if (root.calendarOpen) return
        collapseTimer.stop()
        root.mode = "calendar"
        monthCalendar.reset()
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
        
        Modules.Clock {
            MouseArea {
                objectName: "clockOpenCalendar"
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openCalendar()
            }
        }
    }

    // --- ESTADO EXPANDIDO ---
    ColumnLayout {
        id: expandedColumn
        anchors.centerIn: parent
        spacing: 8
        opacity: root.expanded ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 100 } }

        Text {
            visible: root.mode === "wallpaper"
            Layout.fillWidth: true
            text: "Selecionar wallpaper"
            color: Theme.foregroundColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.bold: true
        }

        Modules.WallpaperPicker {
            visible: root.mode === "wallpaper"
            Layout.preferredWidth: 312
            Layout.preferredHeight: 210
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
    }
}
