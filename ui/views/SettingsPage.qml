import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import app.digisto.modules

import "../controls"
import "settings"

DsPage {
    id: root
    title: qsTr("Admin")
    headerShown: false

    property string currentSettingsLabel: qsTr("General")
    property int consumedSerial: -1

    onCurrentSettingsLabelChanged: switchTo(currentSettingsLabel)

    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.smSpacing

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.lgBtnHeight
            Layout.leftMargin: Theme.baseSpacing
            Layout.rightMargin: Theme.baseSpacing
            Layout.topMargin: Theme.smSpacing
            spacing: Theme.smSpacing

            DsLabel {
                fontSize: Theme.h1
                color: Theme.txtHintColor
                text: root.title
                Layout.alignment: Qt.AlignVCenter
            }

            DsLabel {
                fontSize: Theme.h1
                color: Theme.txtHintColor
                text: qsTr("/")
                Layout.alignment: Qt.AlignVCenter
            }

            DsLabel {
                fontSize: Theme.h2
                color: Theme.txtPrimaryColor
                text: root.currentSettingsLabel
                Layout.alignment: Qt.AlignVCenter
            }

            Item {
                Layout.fillWidth: true
                height: 1
            }
        }

        StackView {
            id: settingsv
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: Theme.baseSpacing
            Layout.rightMargin: Theme.baseSpacing
            Layout.bottomMargin: Theme.baseSpacing
            initialItem: generalSettings
        }
    }

    Component {
        id: generalSettings
        DsGeneralSettings {}
    }

    function switchTo(title) {
        if (settingsv.depth > 0)
            settingsv.pop(null, StackView.Immediate)

        // Push new stack item
        switch(title) {
        case qsTr("Business"): {
            settingsv.push("qrc:/ui/views/settings/DsBusinessSettings.qml", StackView.Immediate)
            return
        }
        case qsTr("Payments"): {
            settingsv.push("qrc:/ui/views/settings/DsPaymentsSettings.qml", StackView.Immediate)
            return
        }
        case qsTr("Account"): {
            settingsv.push("qrc:/ui/views/settings/DsAccountSettings.qml", StackView.Immediate)
            return
        }

        default:
            settingsv.push(generalSettings, StackView.Immediate)
        }
    }

    Connections {
        target: globalModels
        function onPendingActionChanged() { consumeNav() }
    }

    Component.onCompleted: consumeNav()

    function consumeNav() {
        var action = globalModels.pendingAction
        if (!action || action.view !== "settings" || action.serial === consumedSerial)
            return false
        consumedSerial = action.serial
        if (!action.action)
            return true
        if (currentSettingsLabel === action.action)
            switchTo(action.action)
        else
            currentSettingsLabel = action.action
        return true
    }
}
