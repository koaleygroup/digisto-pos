import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

Drawer {
    id: root
    edge: Qt.BottomEdge
    width: parent ? parent.width : mainApp.width
    height: Math.min(mainApp.height * 0.55, moreCol.implicitHeight + 2 * Theme.baseSpacing)
    modal: true
    interactive: true
    closePolicy: Drawer.CloseOnEscape | Drawer.CloseOnPressOutside

    signal menuSelected(var label)

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.baseSpacing
        // Only round the top when docked to bottom.
        Rectangle {
            width: parent.width
            height: parent.radius
            color: parent.color
            anchors.bottom: parent.bottom
        }
    }

    contentItem: Item {
        anchors.fill: parent

        Column {
            id: moreCol
            width: parent.width - 2 * Theme.baseSpacing
            spacing: Theme.xsSpacing
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Theme.smSpacing

            Rectangle {
                width: 40
                height: 4
                radius: 2
                color: Theme.baseAlt1Color
                anchors.horizontalCenter: parent.horizontalCenter
            }

            DsLabel {
                text: qsTr("More")
                fontSize: Theme.h2
                color: Theme.txtHintColor
                width: parent.width
            }

            Repeater {
                model: [
                    { label: "sales", title: qsTr("Sales & Reports"), iconType: IconType.chartBarPopular },
                    { label: "creditors", title: qsTr("Creditors & Credit"), iconType: IconType.userDollar },
                    { label: "settings", title: qsTr("Settings"), iconType: IconType.settings },
                    { label: "profile", title: qsTr("Profile"), iconType: IconType.userScreen }
                ]

                delegate: Rectangle {
                    width: moreCol.width
                    height: Theme.lgBtnHeight
                    radius: Theme.btnRadius
                    color: ma.pressed ? withOpacity(Theme.baseAlt1Color, 0.6)
                                      : ma.hovered ? withOpacity(Theme.baseAlt1Color, 0.8)
                                                   : (globalModels.currentSideBarMenu === modelData.label
                                                      ? Theme.baseAlt1Color : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.smSpacing
                        anchors.rightMargin: Theme.smSpacing
                        spacing: Theme.smSpacing

                        DsIcon {
                            iconType: modelData.iconType
                            iconSize: 22
                            iconColor: Theme.txtPrimaryColor
                            Layout.alignment: Qt.AlignVCenter
                        }

                        DsLabel {
                            text: modelData.title
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                        }

                        DsIcon {
                            iconType: IconType.chevronRight
                            iconSize: 18
                            iconColor: Theme.txtHintColor
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (modelData.label !== "profile")
                                globalModels.currentSideBarMenu = modelData.label
                            root.close()
                            root.menuSelected(modelData.label)
                        }
                    }
                }
            }
        }
    }
}
