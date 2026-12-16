import Quickshell
import QtQuick
import "."

Text {
    id: root

    signal activated()
    property bool highlighterd: false

    property bool showDate: false
    property string format: "hh:mm"
    property string dateFormat: "dddd, dd MMMM yyyy (hh:mm)"

    color: Theme.foregroundColor
    font.pixelSize: Theme.fontSize
    font.family: Theme.fontFamily
    font.weight: Font.Bold
    text: showDate ? "󰃰 " + Qt.formatDateTime(clock.date, root.dateFormat): " " + Qt.formatTime(clock.date, root.format)

    SystemClock {
        id: clock
        
        precision: SystemClock.Minutes
    }

    MouseArea {
        id: clockArea
        anchors.fill: parent
        hoverEnabled:true
        cursorShape: Qt.PointingHandCursor

        onClicked: root.showDate = !root.showDate
    }
}