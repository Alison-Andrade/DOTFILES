import QtQuick
import QtQuick.Layouts
import Quickshell
import "." as Modules

Item {
    id: root

    property string activeModule: ""
    signal requestToggle(string name)

    property int collapsedWidth: 90
    property int collapsedHeight: 28
    property int expandedWidth: 520
    property int expandedHeight: 280

    readonly property bool opened: activeModule !== ""

    readonly property real desiredWidth:  opened ? expandedWidth  : collapsedWidth
    readonly property real desiredHeight: opened ? expandedHeight : collapsedHeight

    implicitHeight: desiredHeight
    implicitWidth: desiredWidth

    Modules.Clock {
        anchors.centerIn: parent
        visible: !root.opened
        opacity: root.opened ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 120 } }
        onActivated: root.requestToggle("clock")
    }
}