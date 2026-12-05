import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

Popup {
    id: root
    width: 460
    height: Math.min(560, mainApp.height - Theme.xlSpacing)
    modal: true
    x: (mainApp.width - width) / 2
    y: (mainApp.height - height) / 2
    closePolicy: Popup.NoAutoClose

    property string mode: "add"
    property var person: null

    signal saved()

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
    }

    function accessFor(index) {
        var role = "cashier"
        if (index >= 0 && roleField.model && roleField.model[index])
            role = roleField.model[index].id
        if (role === "admin" || role === "manager")
            return qsTr("Today, Stock, Books, People, Staff, and Admin. Selling stays on a teller account.")
        if (role === "stock_manager")
            return qsTr("Stock, goods in, suppliers, and promotions.")
        return qsTr("The till only. A shift is required before selling. Stock changes only when that box is on.")
    }

    function selectRole(role) {
        var roles = globalModels.rolesModel || []
        for (var i = 0; i < roles.length; i++) {
            if (roles[i].id === role) {
                roleField.setSelection(i, roles[i].label)
                return
            }
        }
        roleField.clear()
    }

    function chosenRole() {
        if (roleField.currentIndex >= 0 && roleField.model[roleField.currentIndex])
            return roleField.model[roleField.currentIndex].id
        return (person && person.role) || "cashier"
    }

    function openAdd() {
        mode = "add"
        person = null
        nameInput.input.text = ""
        emailInput.input.text = ""
        passwordInput.input.text = ""
        pinInput.input.text = ""
        stockBox.checked = false
        selectRole("cashier")
        open()
    }

    function openRole(staff) {
        mode = "role"
        person = staff
        stockBox.checked = !!staff.adjust_stock
        selectRole(staff.role || "cashier")
        open()
    }

    function openPassword(staff) {
        mode = "password"
        person = staff
        passwordInput.input.text = ""
        open()
    }

    function save() {
        var body = {
            name: mode === "add" ? nameInput.input.text.trim() : (person.name || ""),
            email: mode === "add" ? emailInput.input.text.trim() : (person.email || ""),
            role: chosenRole(),
            active: person ? person.active !== false : true
        }
        if (mode === "add" || mode === "role")
            body.adjust_stock = chosenRole() === "cashier" && stockBox.checked
        if (person && person.id)
            body.id = person.id
        if (mode === "add" || mode === "password") {
            if (passwordInput.input.text.length < 8) {
                toast.warning(qsTr("The password needs 8 characters."))
                return
            }
            body.password = passwordInput.input.text
        }
        if (mode === "add" && pinInput.input.text.length > 0)
            body.pin = pinInput.input.text

        saveRequest.clear()
        saveRequest.body = body
        var res = saveRequest.send()
        if (res.status !== 200) {
            toast.error(Utils.error(res))
            return
        }
        toast.success(mode === "add" ? qsTr("Staff added") : qsTr("Staff saved"))
        root.close()
        root.saved()
    }

    contentItem: Item {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.smSpacing

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.btnHeight
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing
                Layout.topMargin: Theme.xsSpacing

                DsLabel {
                    fontSize: Theme.h1
                    color: Theme.txtHintColor
                    text: root.mode === "role" ? qsTr("Permissions")
                          : root.mode === "password" ? qsTr("Reset password")
                          : qsTr("Add staff")
                    anchors.verticalCenter: parent.verticalCenter
                }

                DsIconButton {
                    iconType: IconType.x
                    textColor: Theme.txtPrimaryColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                    bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                    radius: height / 2
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    onClicked: root.close()
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing
                contentHeight: formCol.height
                clip: true

                Column {
                    id: formCol
                    width: parent.width
                    spacing: Theme.xsSpacing

                    DsLabel {
                        visible: root.mode !== "add"
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: Theme.txtPrimaryColor
                        text: (root.person && root.person.name) ? root.person.name : ""
                    }

                    DsInputWithLabel {
                        id: nameInput
                        width: parent.width
                        visible: root.mode === "add"
                        label: qsTr("Name")
                        input.placeholderText: qsTr("Alex Manager")
                    }

                    DsInputWithLabel {
                        id: emailInput
                        width: parent.width
                        visible: root.mode === "add"
                        label: qsTr("Email")
                        input.placeholderText: qsTr("alex@shop.example")
                    }

                    DsComboInputWithLabel {
                        id: roleField
                        width: parent.width
                        visible: root.mode === "add" || root.mode === "role"
                        label: qsTr("Role")
                        model: globalModels.rolesModel
                        placeholderText: qsTr("Choose a role")
                    }

                    DsCheckBox {
                        id: stockBox
                        visible: roleField.visible && root.chosenRole() === "cashier"
                        checked: false
                        text: qsTr("Can adjust stock from the till")
                    }

                    DsLabel {
                        visible: roleField.visible
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: Theme.txtHintColor
                        fontSize: Theme.smFontSize
                        text: root.accessFor(roleField.currentIndex)
                    }

                    DsInputWithLabel {
                        id: passwordInput
                        width: parent.width
                        visible: root.mode === "add" || root.mode === "password"
                        label: qsTr("Password")
                        isPasswordInput: true
                        input.placeholderText: qsTr("At least 8 characters")
                    }

                    DsInputWithLabel {
                        id: pinInput
                        width: parent.width
                        visible: root.mode === "add"
                        label: qsTr("Till PIN")
                        isPasswordInput: true
                        input.placeholderText: qsTr("Optional, 4 to 8 characters")
                    }

                    DsButton {
                        text: qsTr("Save")
                        busy: saveRequest.running
                        enabled: !saveRequest.running
                        bgColor: Theme.successColor
                        textColor: Theme.baseColor
                        onClicked: root.save()
                    }
                }
            }
        }
    }

    Requests {
        id: saveRequest
        method: "POST"
        path: "/fn/staff-save"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }
}
