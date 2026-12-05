import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"
import "../popups"

DsPage {
    id: root
    title: qsTr("Staff")
    headerShown: false

    property var pendingDelete: null
    ListModel { id: staffModel }

    function roleLabel(role) {
        var roles = globalModels.rolesModel
        for (var i = 0; i < roles.length; i++) {
            if (roles[i].id === role)
                return roles[i].label
        }
        return role || ""
    }

    function reload() {
        listRequest.clear()
        var res = listRequest.send()
        staffModel.clear()
        if (res.status !== 200 || !res.data || !res.data.items) {
            toast.error(Utils.error(res))
            return
        }
        for (var i = 0; i < res.data.items.length; i++) {
            var person = res.data.items[i]
            var active = person.active !== false
            staffModel.append({
                id: person.id || "",
                name: person.name || "",
                email: person.email || "",
                role: person.role || "cashier",
                roleLabel: roleLabel(person.role || "cashier"),
                status: active ? qsTr("Active") : qsTr("On hold"),
                active: active,
                adjust_stock: !!person.adjust_stock
            })
        }
    }

    function snapshot(data) {
        return {
            id: data.id,
            name: data.name,
            email: data.email,
            role: data.role,
            active: data.active !== false,
            adjust_stock: !!data.adjust_stock
        }
    }

    function setHold(person) {
        saveRequest.clear()
        saveRequest.body = {
            id: person.id,
            name: person.name,
            email: person.email,
            role: person.role,
            active: !person.active
        }
        var res = saveRequest.send()
        if (res.status !== 200) {
            toast.error(Utils.error(res))
            return
        }
        toast.success(person.active ? qsTr("Staff put on hold") : qsTr("Staff restored"))
        reload()
    }

    function askDelete(person) {
        pendingDelete = person
        messageBox.title = qsTr("Delete staff")
        messageBox.info = qsTr("Remove %1 from sign-in? Past sales stay intact.").arg(person.name || "")
        messageBox.open()
    }

    function deleteNow() {
        if (!pendingDelete)
            return
        deleteRequest.clear()
        deleteRequest.body = { id: pendingDelete.id }
        var res = deleteRequest.send()
        pendingDelete = null
        if (res.status !== 200) {
            toast.error(Utils.error(res))
            return
        }
        toast.success(qsTr("Staff removed"))
        reload()
    }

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
                text: qsTr("Staff")
                Layout.alignment: Qt.AlignVCenter
            }

            DsIconButton {
                enabled: !listRequest.running
                iconType: IconType.reload
                textColor: Theme.txtPrimaryColor
                bgColor: "transparent"
                bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                radius: height / 2
                Layout.alignment: Qt.AlignVCenter
                onClicked: reload()
            }

            Item { Layout.fillWidth: true; height: 1 }

            DsButton {
                text: qsTr("Add staff")
                iconType: IconType.usersPlus
                onClicked: staffPopup.openAdd()
            }
        }

        DsTable {
            id: table
            Layout.fillWidth: true
            Layout.fillHeight: true
            headerModel: headerModel
            dataModel: staffModel
            busy: listRequest.running
            accessAllowed: dsPermissionManager.canViewUserAccounts

            onDelegateActionButtonSelected: function(index, data) {
                var person = root.snapshot(data)
                var pos = table.mapToItem(Overlay.overlay, Math.max(0, table.width - contextMenu.width), 90)
                contextMenu.openFor(person, pos.x - contextMenu.width * 0.9, pos.y)
            }
        }
    }

    ListModel {
        id: headerModel
        ListElement { title: qsTr("Name"); sortable: false; width: 220; flex: 2; value: "name" }
        ListElement { title: qsTr("Email"); sortable: false; width: 240; flex: 2; value: "email" }
        ListElement { title: qsTr("Role"); sortable: false; width: 160; flex: 1; value: "roleLabel" }
        ListElement { title: qsTr("Status"); sortable: false; width: 120; flex: 1; value: "status" }
    }

    DsStaffPopup {
        id: staffPopup
        onSaved: reload()
    }

    DsStaffContextMenu {
        id: contextMenu
        onChangeRole: function(person) { staffPopup.openRole(person) }
        onToggleHold: function(person) { root.setHold(person) }
        onResetPassword: function(person) { staffPopup.openPassword(person) }
        onDeletePerson: function(person) { root.askDelete(person) }
    }

    DsMessageBox {
        id: messageBox
        primaryText: qsTr("Delete")
        onAccepted: root.deleteNow()
    }

    Requests {
        id: listRequest
        method: "GET"
        path: "/fn/staff"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: saveRequest
        method: "POST"
        path: "/fn/staff-save"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: deleteRequest
        method: "POST"
        path: "/fn/staff-delete"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Component.onCompleted: reload()
}
