import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../../controls"

DsSettingsStackPage {
    id: root
    title: qsTr("Mail")

    property bool dirty: false
    property bool ready: false
    property bool hadPassword: false
    property bool configured: false

    Component.onCompleted: load()

    function load() {
        ready = false
        mailRequest.clear()
        mailRequest.method = "GET"
        mailRequest.body = ({})
        var res = mailRequest.send()
        if (res.status !== 200 || !res.data) {
            ready = true
            toast.error((res.data && res.data.message) ? res.data.message : qsTr("Could not load mail settings."))
            return
        }
        applySmtp(res.data)
        dirty = false
        ready = true
    }

    function applySmtp(data) {
        var smtp = (data && data.smtp) ? data.smtp : {}
        configured = !!(data && data.configured)
        hostInput.text = smtp.host || ""
        portInput.text = smtp.port ? String(smtp.port) : "587"
        userInput.text = smtp.user || ""
        fromInput.text = smtp.from || ""
        tlsSwitch.checked = smtp.tls !== false
        hadPassword = smtp.password === "********"
        passwordInput.text = ""
    }

    function touch() {
        if (ready)
            dirty = true
    }

    function save() {
        mainApp.confirmSettingsChange("user_accounts", "update", qsTr("mail settings"), function() {
            root.commit()
        })
    }

    function commit() {
        var port = parseInt(portInput.text.trim(), 10)
        if (isNaN(port) || port < 1 || port > 65535) {
            toast.error(qsTr("Port must be between 1 and 65535."))
            return
        }
        var password = passwordInput.text
        if (password === "")
            password = hadPassword ? "********" : ""

        mailRequest.clear()
        mailRequest.method = "POST"
        mailRequest.body = {
            host: hostInput.text.trim(),
            port: port,
            user: userInput.text.trim(),
            password: password,
            from: fromInput.text.trim(),
            tls: tlsSwitch.checked
        }
        var res = mailRequest.send()
        if (res.status !== 200 || !res.data) {
            toast.error((res.data && res.data.message) ? res.data.message : qsTr("Could not save mail settings."))
            return
        }
        ready = false
        applySmtp(res.data)
        passwordInput.text = ""
        dirty = false
        ready = true
        toast.success(configured ? qsTr("Mail settings saved") : qsTr("Saved. Add a mail host before email can be sent."))
    }

    function sendTest() {
        if (dirty) {
            toast.warning(qsTr("Save the mail settings before sending a test."))
            return
        }
        var to = testInput.text.trim()
        if (to.indexOf("@") < 0) {
            toast.error(qsTr("Enter an email address to send the test to."))
            return
        }
        testRequest.clear()
        testRequest.body = { to: to }
        var res = testRequest.send()
        if (res.status === 200)
            toast.success(qsTr("Test email sent."))
        else
            toast.error((res.data && res.data.message) ? res.data.message : qsTr("Could not send the test email."))
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Outgoing mail")
        desc: configured
              ? qsTr("Password reset email uses this server.")
              : qsTr("No mail server is set, so password email cannot be sent. A signed-in person can still set a new password under Account.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                busy: mailRequest.running
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.save()
            }
        ]

        Column {
            width: Math.min(parent.width, Theme.smWrapperWidth)
            spacing: Theme.xsSpacing

            DsInputWithLabel {
                id: hostInput
                width: parent.width
                color: Theme.bodyColor
                label: qsTr("SMTP host")
                input.placeholderText: qsTr("smtp.example.com")
                onTextChanged: root.touch()
            }

            DsInputWithLabel {
                id: portInput
                width: parent.width
                color: Theme.bodyColor
                label: qsTr("Port")
                input.placeholderText: "587"
                onTextChanged: root.touch()
            }

            DsInputWithLabel {
                id: userInput
                width: parent.width
                color: Theme.bodyColor
                label: qsTr("Username")
                input.placeholderText: qsTr("Optional")
                onTextChanged: root.touch()
            }

            DsInputWithLabel {
                id: passwordInput
                width: parent.width
                color: Theme.bodyColor
                isPasswordInput: true
                label: qsTr("Password")
                input.placeholderText: root.hadPassword
                        ? qsTr("Saved. Type a new one to replace it")
                        : qsTr("Optional")
                onTextChanged: root.touch()
            }

            DsInputWithLabel {
                id: fromInput
                width: parent.width
                color: Theme.bodyColor
                label: qsTr("From address")
                input.placeholderText: qsTr("till@shop.example")
                onTextChanged: root.touch()
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.btnRadius

                DsLabel {
                    text: qsTr("Use TLS")
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    Layout.fillWidth: true
                }

                DsLabel {
                    text: qsTr("Port 465 uses implicit TLS. Other ports start plain and upgrade with STARTTLS.")
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }

            DsSwitch {
                id: tlsSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Test")
        desc: qsTr("Sends a short message through the saved server.")

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsInputWithLabel {
                id: testInput
                color: Theme.bodyColor
                labelShown: false
                input.placeholderText: qsTr("you@shop.example")
                Layout.fillWidth: true
            }

            DsButton {
                text: qsTr("Send test")
                busy: testRequest.running
                Layout.alignment: Qt.AlignVCenter
                onClicked: root.sendTest()
            }
        }
    }

    Requests {
        id: mailRequest
        baseUrl: dsController.baseUrl
        token: dsController.token
        method: "GET"
        path: "/fn/mail"
    }

    Requests {
        id: testRequest
        baseUrl: dsController.baseUrl
        token: dsController.token
        method: "POST"
        path: "/fn/mail-test"
    }
}
