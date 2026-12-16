pragma Singleton

import QtQuick

QtObject {
    property bool active: false

    function toggle() {
        active = !active
    }
}
