import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

DsPopup {
    id: root
    width: 360
    implicitHeight: col.implicitHeight + Theme.baseSpacing
    padding: Theme.smSpacing
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property string pendingView: ""
    property string pendingAction: ""

    readonly property bool usePin: !!(dsController.loggedUser && dsController.loggedUser.has_pin)

    signal authenticated()

    onOpened: secretInput.input.forceActiveFocus()
    onClosed: secretInput.text = ""

    contentItem: Item {
        Column {
            id: col
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                width: parent.width
                text: accountName()
                fontSize: Theme.h2
                color: Theme.txtPrimaryColor
                elide: Text.ElideRight
            }

            DsLabel {
                width: parent.width
                text: root.usePin ? qsTr("Enter your PIN to leave the till")
                                  : qsTr("Enter your password to leave the till")
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
            }

            DsInputWithLabel {
                id: secretInput
                width: parent.width
                label: root.usePin ? qsTr("PIN") : qsTr("Password")
                isPasswordInput: true
                placeholderText: root.usePin ? qsTr("4 to 8 digits") : qsTr("Password")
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
                    text: qsTr("Continue")
                    enabled: !pinRequest.running && !passwordRequest.running
                    Layout.fillWidth: true
                    onClicked: root.confirm()
                }
            }
        }
    }

    Requests {
        id: pinRequest
        baseUrl: dsController.baseUrl
        path: "/fn/pin-login"
        method: "POST"
    }

    Requests {
        id: passwordRequest
        baseUrl: dsController.baseUrl
        path: "/api/v1/auth/tellers/login"
        method: "POST"
    }

    function ask(view, action) {
        pendingView = view || ""
        pendingAction = action || ""
        secretInput.text = ""
        secretInput.hasError = false
        open()
    }

    function accountName() {
        var user = dsController.loggedUser || {}
        if (!user.name)
            return qsTr("Account")
        return Utils.toSentenceCase(user.name)
    }

    function confirm() {
        var user = dsController.loggedUser || {}
        var secret = (secretInput.text || "").trim()
        if (usePin) {
            if (secret.length < 4 || secret.length > 8) {
                secretInput.hasError = true
                secretInput.errorString = qsTr("Enter the PIN for this account")
                return
            }
            pinRequest.clear()
            pinRequest.body = { identity: user.email || "", secret: secret }
            finish(pinRequest.send())
            return
        }

        if (secret.length < 8) {
            secretInput.hasError = true
            secretInput.errorString = qsTr("Enter the password for this account")
            return
        }
        passwordRequest.clear()
        passwordRequest.body = { identity: user.email || "", password: secret }
        finish(passwordRequest.send())
    }

    function finish(res) {
        var current = dsController.loggedUser || {}
        var user = res && res.data ? res.data.user : null
        if (!res || res.status !== 200 || !user || !user.id) {
            mainApp.toast.error(Utils.error(res))
            return
        }
        if (user.id !== current.id) {
            mainApp.toast.warning(qsTr("That does not match this account"))
            return
        }
        if (res.data.token)
            dsController.token = res.data.token
        close()
        authenticated()
    }
}
