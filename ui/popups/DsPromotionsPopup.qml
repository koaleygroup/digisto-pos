import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

DsDrawer {
    id: root
    title: qsTr("Promotions")

    footerActions: DsButton {
        text: qsTr("Save promotion")
        enabled: dsPermissionManager.hasPermission("promotions", "create") || dsPermissionManager.canUpdateInventory
        bgColor: Theme.successColor
        textColor: Theme.baseColor
        Layout.alignment: Qt.AlignVCenter
        onClicked: savePromotion()
    }

    ListModel { id: promoModel }

    Requests {
        id: listRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/promotions"
        method: "GET"
    }

    Requests {
        id: saveRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/promotion-save"
        method: "POST"
    }

    Column {
        spacing: Theme.smSpacing
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.baseSpacing

        DsLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            color: Theme.txtHintColor
            text: qsTr("Percent, amount, or a fixed price. The till prices the cart from these records. Turn promotions on under Admin before they apply.")
        }

        DsInputWithLabel {
            id: nameInput
            width: parent.width
            label: qsTr("Name")
            input.placeholderText: qsTr("Weekend rice")
        }

        DsInputWithLabel {
            id: kindInput
            width: parent.width
            label: qsTr("Kind (percent, amount, fixed_price)")
            input.text: "percent"
        }

        DsInputWithLabel {
            id: valueInput
            width: parent.width
            label: qsTr("Value")
            input.text: "10"
        }

        DsInputWithLabel {
            id: scopeInput
            width: parent.width
            label: qsTr("Scope (all, tag, products)")
            input.text: "all"
        }

        DsInputWithLabel {
            id: targetsInput
            width: parent.width
            label: qsTr("Targets, comma separated")
        }

        Repeater {
            model: promoModel
            delegate: DsLabel {
                width: parent.width
                text: model.name + " · " + model.kind + " " + model.value
                color: Theme.txtPrimaryColor
            }
        }
    }

    onOpened: reload()

    function reload() {
        listRequest.clear()
        var res = listRequest.send()
        promoModel.clear()
        if (res.status !== 200 || !res.data || !res.data.items)
            return
        for (var i = 0; i < res.data.items.length; i++)
            promoModel.append(res.data.items[i])
    }

    function savePromotion() {
        var targets = []
        var raw = targetsInput.input.text.split(",")
        for (var i = 0; i < raw.length; i++) {
            var piece = raw[i].trim()
            if (piece !== "")
                targets.push(piece)
        }
        saveRequest.clear()
        saveRequest.body = {
            name: nameInput.input.text.trim(),
            kind: kindInput.input.text.trim() || "percent",
            value: Number(valueInput.input.text || 0),
            scope: scopeInput.input.text.trim() || "all",
            targets: targets,
            active: true
        }
        var res = saveRequest.send()
        if (res.status === 200) {
            toast.success(qsTr("Promotion saved"))
            reload()
        } else {
            toast.error(Utils.error(res))
        }
    }
}
