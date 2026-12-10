import QtQuick
import QtQuick.Dialogs
import Qt.labs.platform
import QtQuick.Controls.Basic
import app.digisto.modules

import "../../controls"
import "../../popups"
import "../../js/main.js" as Djs

DsPage {
    id: loginPage
    title: qsTr("Login Page")
    headerShown: false

    required property var stack

    property string mode: "home"
    property var remembered: ({})
    property bool allowSignup: false
    property bool needsSetup: false

    Item {
        width: 420
        height: Math.min(parent.height - Theme.xlSpacing, col.height + 2 * Theme.baseSpacing)
        anchors.centerIn: parent

        Flickable {
            anchors.fill: parent
            contentHeight: col.height
            clip: true

            Column {
                id: col
                width: parent.width - 2 * Theme.baseSpacing
                spacing: Theme.xsSpacing
                anchors.horizontalCenter: parent.horizontalCenter

                Image {
                    height: 50
                    source: "qrc:/assets/imgs/logo-nobg.png"
                    fillMode: Image.PreserveAspectFit
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                DsLabel {
                    topPadding: Theme.baseSpacing
                    bottomPadding: Theme.smSpacing
                    text: loginPage.mode === "setup" ? qsTr("Create the owner")
                          : loginPage.mode === "admin" ? qsTr("Admin sign in")
                          : loginPage.mode === "staff" ? qsTr("Staff sign in")
                          : loginPage.mode === "continue" ? qsTr("Continue as %1").arg(loginPage.remembered.name || qsTr("you"))
                          : qsTr("Sign in")
                    fontSize: Theme.h2
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Column {
                    width: parent.width
                    spacing: Theme.xsSpacing
                    visible: loginPage.mode === "home"

                    DsButton {
                        visible: !!loginPage.remembered.email
                        width: parent.width
                        text: qsTr("Continue as %1").arg(loginPage.remembered.name || loginPage.remembered.email)
                        onClicked: loginPage.mode = "continue"
                    }

                    Item {
                        visible: !!loginPage.remembered.email
                        width: parent.width
                        height: Theme.lgBtnHeight

                        DsLabel {
                            anchors.centerIn: parent
                            color: Theme.txtHintColor
                            fontSize: Theme.smFontSize
                            text: qsTr("-- OR --")
                        }
                    }

                    DsButton {
                        width: parent.width
                        text: qsTr("Sign in as Staff")
                        onClicked: loginPage.openIdentity("staff")
                    }

                    DsButton {
                        width: parent.width
                        text: qsTr("Sign in as Admin")
                        onClicked: loginPage.openIdentity("admin")
                    }
                }

                Column {
                    width: parent.width
                    spacing: Theme.xsSpacing
                    visible: loginPage.mode === "staff" || loginPage.mode === "admin"
                             || loginPage.mode === "continue" || loginPage.mode === "setup"

                    DsInputWithLabel {
                        id: nameinput
                        width: parent.width
                        visible: loginPage.mode === "setup"
                        label: qsTr("Full name")
                        input.placeholderText: qsTr("Alex Manager")
                        onTextAccepted: loginPage.submitPage()
                    }

                    DsLabel {
                        visible: loginPage.mode === "continue"
                        width: parent.width
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.txtHintColor
                        text: loginPage.remembered.email || ""
                    }

                    DsInputWithLabel {
                        id: emailinput
                        width: parent.width
                        visible: loginPage.mode === "staff" || loginPage.mode === "admin" || loginPage.mode === "setup"
                        mandatory: true
                        label: qsTr("Email/Username")
                        errorString: qsTr("Invalid email or username")
                        input.placeholderText: qsTr("user@example.com")
                        onTextAccepted: loginPage.submitPage()
                    }

                    DsInputWithLabel {
                        id: passwordinput
                        width: parent.width
                        mandatory: true
                        isPasswordInput: true
                        label: qsTr("PIN or password")
                        input.placeholderText: qsTr("PIN or password")
                        errorString: qsTr("Empty or short password")
                        onTextAccepted: loginPage.submitPage()
                    }
                }

                DsLabel {
                    visible: loginPage.mode === "staff" || loginPage.mode === "admin" || loginPage.mode === "continue"
                    fontSize: Theme.smFontSize
                    text: qsTr("Forgot password?")

                    MouseArea {
                        anchors.fill: parent
                        onClicked: stack.push("qrc:/ui/views/auth/PasswordReset.qml", { stack: navigationStack })
                    }
                }

                Item { height: 1; width: 1 }

                DsButton {
                    busy: loginrequest.running || setupRequest.running
                    height: Theme.lgBtnHeight
                    fontSize: Theme.xlFontSize
                    width: parent.width
                    visible: loginPage.mode !== "home"
                    text: loginPage.mode === "setup" ? qsTr("Create owner") : qsTr("Login")
                    onClicked: loginPage.submitPage()
                }

                DsLabel {
                    visible: loginPage.mode !== "home" && !loginPage.needsSetup
                    fontSize: Theme.smFontSize
                    text: qsTr("Back")
                    height: Theme.btnHeight
                    width: parent.width
                    horizontalAlignment: DsLabel.AlignHCenter
                    verticalAlignment: DsLabel.AlignVCenter

                    MouseArea {
                        anchors.fill: parent
                        onClicked: loginPage.mode = "home"
                    }
                }

                DsLabel {
                    visible: loginPage.allowSignup && loginPage.mode !== "setup"
                    fontSize: Theme.smFontSize
                    text: qsTr("Sign up instead")
                    height: Theme.btnHeight
                    width: parent.width
                    horizontalAlignment: DsLabel.AlignHCenter
                    verticalAlignment: DsLabel.AlignVCenter

                    MouseArea {
                        anchors.fill: parent
                        onClicked: navigationStack.push("qrc:/ui/views/auth/CreateAccount.qml", { stack: navigationStack })
                    }
                }
            }
        }
    }

    Requests {
        id: loginrequest
        baseUrl: dsController.baseUrl
        path: "/api/v1/auth/tellers/login"
        method: "POST"
    }

    Requests {
        id: pinRequest
        baseUrl: dsController.baseUrl
        path: "/fn/pin-login"
        method: "POST"
    }

    Requests {
        id: statusRequest
        baseUrl: dsController.baseUrl
        method: "GET"
        path: "/fn/setup-status"
    }

    Requests {
        id: setupRequest
        baseUrl: dsController.baseUrl
        method: "POST"
        path: "/fn/setup"
    }

    DsMessageBox {
        id: messageBox
        x: (loginPage.width - width) / 2
        y: (loginPage.height - height) / 2

        function showMessage(title, info) {
            messageBox.title = title
            messageBox.info = info
            messageBox.open()
        }
    }

    Component.onCompleted: loadStatus()

    function loadRemembered() {
        var saved = dsController.getValue("lastSignedIn", "json")
        loginPage.remembered = (saved && saved.email) ? saved : {}
    }

    function loadStatus() {
        loadRemembered()
        statusRequest.clear()
        var res = statusRequest.send()
        if (res.status === 200 && res.data) {
            loginPage.needsSetup = !!res.data.needs_setup
            loginPage.allowSignup = !!res.data.allow_self_signup
        }
        loginPage.mode = loginPage.needsSetup ? "setup" : "home"
    }

    function openIdentity(nextMode) {
        emailinput.input.clear()
        passwordinput.input.clear()
        loginPage.mode = nextMode
    }

    function rememberUser(user) {
        if (!user || !user.email)
            return
        var saved = {
            name: user.name || "",
            email: user.email,
            role: user.role || ""
        }
        dsController.setValueJSON("lastSignedIn", "json", saved)
        loginPage.remembered = saved
    }

    function acceptSession(payload) {
        var token = payload.token
        var user = payload.user || {}
        if (!token || !user.id) {
            messageBox.showMessage(qsTr("Login Failed"), qsTr("Unexpected login response from server."))
            return
        }
        if (!user.email)
            user.email = emailinput.input.text.trim()
        rememberUser(user)
        dsController.token = token
        dsController.loggedUser = user
        dsController.organization = {}
        dsController.workspaceId = ""
        clearInputs()
        if (user.reset_password_on_login) {
            toast.success(qsTr("Before you go, you are required to set a new password!"))
            mandatoryResetPassword()
        } else {
            dsController.isLoggedIn = Djs.checkIfLoggedIn()
            toast.success(qsTr("Login Success!"))
        }
    }

    function submitPage() {
        if (mode === "home")
            return
        if (mode === "setup")
            createOwner()
        else
            signIn()
    }

    function createOwner() {
        setupRequest.clear()
        setupRequest.body = {
            name: nameinput.input.text.trim(),
            email: emailinput.input.text.trim(),
            password: passwordinput.input.text
        }
        var res = setupRequest.send()
        if (res.status === 200) {
            toast.success(qsTr("Owner created. Sign in with the email and password."))
            loginPage.needsSetup = false
            loginPage.mode = "admin"
        } else {
            messageBox.showMessage(qsTr("Setup failed"), Utils.error(res))
        }
    }

    function signIn() {
        if (loginPage.mode === "continue")
            emailinput.input.text = loginPage.remembered.email || ""
        var identity = emailinput.input.text.trim()
        var password = passwordinput.input.text.trim()

        if (!/^\w+([\.-]?\w+)*@\w+([\.-]?\w+)*(\.\w{2,3})+$/.test(identity) || identity.length < 4) {
            emailinput.hasError = true
            return
        }

        if (password.length < 4) {
            passwordinput.hasError = true
            passwordinput.errorString = qsTr("Enter a PIN or password")
            return
        }

        loginrequest.clear()
        loginrequest.body = { identity: identity, password: password }
        var res = loginrequest.send()
        if (res.status === 200) {
            finishSignIn(res.data || {})
            return
        }

        if (password.length <= 8) {
            pinRequest.clear()
            pinRequest.body = { identity: identity, secret: password }
            var pinRes = pinRequest.send()
            if (pinRes.status === 200) {
                finishSignIn(pinRes.data || {})
                return
            }
            if (pinRes.status === 403) {
                messageBox.showMessage(qsTr("Login Failed"), Utils.error(pinRes))
                return
            }
        }

        messageBox.showMessage(qsTr("Login Failed"), Utils.error(res))
    }

    function finishSignIn(payload) {
        var user = payload.user || {}
        if (user.active === false || user.active === 0) {
            messageBox.showMessage(qsTr("Login Failed"), qsTr("This account is on hold. Contact an admin."))
            return
        }
        acceptSession(payload)
    }

    function clearInputs() {
        emailinput.input.clear()
        passwordinput.input.clear()
    }

    function mandatoryResetPassword() {
        stack.pop()
        stack.push("qrc:/ui/views/auth/ChangePassword.qml",
                   { stack: navigationStack }, StackView.Immediate)
    }
}
