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

    property string mode: "roster"
    property var selectedStaff: ({})
    property bool allowSignup: false
    property bool needsSetup: false

    ListModel { id: rosterModel }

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
                          : loginPage.mode === "email" ? qsTr("Owner sign in")
                          : loginPage.mode === "secret" ? (loginPage.selectedStaff.name || qsTr("Sign in"))
                          : qsTr("Who is signing in?")
                    fontSize: Theme.h2
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Column {
                    width: parent.width
                    spacing: Theme.xsSpacing
                    visible: loginPage.mode === "roster"

                    Repeater {
                        model: rosterModel
                        delegate: Item {
                            width: col.width
                            height: model.header ? Theme.btnHeight : Theme.lgBtnHeight

                            DsLabel {
                                visible: model.header
                                text: model.title
                                fontSize: Theme.baseFontSize
                                color: Theme.txtHintColor
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            DsButton {
                                visible: !model.header
                                width: parent.width
                                text: model.title
                                onClicked: loginPage.pickStaff(model.staffId, model.title, model.hasPin)
                            }
                        }
                    }

                    DsLabel {
                        visible: rosterModel.count === 0
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: qsTr("No staff yet. Create the owner to start.")
                        color: Theme.txtHintColor
                    }
                }

                Column {
                    width: parent.width
                    spacing: Theme.xsSpacing
                    visible: loginPage.mode === "secret" || loginPage.mode === "email" || loginPage.mode === "setup"

                    DsInputWithLabel {
                        id: nameinput
                        width: parent.width
                        visible: loginPage.mode === "setup"
                        label: qsTr("Full name")
                        input.placeholderText: qsTr("Alex Manager")
                    }

                    DsInputWithLabel {
                        id: emailinput
                        width: parent.width
                        visible: loginPage.mode === "email" || loginPage.mode === "setup"
                        mandatory: true
                        label: qsTr("Email/Username")
                        errorString: qsTr("Invalid email or username")
                        input.placeholderText: qsTr("user@example.com")
                    }

                    DsInputWithLabel {
                        id: passwordinput
                        width: parent.width
                        mandatory: true
                        isPasswordInput: true
                        label: loginPage.mode === "secret" && loginPage.selectedStaff.hasPin
                               ? qsTr("PIN")
                               : qsTr("Password")
                        input.placeholderText: loginPage.mode === "secret" && loginPage.selectedStaff.hasPin
                                               ? qsTr("PIN")
                                               : qsTr("********")
                        errorString: qsTr("Empty or short password")
                    }
                }

                DsLabel {
                    visible: loginPage.mode === "email"
                    fontSize: Theme.smFontSize
                    text: qsTr("Forgot password?")

                    MouseArea {
                        anchors.fill: parent
                        onClicked: stack.push("qrc:/ui/views/auth/PasswordReset.qml", { stack: navigationStack })
                    }
                }

                Item { height: 1; width: 1 }

                DsButton {
                    busy: loginrequest.running || rosterRequest.running || setupRequest.running
                    height: Theme.lgBtnHeight
                    fontSize: Theme.xlFontSize
                    width: parent.width
                    text: loginPage.mode === "setup" ? qsTr("Create owner")
                          : loginPage.mode === "roster" ? qsTr("Refresh")
                          : qsTr("Login")
                    onClicked: {
                        if (loginPage.mode === "setup")
                            createOwner()
                        else if (loginPage.mode === "email")
                            signIn()
                        else if (loginPage.mode === "secret")
                            signInStaff()
                        else
                            loadRoster()
                    }
                }

                DsLabel {
                    visible: loginPage.mode !== "email"
                    fontSize: Theme.smFontSize
                    text: qsTr("Owner sign in")
                    height: Theme.btnHeight
                    width: parent.width
                    horizontalAlignment: DsLabel.AlignHCenter
                    verticalAlignment: DsLabel.AlignVCenter

                    MouseArea {
                        anchors.fill: parent
                        onClicked: loginPage.mode = "email"
                    }
                }

                DsLabel {
                    visible: loginPage.mode !== "roster" && !loginPage.needsSetup
                    fontSize: Theme.smFontSize
                    text: qsTr("Back to staff")
                    height: Theme.btnHeight
                    width: parent.width
                    horizontalAlignment: DsLabel.AlignHCenter
                    verticalAlignment: DsLabel.AlignVCenter

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            loginPage.mode = "roster"
                            loadRoster()
                        }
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
        id: rosterRequest
        baseUrl: dsController.baseUrl
        method: "GET"
    }

    Requests {
        id: setupRequest
        baseUrl: dsController.baseUrl
        method: "POST"
        path: "/fn/setup"
    }

    Requests {
        id: staffLoginRequest
        baseUrl: dsController.baseUrl
        method: "POST"
        path: "/fn/staff-login"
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

    function roleGroup(role) {
        if (role === "admin" || role === "manager")
            return qsTr("Manager")
        if (role === "stock_manager")
            return qsTr("Stock")
        return qsTr("Teller")
    }

    function loadStatus() {
        rosterRequest.clear()
        rosterRequest.path = "/fn/setup-status"
        rosterRequest.method = "GET"
        var res = rosterRequest.send()
        if (res.status === 200 && res.data) {
            loginPage.needsSetup = !!res.data.needs_setup
            loginPage.allowSignup = !!res.data.allow_self_signup
        }
        if (loginPage.needsSetup)
            loginPage.mode = "setup"
        else
            loadRoster()
    }

    function loadRoster() {
        rosterRequest.clear()
        rosterRequest.path = "/fn/staff-roster"
        rosterRequest.method = "GET"
        var res = rosterRequest.send()
        rosterModel.clear()
        if (res.status !== 200 || !res.data || !res.data.items)
            return
        var order = [qsTr("Manager"), qsTr("Teller"), qsTr("Stock")]
        for (var g = 0; g < order.length; g++) {
            var people = []
            for (var i = 0; i < res.data.items.length; i++) {
                var person = res.data.items[i]
                if (roleGroup(person.role) === order[g])
                    people.push(person)
            }
            if (people.length === 0)
                continue
            rosterModel.append({ header: true, title: order[g], staffId: "", hasPin: false })
            for (var p = 0; p < people.length; p++) {
                rosterModel.append({
                    header: false,
                    title: people[p].name || qsTr("Staff"),
                    staffId: people[p].id,
                    hasPin: !!people[p].has_pin
                })
            }
        }
    }

    function pickStaff(id, name, hasPin) {
        loginPage.selectedStaff = { id: id, name: name, hasPin: hasPin }
        passwordinput.input.clear()
        loginPage.mode = "secret"
    }

    function acceptSession(payload) {
        var token = payload.token
        var user = payload.user || {}
        if (!token || !user.id) {
            messageBox.showMessage(qsTr("Login Failed"), qsTr("Unexpected login response from server."))
            return
        }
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

    function signInStaff() {
        var secret = passwordinput.input.text
        if (!secret || secret.length < 4) {
            passwordinput.hasError = true
            return
        }
        staffLoginRequest.clear()
        staffLoginRequest.body = { id: loginPage.selectedStaff.id, secret: secret }
        var res = staffLoginRequest.send()
        if (res.status === 200)
            acceptSession(res.data || {})
        else
            messageBox.showMessage(qsTr("Login Failed"), Utils.error(res))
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
            loginPage.mode = "email"
            loadRoster()
        } else {
            messageBox.showMessage(qsTr("Setup failed"), Utils.error(res))
        }
    }

    function signIn() {
        var identity = emailinput.input.text.trim()
        var password = passwordinput.input.text.trim()

        if (!/^\w+([\.-]?\w+)*@\w+([\.-]?\w+)*(\.\w{2,3})+$/.test(identity) || identity.length < 4) {
            emailinput.hasError = true
            return
        }

        if (password.trim().length < 8) {
            passwordinput.hasError = true
            passwordinput.errorString = qsTr("Password is too short!")
            return
        }

        loginrequest.clear()
        loginrequest.body = { identity: identity, password: password }
        var res = loginrequest.send()

        if (res.status === 200)
            acceptSession(res.data || {})
        else
            messageBox.showMessage(qsTr("Login Failed"), Utils.error(res))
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
