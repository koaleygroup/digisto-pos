import QtQuick

// Border grips for a frameless window. The middle of this item does not take clicks.
Item {
    id: root
    anchors.fill: parent
    visible: !dsController.systemWindowBorder && mainApp.visibility !== Window.Maximized

    readonly property int grip: 6

    MouseArea {
        height: root.grip
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        cursorShape: Qt.SizeVerCursor
        onPressed: mainApp.beginWindowResize(Qt.TopEdge)
    }

    MouseArea {
        height: root.grip
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        cursorShape: Qt.SizeVerCursor
        onPressed: mainApp.beginWindowResize(Qt.BottomEdge)
    }

    MouseArea {
        width: root.grip
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        cursorShape: Qt.SizeHorCursor
        onPressed: mainApp.beginWindowResize(Qt.LeftEdge)
    }

    MouseArea {
        width: root.grip
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        cursorShape: Qt.SizeHorCursor
        onPressed: mainApp.beginWindowResize(Qt.RightEdge)
    }

    MouseArea {
        width: root.grip * 2
        height: root.grip * 2
        anchors.left: parent.left
        anchors.top: parent.top
        cursorShape: Qt.SizeFDiagCursor
        onPressed: mainApp.beginWindowResize(Qt.LeftEdge | Qt.TopEdge)
    }

    MouseArea {
        width: root.grip * 2
        height: root.grip * 2
        anchors.right: parent.right
        anchors.top: parent.top
        cursorShape: Qt.SizeBDiagCursor
        onPressed: mainApp.beginWindowResize(Qt.RightEdge | Qt.TopEdge)
    }

    MouseArea {
        width: root.grip * 2
        height: root.grip * 2
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        cursorShape: Qt.SizeBDiagCursor
        onPressed: mainApp.beginWindowResize(Qt.LeftEdge | Qt.BottomEdge)
    }

    MouseArea {
        width: root.grip * 2
        height: root.grip * 2
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        cursorShape: Qt.SizeFDiagCursor
        onPressed: mainApp.beginWindowResize(Qt.RightEdge | Qt.BottomEdge)
    }
}
