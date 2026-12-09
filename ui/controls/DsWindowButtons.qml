import QtQuick
import app.digisto.modules

Row {
    id: root
    spacing: 0
    height: 32

    component WinButton: Item {
        id: btn
        width: 46
        height: root.height

        property string iconType: ""
        property bool closeButton: false
        signal clicked()

        Rectangle {
            anchors.fill: parent
            color: btn.closeButton && area.containsMouse ? Theme.dangerColor
                   : area.pressed ? withOpacity(Theme.baseAlt1Color, 0.6)
                   : area.containsMouse ? withOpacity(Theme.baseAlt1Color, 0.85)
                   : "transparent"
        }

        DsIcon {
            iconType: btn.iconType
            iconSize: 16
            iconColor: btn.closeButton && area.containsMouse ? "#ffffff" : Theme.txtPrimaryColor
            anchors.centerIn: parent
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onClicked: btn.clicked()
        }
    }

    WinButton {
        iconType: IconType.minus
        onClicked: mainApp.showMinimized()
    }

    WinButton {
        iconType: mainApp.visibility === Window.Maximized ? IconType.maximizeOff : IconType.maximize
        onClicked: mainApp.toggleMaximized()
    }

    WinButton {
        iconType: IconType.x
        closeButton: true
        onClicked: mainApp.close()
    }
}
