import QtQuick
import QtQuick.Layouts
import app.digisto.modules

Item {
    id: root
    implicitHeight: Theme.lgBtnHeight
    implicitWidth: Theme.lgBtnHeight

    property string label: ""
    property string title: ""
    property string iconType: IconType.point
    property bool isActive: false

    signal clicked()

    Rectangle {
        anchors.fill: parent
        radius: Theme.btnRadius
        color: root.isActive ? Theme.baseAlt1Color
                             : (ma.pressed ? withOpacity(Theme.baseAlt1Color, 0.6)
                                           : ma.hovered ? withOpacity(Theme.baseAlt1Color, 0.8)
                                                        : "transparent")

        Rectangle {
            visible: root.isActive
            width: Math.min(parent.width * 0.4, 28)
            height: Theme.btnRadius
            radius: height / 2
            color: Theme.primaryColor
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 2
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 2

        DsIcon {
            iconType: root.iconType
            iconSize: 22
            iconColor: root.isActive ? Theme.txtPrimaryColor
                                     : withOpacity(Theme.txtPrimaryColor, 0.65)
            Layout.alignment: Qt.AlignHCenter
        }

        DsLabel {
            text: root.title
            fontSize: Theme.xsFontSize
            color: root.isActive ? Theme.txtPrimaryColor
                                 : withOpacity(Theme.txtPrimaryColor, 0.65)
            Layout.alignment: Qt.AlignHCenter
            elide: DsLabel.ElideRight
            horizontalAlignment: DsLabel.AlignHCenter
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
