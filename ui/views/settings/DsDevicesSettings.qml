import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../../controls"

DsSettingsStackPage {
    id: root
    title: qsTr("Devices")

    property bool dirty: false
    property bool ready: false
    property string printerName: ""
    property string scannerSuffix: "enter"
    property string rfidSuffix: "enter"
    property string fingerprintUse: "signin"
    property string scaleSuffix: "enter"
    property var printerRows: []
    property ListModel pdqModel: ListModel {}

    readonly property var suffixChoices: [
        { id: "enter", label: qsTr("Enter") },
        { id: "tab", label: qsTr("Tab") },
        { id: "none", label: qsTr("Nothing") }
    ]

    Component.onCompleted: load()

    function load() {
        ready = false
        var saved = dsController.deviceSettings()
        printerSwitch.checked = saved.printerEnabled !== false
        printerName = saved.printerName || ""
        scannerSwitch.checked = saved.scannerEnabled !== false
        scannerSuffix = saved.scannerSuffix || "enter"
        rfidSwitch.checked = !!saved.rfidEnabled
        rfidSuffix = saved.rfidSuffix || "enter"
        fingerSwitch.checked = !!saved.fingerprintEnabled
        fingerprintUse = saved.fingerprintUse === "confirm" ? "confirm" : "signin"
        drawerSwitch.checked = saved.drawerEnabled !== false
        drawerCashSwitch.checked = saved.drawerOnCash !== false
        scaleSwitch.checked = !!saved.scaleEnabled
        scaleSuffix = saved.scaleSuffix || "enter"
        fillPdqs(saved)
        rebuildPrinters()
        dirty = false
        ready = true
        applyPrinter()
    }

    function touch() {
        if (ready)
            dirty = true
    }

    function rebuildPrinters() {
        var rows = [{
            name: "",
            label: qsTr("System default") + (receiptPrinter.systemDefaultPrinter()
                    ? " (" + receiptPrinter.systemDefaultPrinter() + ")"
                    : " (" + qsTr("none found") + ")")
        }]
        var names = receiptPrinter.printerNames()
        var found = printerName === ""
        for (var i = 0; i < names.length; i++) {
            rows.push({ name: names[i], label: names[i] })
            if (names[i] === printerName)
                found = true
        }
        if (!found && printerName !== "")
            rows.push({ name: printerName, label: printerName + " (" + qsTr("not connected") + ")" })
        printerRows = rows
    }

    function applyPrinter() {
        receiptPrinter.receiptsEnabled = printerSwitch.checked
        receiptPrinter.printerName = printerName
    }

    function fillPdqs(saved) {
        pdqModel.clear()
        var pdqs = saved.pdqs || []
        if ((!pdqs || pdqs.length === 0) && saved.pdqEnabled) {
            pdqs = [{
                id: "pdq-1",
                name: qsTr("Card terminal"),
                mode: saved.pdqMode === "network" ? "network" : "manual",
                host: saved.pdqHost || "",
                port: String(saved.pdqPort || "8080")
            }]
        }
        for (var i = 0; i < pdqs.length; i++) {
            var row = pdqs[i] || {}
            pdqModel.append({
                pid: row.id || ("pdq-" + i),
                name: row.name || qsTr("Card terminal"),
                mode: row.mode === "network" ? "network" : "manual",
                host: row.host || "",
                port: String(row.port || "8080")
            })
        }
    }

    function pdqPayload() {
        var pdqs = []
        for (var i = 0; i < pdqModel.count; i++) {
            var row = pdqModel.get(i)
            var name = String(row.name || "").trim()
            pdqs.push({
                id: row.pid,
                name: name !== "" ? name : qsTr("Card terminal"),
                mode: row.mode === "network" ? "network" : "manual",
                host: String(row.host || "").trim(),
                port: String(row.port || "").trim() || "8080"
            })
        }
        return pdqs
    }

    function save() {
        forceActiveFocus()
        mainApp.confirmSettingsChange("inventory", "update", qsTr("device settings"), function() {
            root.commit()
        })
    }

    function commit() {
        var pdqs = pdqPayload()
        dsController.setDeviceSettings({
            printerEnabled: printerSwitch.checked,
            printerName: printerName,
            scannerEnabled: scannerSwitch.checked,
            scannerSuffix: scannerSuffix,
            rfidEnabled: rfidSwitch.checked,
            rfidSuffix: rfidSuffix,
            fingerprintEnabled: fingerSwitch.checked,
            fingerprintUse: fingerprintUse,
            drawerEnabled: drawerSwitch.checked,
            drawerOnCash: drawerCashSwitch.checked,
            scaleEnabled: scaleSwitch.checked,
            scaleSuffix: scaleSuffix,
            pdqEnabled: pdqs.length > 0,
            pdqMode: pdqs.length > 0 && pdqs[0].mode === "network" ? "network" : "manual",
            pdqHost: pdqs.length > 0 ? pdqs[0].host : "",
            pdqPort: pdqs.length > 0 ? pdqs[0].port : "8080",
            pdqs: pdqs
        })
        applyPrinter()
        dirty = false
        toast.success(qsTr("Devices saved"))
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Receipt printer")
        desc: qsTr("After a sale, the till prints a receipt on the printer you choose. Turn this off when this counter has no printer.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.save()
            }
        ]

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                text: qsTr("Print receipts")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
            }

            DsSwitch {
                id: printerSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }

        Column {
            width: parent.width
            spacing: Theme.xsSpacing
            visible: printerSwitch.checked

            Repeater {
                model: root.printerRows

                delegate: Rectangle {
                    width: parent.width
                    height: Theme.btnHeight
                    radius: Theme.btnRadius
                    color: root.printerName === modelData.name ? Theme.baseAlt1Color : "transparent"

                    DsLabel {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.smSpacing
                        anchors.rightMargin: Theme.smSpacing
                        verticalAlignment: Text.AlignVCenter
                        text: modelData.label
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.printerName === modelData.name)
                                return
                            root.printerName = modelData.name
                            root.touch()
                        }
                    }
                }
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Barcode scanner")
        desc: qsTr("A USB scanner types the code into product search, then sends the key you pick. Turn this off on a counter that has no scanner.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.save()
            }
        ]

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                text: qsTr("Use a barcode scanner")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
            }

            DsSwitch {
                id: scannerSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }

        Column {
            width: parent.width
            spacing: Theme.xsSpacing
            visible: scannerSwitch.checked

            DsLabel {
                width: parent.width
                text: qsTr("The scan ends with")
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
            }

            Row {
                spacing: Theme.xsSpacing

                Repeater {
                    model: root.suffixChoices

                    delegate: Rectangle {
                        width: suffixLabel.implicitWidth + Theme.baseSpacing
                        height: Theme.btnHeight
                        radius: Theme.btnRadius
                        color: root.scannerSuffix === modelData.id ? Theme.baseAlt1Color : "transparent"
                        border.width: 1
                        border.color: Theme.shadowColor

                        DsLabel {
                            id: suffixLabel
                            anchors.centerIn: parent
                            text: modelData.label
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (root.scannerSuffix === modelData.id)
                                    return
                                root.scannerSuffix = modelData.id
                                root.touch()
                            }
                        }
                    }
                }
            }
        }
    }

    component KeyEndPicker : Row {
        id: picker
        property string value: "enter"
        signal picked(string id)
        spacing: Theme.xsSpacing

        Repeater {
            model: [
                { id: "enter", label: qsTr("Enter") },
                { id: "tab", label: qsTr("Tab") },
                { id: "none", label: qsTr("Nothing") }
            ]

            delegate: Rectangle {
                width: endLabel.implicitWidth + Theme.baseSpacing
                height: Theme.smBtnHeight
                radius: Theme.btnRadius
                color: picker.value === modelData.id ? Theme.baseAlt1Color : "transparent"
                border.width: 1
                border.color: Theme.shadowColor

                DsLabel {
                    id: endLabel
                    anchors.centerIn: parent
                    text: modelData.label
                    fontSize: Theme.smFontSize
                    color: Theme.txtPrimaryColor
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: picker.picked(modelData.id)
                }
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("RFID reader")
        desc: qsTr("A reader that types a tag into the field in front, then sends the key you pick. Turn this on when this counter reads RFID tags.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.save()
            }
        ]

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                text: qsTr("Use an RFID reader")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
            }

            DsSwitch {
                id: rfidSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }

        Column {
            width: parent.width
            spacing: Theme.xsSpacing
            visible: rfidSwitch.checked

            DsLabel {
                width: parent.width
                text: qsTr("The read ends with")
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
            }

            KeyEndPicker {
                value: root.rfidSuffix
                onPicked: function(id) {
                    if (root.rfidSuffix === id)
                        return
                    root.rfidSuffix = id
                    root.touch()
                }
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Fingerprint scanner")
        desc: qsTr("Turn this on when this counter has a fingerprint scanner. Digisto records what it is for. It does not talk to the scanner.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.save()
            }
        ]

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                text: qsTr("This counter has a fingerprint scanner")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            DsSwitch {
                id: fingerSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }

        Column {
            width: parent.width
            spacing: Theme.xsSpacing
            visible: fingerSwitch.checked

            Rectangle {
                width: parent.width
                height: Theme.btnHeight
                radius: Theme.btnRadius
                color: root.fingerprintUse === "signin" ? Theme.baseAlt1Color : "transparent"

                DsLabel {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.smSpacing
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("Used when someone signs in")
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    elide: Text.ElideRight
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.fingerprintUse === "signin")
                            return
                        root.fingerprintUse = "signin"
                        root.touch()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: Theme.btnHeight
                radius: Theme.btnRadius
                color: root.fingerprintUse === "confirm" ? Theme.baseAlt1Color : "transparent"

                DsLabel {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.smSpacing
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("Used when a manager confirms an action")
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    elide: Text.ElideRight
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.fingerprintUse === "confirm")
                            return
                        root.fingerprintUse = "confirm"
                        root.touch()
                    }
                }
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Cash drawer")
        desc: qsTr("Opens after a sale that was paid in cash, when this counter's drawer is kicked from the till.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.save()
            }
        ]

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                text: qsTr("This counter has a cash drawer")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
            }

            DsSwitch {
                id: drawerSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing
            visible: drawerSwitch.checked

            DsLabel {
                text: qsTr("Open it when a sale includes cash")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            DsSwitch {
                id: drawerCashSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Weighing scale")
        desc: qsTr("A scale that types a weight into the field in front, then sends the key you pick.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.save()
            }
        ]

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                text: qsTr("Use a weighing scale")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                Layout.fillWidth: true
            }

            DsSwitch {
                id: scaleSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }

        Column {
            width: parent.width
            spacing: Theme.xsSpacing
            visible: scaleSwitch.checked

            DsLabel {
                width: parent.width
                text: qsTr("The weight ends with")
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
            }

            KeyEndPicker {
                value: root.scaleSuffix
                onPicked: function(id) {
                    if (root.scaleSuffix === id)
                        return
                    root.scaleSuffix = id
                    root.touch()
                }
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Card terminals")
        desc: qsTr("Add one terminal per machine on this counter. A card payment that uses an attached PDQ must point at one of these. Digisto does not drive the terminal.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.save()
            }
        ]

        Repeater {
            model: pdqModel

            delegate: Column {
                width: parent.width
                spacing: Theme.xsSpacing

                RowLayout {
                    width: parent.width
                    spacing: Theme.smSpacing

                    DsInputWithLabel {
                        color: Theme.bodyColor
                        label: qsTr("Name")
                        Layout.fillWidth: true
                        Component.onCompleted: text = model.name
                        input.onEditingFinished: {
                            pdqModel.setProperty(index, "name", text)
                            root.touch()
                        }
                    }

                    DsButton {
                        text: qsTr("Remove")
                        bgColor: "transparent"
                        textColor: Theme.dangerColor
                        Layout.alignment: Qt.AlignBottom
                        onClicked: {
                            pdqModel.remove(index)
                            root.touch()
                        }
                    }
                }

                Row {
                    spacing: Theme.xsSpacing

                    Rectangle {
                        width: manualLabel.implicitWidth + Theme.baseSpacing
                        height: Theme.smBtnHeight
                        radius: Theme.btnRadius
                        color: model.mode === "manual" ? Theme.baseAlt1Color : "transparent"
                        border.width: 1
                        border.color: Theme.shadowColor

                        DsLabel {
                            id: manualLabel
                            anchors.centerIn: parent
                            text: qsTr("Manual")
                            fontSize: Theme.smFontSize
                            color: Theme.txtPrimaryColor
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (model.mode === "manual")
                                    return
                                pdqModel.setProperty(index, "mode", "manual")
                                root.touch()
                            }
                        }
                    }

                    Rectangle {
                        width: networkLabel.implicitWidth + Theme.baseSpacing
                        height: Theme.smBtnHeight
                        radius: Theme.btnRadius
                        color: model.mode === "network" ? Theme.baseAlt1Color : "transparent"
                        border.width: 1
                        border.color: Theme.shadowColor

                        DsLabel {
                            id: networkLabel
                            anchors.centerIn: parent
                            text: qsTr("Network")
                            fontSize: Theme.smFontSize
                            color: Theme.txtPrimaryColor
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (model.mode === "network")
                                    return
                                pdqModel.setProperty(index, "mode", "network")
                                root.touch()
                            }
                        }
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.smSpacing
                    visible: model.mode === "network"

                    DsInputWithLabel {
                        color: Theme.bodyColor
                        label: qsTr("Address")
                        input.placeholderText: qsTr("192.168.1.50")
                        Layout.fillWidth: true
                        Component.onCompleted: text = model.host
                        input.onEditingFinished: {
                            pdqModel.setProperty(index, "host", text)
                            root.touch()
                        }
                    }

                    DsInputWithLabel {
                        color: Theme.bodyColor
                        label: qsTr("Port")
                        input.placeholderText: "8080"
                        Layout.preferredWidth: 120
                        Component.onCompleted: text = model.port
                        input.onEditingFinished: {
                            pdqModel.setProperty(index, "port", text)
                            root.touch()
                        }
                    }
                }
            }
        }

        DsButton {
            text: qsTr("Add a terminal")
            bgColor: "transparent"
            onClicked: {
                pdqModel.append({
                    pid: "pdq-" + Date.now().toString(36),
                    name: qsTr("Card terminal"),
                    mode: "manual",
                    host: "",
                    port: "8080"
                })
                root.touch()
            }
        }
    }
}
