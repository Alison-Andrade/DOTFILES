pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root

    required property date today
    property date displayedMonth: new Date(today.getFullYear(), today.getMonth(), 1, 12)
    property date selectedDate: today
    readonly property var calendarLocale: Qt.locale("pt_BR")
    signal closeRequested()

    implicitWidth: 312
    implicitHeight: content.implicitHeight

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear()
            && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }

    function dateAt(index) {
        const first = new Date(displayedMonth.getFullYear(), displayedMonth.getMonth(), 1, 12)
        return new Date(first.getFullYear(), first.getMonth(), 1 - first.getDay() + index, 12)
    }

    function changeMonth(delta) {
        displayedMonth = new Date(displayedMonth.getFullYear(), displayedMonth.getMonth() + delta, 1, 12)
    }

    function selectDate(value) {
        selectedDate = value
        displayedMonth = new Date(value.getFullYear(), value.getMonth(), 1, 12)
    }

    function reset() {
        selectDate(today)
    }

    component CalendarButton: Rectangle {
        id: button
        property string text
        signal clicked()
        implicitWidth: Math.max(28, label.implicitWidth + 16)
        implicitHeight: 28
        radius: 4
        color: buttonArea.containsMouse ? Theme.hoverColor : "transparent"

        Text {
            id: label
            anchors.centerIn: parent
            text: button.text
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
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            CalendarButton {
                objectName: "calendarPreviousMonth"
                text: "‹"
                onClicked: root.changeMonth(-1)
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.calendarLocale.toString(root.displayedMonth, "MMMM yyyy")
                font.capitalization: Font.Capitalize
                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                font.bold: true
            }

            CalendarButton {
                objectName: "calendarNextMonth"
                text: "›"
                onClicked: root.changeMonth(1)
            }

            CalendarButton {
                objectName: "calendarClose"
                text: "×"
                onClicked: root.closeRequested()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.hoverColor
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 7
            columnSpacing: 4
            rowSpacing: 4

            Repeater {
                model: ["DOM", "SEG", "TER", "QUA", "QUI", "SEX", "SÁB"]

                Text {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 24
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: modelData
                    color: Theme.foregroundColor
                    opacity: 0.6
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                }
            }

            Repeater {
                model: 42

                Rectangle {
                    id: dayCell
                    required property int index
                    readonly property date day: root.dateAt(index)
                    readonly property bool currentMonth: day.getMonth() === root.displayedMonth.getMonth()
                    readonly property bool isToday: root.sameDay(day, root.today)
                    readonly property bool selected: root.sameDay(day, root.selectedDate)
                    readonly property var holiday: Holidays.holidayAt(day)
                    readonly property bool isHoliday: holiday !== null && !holiday.optional
                    objectName: "calendarDay" + index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 30
                    radius: 4
                    color: isToday ? Theme.accentColor
                        : dayArea.containsMouse || selected ? Theme.hoverColor : "transparent"
                    border.width: selected && !isToday ? 1 : 0
                    border.color: Theme.accentColor

                    Text {
                        anchors.centerIn: parent
                        text: dayCell.day.getDate()
                        color: dayCell.isToday ? Theme.backgroundColor
                            : dayCell.isHoliday ? Theme.dangerColor : Theme.foregroundColor
                        opacity: dayCell.currentMonth ? 1 : 0.35
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 1
                        font.bold: dayCell.isToday || dayCell.isHoliday
                    }

                    // Marcador de feriado (cheio = nacional, apagado = ponto facultativo)
                    Rectangle {
                        visible: dayCell.holiday !== null
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 3
                        width: 4
                        height: 4
                        radius: 2
                        color: dayCell.isToday ? Theme.backgroundColor : Theme.dangerColor
                        opacity: (dayCell.isHoliday ? 1 : 0.45) * (dayCell.currentMonth ? 1 : 0.35)
                    }

                    MouseArea {
                        id: dayArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectDate(dayCell.day)
                    }
                }
            }
        }

        Text {
            readonly property var holiday: Holidays.holidayAt(root.selectedDate)
            objectName: "calendarHolidayName"
            Layout.fillWidth: true
            // Espaço sempre reservado: sem feriado, mostra um espaço em branco (mantém a altura da linha)
            text: holiday ? holiday.name + (holiday.optional ? " (ponto facultativo)" : "") : " "
            elide: Text.ElideRight
            color: Theme.dangerColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
            font.bold: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: root.calendarLocale.toString(root.selectedDate, "dd 'de' MMMM 'de' yyyy")
                elide: Text.ElideRight
                color: Theme.foregroundColor
                opacity: 0.65
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 3
            }

            CalendarButton {
                objectName: "calendarToday"
                text: "Hoje"
                onClicked: root.reset()
            }
        }
    }
}
