import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

DsDrawer {
    id: root
    width: 440
    title: qsTr("Payment")
    crumb: creating ? qsTr("New") : (nameInput.text || qsTr("Method"))

    property bool creating: false
    property string methodId: ""
    property string kind: "mobile"
    property bool ready: false
    property var pdqChoices: []

    signal commitMethod(var method)
    signal removeMethod(string methodId)

    readonly property var kindMeta: globalModels.paymentKindById(kind)
    readonly property bool cashKind: kind === "cash"

    footerLeading: DsButton {
        visible: !root.creating && !root.cashKind
        text: qsTr("Remove")
        bgColor: Theme.dangerAltColor
        textColor: Theme.dangerColor
        onClicked: root.removeMethod(root.methodId)
    }

    footerActions: DsButton {
        text: qsTr("Save")
        bgColor: Theme.successColor
        textColor: Theme.baseColor
        onClicked: root.commit()
    }

    onOpened: ready = true
    onClosed: ready = false

    function openNew() {
        ready = false
        creating = true
        methodId = "mobile-" + Date.now().toString(36)
        kind = "mobile"
        nameInput.text = ""
        enabledSwitch.checked = true
        applyConfig(defaultConfig("mobile"))
        reloadPdqs()
        selectKind("mobile")
        open()
    }

    function openMethod(method) {
        ready = false
        creating = false
        methodId = method.id
        kind = method.kind || "other"
        nameInput.text = method.name || ""
        enabledSwitch.checked = method.enabled !== false
        applyConfig(method.config || {})
        reloadPdqs(method.config ? method.config.pdqId : "")
        selectKind(kind)
        open()
    }

    function defaultConfig(forKind) {
        if (forKind === "card")
            return { attachment: "separate", pdqId: "", requireTxnId: true }
        if (forKind === "mobile")
            return { syncOnline: false, apiEndpoint: "", allowOffline: true, requireTxnCode: true }
        if (forKind === "online")
            return { syncOnline: true, apiEndpoint: "", allowOffline: false, requireTxnCode: true }
        if (forKind === "credit")
            return { capEnabled: false, capAmount: 0 }
        if (forKind === "cheque" || forKind === "voucher")
            return { requireReference: true }
        if (forKind === "other")
            return { requireReference: false }
        return {}
    }

    function applyConfig(cfg) {
        cfg = cfg || {}
        attachmentPhysical.selected = cfg.attachment === "physical"
        attachmentSeparate.selected = cfg.attachment !== "physical"
        requireTxnSwitch.checked = cfg.requireTxnId !== false
        syncSwitch.checked = !!cfg.syncOnline
        endpointInput.text = cfg.apiEndpoint || ""
        offlineSwitch.checked = !!cfg.allowOffline
        txnCodeSwitch.checked = !!cfg.requireTxnCode
        referenceSwitch.checked = cfg.requireReference !== false
        if (kind === "other")
            referenceSwitch.checked = !!cfg.requireReference
        capSwitch.checked = !!cfg.capEnabled
        capInput.text = cfg.capAmount ? String(cfg.capAmount) : ""
    }

    function reloadPdqs(selectedId) {
        var devices = dsController.deviceSettings()
        var rows = devices.pdqs || []
        var choices = []
        var found = false
        for (var i = 0; i < rows.length; i++) {
            if (!rows[i] || !rows[i].id)
                continue
            choices.push({
                id: rows[i].id,
                name: rows[i].name || qsTr("Card terminal")
            })
            if (rows[i].id === selectedId)
                found = true
        }
        if (selectedId && !found) {
            choices.push({ id: selectedId, name: qsTr("Missing terminal") })
        }
        pdqChoices = choices
        var pick = selectedId || (choices.length ? choices[0].id : "")
        Qt.callLater(function() { root.selectPdq(pick) })
    }

    function selectKind(code) {
        for (var i = 0; i < kindBox.model.length; i++) {
            if (kindBox.model[i].id === code) {
                kindBox.currentIndex = i
                return
            }
        }
    }

    function selectPdq(id) {
        for (var i = 0; i < pdqBox.model.length; i++) {
            if (pdqBox.model[i].id === id) {
                pdqBox.currentIndex = i
                return
            }
        }
        pdqBox.currentIndex = pdqChoices.length ? 0 : -1
    }

    function chosenPdqId() {
        var row = pdqBox.currentIndex >= 0 ? pdqChoices[pdqBox.currentIndex] : null
        return row ? row.id : ""
    }

    function commit() {
        var methodName = nameInput.text.trim()
        if (methodName === "") {
            toast.error(qsTr("Give this payment a name"))
            return
        }
        var physical = kind === "card" && attachmentPhysical.selected
        if (physical && enabledSwitch.checked) {
            var pdqId = chosenPdqId()
            var devices = dsController.deviceSettings().pdqs || []
            var known = false
            for (var i = 0; i < devices.length; i++) {
                if (devices[i] && devices[i].id === pdqId)
                    known = true
            }
            if (!known) {
                toast.error(qsTr("Add the card terminal under Devices, or choose a separate machine."))
                return
            }
        }

        var config = {}
        if (kind === "card") {
            config.attachment = physical ? "physical" : "separate"
            config.pdqId = physical ? chosenPdqId() : ""
            config.requireTxnId = physical ? false : requireTxnSwitch.checked
        } else if (kind === "mobile" || kind === "online") {
            config.syncOnline = syncSwitch.checked
            config.apiEndpoint = endpointInput.text.trim()
            config.allowOffline = offlineSwitch.checked
            config.requireTxnCode = txnCodeSwitch.checked
            if (config.syncOnline && config.apiEndpoint === "") {
                toast.error(qsTr("Enter the address the till should call to check this payment."))
                return
            }
        } else if (kind === "credit") {
            config.capEnabled = capSwitch.checked
            config.capAmount = parseFloat(capInput.text) || 0
            if (config.capEnabled && config.capAmount <= 0) {
                toast.error(qsTr("Enter the credit amount that needs a manager to sign off."))
                return
            }
        } else if (kind === "cheque" || kind === "voucher" || kind === "other") {
            config.requireReference = referenceSwitch.checked
        }

        commitMethod({
            id: cashKind ? "cash" : methodId,
            kind: kind,
            name: methodName,
            enabled: enabledSwitch.checked,
            config: config
        })
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: form.implicitHeight + Theme.baseSpacing * 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: form
            width: parent.width - Theme.baseSpacing * 2
            x: Theme.baseSpacing
            y: Theme.baseSpacing
            spacing: Theme.smSpacing

            DsLabel {
                width: parent.width
                text: root.kindMeta ? root.kindMeta.blurb : ""
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
            }

            RowLayout {
                width: parent.width
                spacing: Theme.smSpacing

                DsLabel {
                    text: qsTr("Tellers can use this")
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                DsSwitch {
                    id: enabledSwitch
                    compact: true
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            DsInputWithLabel {
                id: nameInput
                width: parent.width
                color: Theme.bodyColor
                label: qsTr("Name on the till")
                input.placeholderText: qsTr("M-Pesa, KCB card…")
            }

            Column {
                width: parent.width
                spacing: Theme.xsSpacing
                visible: root.creating

                DsLabel {
                    width: parent.width
                    text: qsTr("Kind")
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                }

                DsComboBox {
                    id: kindBox
                    width: parent.width
                    height: Theme.inputHeight + Theme.xsSpacing
                    radius: Theme.btnRadius
                    bgColor: Theme.baseColor
                    borderWidth: 1
                    borderColor: Theme.shadowColor
                    model: globalModels.paymentKindCatalog
                    popupHeight: 280
                    formattingFunc: function(obj) { return obj ? obj.label : "" }

                    onActivated: {
                        if (!root.ready || !root.creating)
                            return
                        var item = currentIndex >= 0 ? model[currentIndex] : null
                        if (!item || item.id === root.kind)
                            return
                        root.kind = item.id
                        root.methodId = item.id === "cash" ? "cash" : item.id + "-" + Date.now().toString(36)
                        root.applyConfig(root.defaultConfig(item.id))
                        if (item.id === "card")
                            root.reloadPdqs()
                    }
                }
            }

            Column {
                width: parent.width
                spacing: Theme.xsSpacing
                visible: root.kind === "card"

                DsLabel {
                    width: parent.width
                    text: qsTr("Where the card is taken")
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                    wrapMode: Text.WordWrap
                }

                Rectangle {
                    id: attachmentPhysical
                    property bool selected: false
                    width: parent.width
                    height: Theme.btnHeight
                    radius: Theme.btnRadius
                    color: selected ? Theme.baseAlt1Color : "transparent"
                    border.width: 1
                    border.color: selected ? Theme.baseAlt3Color : Theme.shadowColor

                    DsLabel {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.smSpacing
                        anchors.rightMargin: Theme.smSpacing
                        verticalAlignment: Text.AlignVCenter
                        text: qsTr("Attached to this counter")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            attachmentPhysical.selected = true
                            attachmentSeparate.selected = false
                        }
                    }
                }

                Rectangle {
                    id: attachmentSeparate
                    property bool selected: true
                    width: parent.width
                    height: Theme.btnHeight
                    radius: Theme.btnRadius
                    color: selected ? Theme.baseAlt1Color : "transparent"
                    border.width: 1
                    border.color: selected ? Theme.baseAlt3Color : Theme.shadowColor

                    DsLabel {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.smSpacing
                        anchors.rightMargin: Theme.smSpacing
                        verticalAlignment: Text.AlignVCenter
                        text: qsTr("A separate machine")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            attachmentSeparate.selected = true
                            attachmentPhysical.selected = false
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: Theme.xsSpacing
                    visible: attachmentPhysical.selected

                    DsLabel {
                        width: parent.width
                        text: root.pdqChoices.length === 0
                              ? qsTr("No card terminal is set up yet. Add one under Devices.")
                              : qsTr("Terminal on this counter")
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                    }

                    DsComboBox {
                        id: pdqBox
                        width: parent.width
                        visible: root.pdqChoices.length > 0
                        height: Theme.inputHeight + Theme.xsSpacing
                        radius: Theme.btnRadius
                        bgColor: Theme.bodyColor
                        model: root.pdqChoices
                        popupHeight: 220
                        formattingFunc: function(obj) { return obj ? obj.name : "" }
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.smSpacing
                    visible: attachmentSeparate.selected

                    DsLabel {
                        text: qsTr("Teller enters part of the transaction id")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsSwitch {
                        id: requireTxnSwitch
                        compact: true
                        Layout.alignment: Qt.AlignVCenter
                    }
                }
            }

            Column {
                width: parent.width
                spacing: Theme.smSpacing
                visible: root.kind === "mobile" || root.kind === "online"

                RowLayout {
                    width: parent.width
                    spacing: Theme.smSpacing

                    DsLabel {
                        text: qsTr("Check the payment online")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsSwitch {
                        id: syncSwitch
                        compact: true
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                DsInputWithLabel {
                    id: endpointInput
                    width: parent.width
                    visible: syncSwitch.checked
                    color: Theme.bodyColor
                    label: qsTr("Service address")
                    input.placeholderText: qsTr("https://payments.example/charge")
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.smSpacing

                    DsLabel {
                        text: qsTr("Allow the sale when the till is offline")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsSwitch {
                        id: offlineSwitch
                        compact: true
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.smSpacing

                    DsLabel {
                        text: qsTr("Teller enters the transaction code")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsSwitch {
                        id: txnCodeSwitch
                        compact: true
                        Layout.alignment: Qt.AlignVCenter
                    }
                }
            }

            RowLayout {
                width: parent.width
                spacing: Theme.smSpacing
                visible: root.kind === "cheque" || root.kind === "voucher" || root.kind === "other"

                DsLabel {
                    text: root.kind === "cheque" ? qsTr("Teller enters the cheque number")
                          : root.kind === "voucher" ? qsTr("Teller enters the voucher code")
                          : qsTr("Teller enters a reference")
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                DsSwitch {
                    id: referenceSwitch
                    compact: true
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            Column {
                width: parent.width
                spacing: Theme.xsSpacing
                visible: root.kind === "credit"

                RowLayout {
                    width: parent.width
                    spacing: Theme.smSpacing

                    DsLabel {
                        text: qsTr("Limit how much can go on credit")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsSwitch {
                        id: capSwitch
                        compact: true
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                DsInputWithLabel {
                    id: capInput
                    width: parent.width
                    visible: capSwitch.checked
                    color: Theme.bodyColor
                    label: qsTr("Sign-off above")
                    input.placeholderText: qsTr("5000")
                }

                DsLabel {
                    width: parent.width
                    visible: capSwitch.checked
                    text: qsTr("A manager PIN is required when the credit on a sale is above this amount.")
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
