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
                checked: dsController.checkUpdatesOnBoot
                Layout.alignment: Qt.AlignVCenter

                onCheckedChanged: {
                    dsController.checkUpdatesOnBoot = checked
                    dsController.setValue("checkUpdatesOnBoot", "bool", checked)
                }
            }
        }

        RowLayout {
            width: parent.width

            DsLabel {
                text: qsTr("Include beta / pre-release builds")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            DsSwitch {
                checked: dsController.includeBetaUpdates
                Layout.alignment: Qt.AlignVCenter

                onCheckedChanged: {
                    dsController.includeBetaUpdates = checked
                    dsController.setValue("includeBetaUpdates", "bool", checked)
                }
            }
        }

        RowLayout {
            width: parent.width

            DsLabel {
                text: qsTr("Version %1").arg(appUpdater.currentVersion || Qt.application.version || "0.0.0")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            DsButton {
                text: qsTr("Check for Updates")
                busy: appUpdater.checking
                enabled: !appUpdater.checking && !appUpdater.downloading
                Layout.alignment: Qt.AlignVCenter

                onClicked: appUpdater.checkForUpdates(dsController.includeBetaUpdates, false)
            }
        }

        DsLabel {
            visible: !!appUpdater.statusMessage
            width: parent.width
            text: appUpdater.statusMessage
            fontSize: Theme.smFontSize
            color: Theme.txtHintColor
            wrapMode: Text.WordWrap
        }
    }
}
