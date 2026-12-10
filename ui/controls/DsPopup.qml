import QtQuick
import QtQuick.Controls.Basic
import app.digisto.modules

import "../controls"

Popup {
    id: root
    implicitWidth: 200
    implicitHeight: 100
    // Coordinates are relative to the popup's parent. mapToItem is not safe
    // here: the binding runs before the popup is in a window, which left it at 0,0.
    x: centeredOn(parent ? parent.width : 0, mainApp ? mainApp.width : 0, width)
    y: centeredOn(parent ? parent.height : 0, mainApp ? mainApp.height : 0, height)
    closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape

    property alias radius: bg.radius
    property alias backgroundColor: bg.color
    property alias borderColor: bg.borderColor
    property alias borderWidth: bg.borderWidth
    property bool closeDelayElapsed: true

    onClosed: {
        closeDelayElapsed = false;
        timer.start()
    }

    Timer {
        id: timer
        interval: 500
        repeat: false
        running: false
        onTriggered: closeDelayElapsed=true
    }

    background: Rectangle {
        id: bg
        property real borderWidth: 0
        property string borderColor: "#000"

        color: Theme.bodyColor
        radius: Theme.btnRadius
        border.color: borderColor
        border.width: borderWidth
    }

    function centeredOn(hostSize, windowSize, itemSize) {
        var space = hostSize > 0 ? hostSize : windowSize
        if (space <= 0 || itemSize <= 0)
            return 0
        return Math.round((space - itemSize) / 2)
    }
}
