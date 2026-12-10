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
    property string pdqMode: "manual"
    property var printerRows: []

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
        pdqSwitch.checked = !!saved.pdqEnabled
        pdqMode = saved.pdqMode === "network" ? "network" : "manual"
        hostInput.text = saved.pdqHost || ""
        portInput.text = saved.pdqPort || "8080"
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

    function save() {
        mainApp.confirmSettingsChange("inventory", "update", qsTr("device settings"), function() {
            root.commit()
        })
    }

    function commit() {
        dsController.setDeviceSettings({
            printerEnabled: printerSwitch.checked,
            printerName: printerName,
            scannerEnabled: scannerSwitch.checked,
            scannerSuffix: scannerSuffix,
            pdqEnabled: pdqSwitch.checked,
            pdqMode: pdqMode,
            pdqHost: hostInput.text.trim(),
            pdqPort: portInput.text.trim() || "8080"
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

    DsSettingsCard {
        width: root.width
        title: qsTr("Card terminal")
        desc: qsTr("Turn this on when this counter takes cards on a PDQ. Checkout still records the card amount. Digisto does not drive the terminal.")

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
                text: qsTr("This counter has a card terminal")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            DsSwitch {
                id: pdqSwitch
                Layout.alignment: Qt.AlignVCenter
                onCheckedChanged: root.touch()
            }
        }

        Column {
            width: parent.width
            spacing: Theme.xsSpacing
            visible: pdqSwitch.checked

            Rectangle {
                width: parent.width
                height: Theme.btnHeight
                radius: Theme.btnRadius
                color: root.pdqMode === "manual" ? Theme.baseAlt1Color : "transparent"

                DsLabel {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.smSpacing
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("Manual — the cashier confirms the terminal approved the sale")
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    elide: Text.ElideRight
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.pdqMode === "manual")
                            return
                        root.pdqMode = "manual"
                        root.touch()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: Theme.btnHeight
                radius: Theme.btnRadius
                color: root.pdqMode === "network" ? Theme.baseAlt1Color : "transparent"

                DsLabel {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.smSpacing
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("Network — keep the terminal address for this counter")
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    elide: Text.ElideRight
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.pdqMode === "network")
                            return
                        root.pdqMode = "network"
                        root.touch()
                    }
                }
            }

            Column {
                width: Math.min(parent.width, Theme.smWrapperWidth)
                spacing: Theme.xsSpacing
                visible: root.pdqMode === "network"

                DsInputWithLabel {
                    id: hostInput
                    width: parent.width
                    color: Theme.bodyColor
                    label: qsTr("Terminal address")
                    input.placeholderText: qsTr("192.168.1.50")
                    onTextChanged: root.touch()
                }

                DsInputWithLabel {
                    id: portInput
                    width: parent.width
                    color: Theme.bodyColor
                    label: qsTr("Port")
                    input.placeholderText: "8080"
                    onTextChanged: root.touch()
                }
            }
        }
    }
}
