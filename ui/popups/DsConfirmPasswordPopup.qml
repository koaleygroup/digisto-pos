import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

DsPopup {
    id: root
    width: 380
    implicitHeight: col.implicitHeight + Theme.baseSpacing
    height: implicitHeight
    padding: Theme.smSpacing
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property string area: ""
    property string permissionModule: ""
    property string permissionAction: ""
    property var onOk: null
    property var onCancel: null
    property bool accepted: false

    onOpened: {
        accepted = false
        secretInput.text = ""
        secretInput.hasError = false
        secretInput.input.forceActiveFocus()
    }

    onClosed: {
        if (!accepted && onCancel)
            onCancel()
        onOk = null
        onCancel = null
    }

    contentItem: Item {
        Column {
            id: col
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                width: parent.width
                text: qsTr("Confirm to save")
                fontSize: Theme.h2
                color: Theme.txtPrimaryColor
            }

            DsLabel {
                width: parent.width
                text: qsTr("Enter your password to change %1.").arg(root.area)
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
            }

            DsInputWithLabel {
                id: secretInput
                width: parent.width
                label: qsTr("Password")
                isPasswordInput: true
                placeholderText: qsTr("Password")
                onTextAccepted: root.confirm()
            }

            RowLayout {
                width: parent.width
                spacing: Theme.smSpacing

                DsButton {
                    text: qsTr("Cancel")
                    bgColor: "transparent"
                    Layout.fillWidth: true
                    onClicked: root.close()
                }

                DsButton {
                    text: qsTr("Save")
                    enabled: !passwordRequest.running
                    Layout.fillWidth: true
                    onClicked: root.confirm()
                }
            }
        }
    }

    Requests {
        id: passwordRequest
        baseUrl: dsController.baseUrl
        path: "/api/v1/auth/tellers/login"
        method: "POST"
    }

    function ask(module, action, area, ok, cancel) {
        if (!dsPermissionManager.hasPermission(module, action)) {
            mainApp.toast.error(qsTr("You don't have permission to change %1.").arg(area))
            if (cancel)
                cancel()
            return
        }
        permissionModule = module
        permissionAction = action
        root.area = area
        onOk = ok
        onCancel = cancel
        open()
    }

    function confirm() {
        var user = dsController.loggedUser || {}
        var secret = (secretInput.text || "").trim()
        if (secret.length < 8) {
            secretInput.hasError = true
            secretInput.errorString = qsTr("Enter the password for this account")
            return
        }
        passwordRequest.clear()
        passwordRequest.body = {
            identity: user.email || "",
            password: secret
        }
        var res = passwordRequest.send()
        var current = dsController.loggedUser || {}
        var signedIn = res && res.data ? res.data.user : null
        if (!res || res.status !== 200 || !signedIn || !signedIn.id) {
            secretInput.hasError = true
            secretInput.errorString = qsTr("That password is not correct")
            return
        }
        if (signedIn.id !== current.id) {
            secretInput.hasError = true
            secretInput.errorString = qsTr("That does not match this account")
            return
        }
        if (!dsPermissionManager.hasPermission(permissionModule, permissionAction)) {
            mainApp.toast.error(qsTr("You don't have permission to change %1.").arg(area))
            close()
            return
        }
        if (res.data.token)
            dsController.token = res.data.token
        var done = onOk
        accepted = true
        close()
        if (done)
            done()
    }
}
