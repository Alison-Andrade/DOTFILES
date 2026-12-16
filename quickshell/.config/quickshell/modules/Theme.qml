pragma Singleton
import QtQuick

QtObject {
    property color backgroundColor: "#181818"
    property color foregroundColor: "#ffffff"
    property color accentColor: '#a06161'
    property color hoverColor: "#3a3a4a"
    property color dangerColor: "#f38ba8"

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 14
}