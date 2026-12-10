import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../../controls"

DsSettingsStackPage {
    id: root
    title: qsTr("General")

    DsSettingsCard {
        width: root.width
        title: qsTr("Appearance")
        desc: qsTr("Theme, and how the window opens.")

        RowLayout {
            width: parent.width

            DsLabel {
                text: qsTr("Enable Dark Theme")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
            }

            DsSwitch {
                checked: dsController.isDarkTheme
                Layout.alignment: Qt.AlignVCenter

                onCheckedChanged: {
                    dsController.isDarkTheme = checked
                    dsController.setValue("isDarkTheme", "bool", checked)
                }
            }
        }

        RowLayout {
            width: parent.width

            DsLabel {
                text: qsTr("Start the window maximized")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            DsSwitch {
                checked: dsController.startWindowMaximized
                Layout.alignment: Qt.AlignVCenter

                onCheckedChanged: {
                    dsController.startWindowMaximized = checked
                    dsController.setValue("startWindowMaximized", "bool", checked)
                }
            }
        }

        RowLayout {
            width: parent.width

            DsLabel {
                text: qsTr("Use the system window border")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            DsSwitch {
                checked: dsController.systemWindowBorder
                Layout.alignment: Qt.AlignVCenter

                onCheckedChanged: {
                    dsController.systemWindowBorder = checked
                    dsController.setValue("systemWindowBorder", "bool", checked)
                }
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("App Updates")
        desc: qsTr("Keeping up with the latest version released.")

        RowLayout {
            width: parent.width

            DsLabel {
                text: qsTr("Always check for updates on boot")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            DsSwitch {
                checked: true
                bgColor: Theme.bodyColor
                Layout.alignment: Qt.AlignVCenter
            }
        }

        RowLayout {
            width: parent.width

            DsLabel {
                text: qsTr("Version %1").arg(Qt.application.version || "0.3.0")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            DsButton {
                text: qsTr("Check for Updates")
                Layout.alignment: Qt.AlignVCenter

                onClicked: toast.warning("Oops, this feature is not implemented yet!")
            }
        }
    }
}
