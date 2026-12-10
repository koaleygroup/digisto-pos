import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Qt.labs.platform
import app.digisto.modules

import "../controls"

DsPopup {
    id: root
    width: mainApp.width * 0.72
    height: mainApp.height * 0.78
    modal: true
    closePolicy: Popup.NoAutoClose

    signal imported(int created, int updated)

    property var parsedRows: []
    property bool previewReady: false
    property string fileName: ""
    property int unchangedCount: 0

    onOpened: clearReview()

    function clearReview() {
        parsedRows = []
        previewReady = false
        fileName = ""
        unchangedCount = 0
        errorModel.clear()
        createModel.clear()
        updateModel.clear()
    }

    function formatValue(field, value) {
        if (field === "tags") {
            if (!value || value.length === 0)
                return qsTr("none")
            if (value.join)
                return value.join(", ")
        }
        if (value === null || value === undefined)
            return ""
        return String(value)
    }

    function changeDetail(changes) {
        var order = ["name", "unit", "buying_price", "selling_price", "stock", "reorder_level", "tags"]
        var labels = {
            name: qsTr("Name"),
            unit: qsTr("Unit"),
            buying_price: qsTr("Buying price"),
            selling_price: qsTr("Selling price"),
            stock: qsTr("Stock"),
            reorder_level: qsTr("Reorder level"),
            tags: qsTr("Tags")
        }
        var lines = []
        for (var i = 0; i < order.length; i++) {
            var key = order[i]
            if (!changes || !changes[key])
                continue
            lines.push(labels[key] + ": " + formatValue(key, changes[key].from)
                       + " " + qsTr("to") + " " + formatValue(key, changes[key].to))
        }
        if (!lines.length)
            return qsTr("No fields change")
        return lines.join("\n")
    }

    function errorText(item) {
        var message = item.message || ""
        if (!item.row)
            return message
        if (item.column && item.column !== "file" && item.column !== "header" && item.column !== "row")
            return qsTr("Row %1, %2: %3").arg(item.row).arg(item.column).arg(message)
        return qsTr("Row %1: %2").arg(item.row).arg(message)
    }

    function showErrors(errors) {
        errorModel.clear()
        createModel.clear()
        updateModel.clear()
        unchangedCount = 0
        previewReady = false
        var list = errors || []
        for (var i = 0; i < list.length; i++)
            errorModel.append({ line: errorText(list[i]) })
    }

    function showPlan(data) {
        errorModel.clear()
        createModel.clear()
        updateModel.clear()
        var errors = (data && data.errors) ? data.errors : []
        if (errors.length) {
            showErrors(errors)
            return
        }

        var creates = (data && data.creates) ? data.creates : []
        var updates = (data && data.updates) ? data.updates : []
        var unchanged = (data && data.unchanged) ? data.unchanged : []
        for (var i = 0; i < creates.length; i++) {
            var item = creates[i]
            createModel.append({
                line: qsTr("Row %1 · %2 %3 · stock %4")
                      .arg(item.row)
                      .arg(item.unit || "")
                      .arg(item.name || "")
                      .arg(item.stock)
            })
        }
        for (var u = 0; u < updates.length; u++) {
            var change = updates[u]
            updateModel.append({
                title: qsTr("Row %1 · %2").arg(change.row).arg(change.name || ""),
                detail: changeDetail(change.changes)
            })
        }
        unchangedCount = unchanged.length
        previewReady = creates.length + updates.length + unchanged.length > 0
    }

    function loadFile(fileUrl) {
        clearReview()
        var parsed = dsController.parseStockImport(String(fileUrl))
        fileName = parsed.fileName || ""
        if (!parsed.ok) {
            showErrors(parsed.errors || [])
            return
        }
        parsedRows = parsed.rows || []
        dryRun()
    }

    function dryRun() {
        if (!parsedRows || parsedRows.length === 0)
            return
        importRequest.clear()
        importRequest.body = {
            dry_run: true,
            rows: parsedRows
        }
        var res = importRequest.send()
        if (!res || res.status !== 200) {
            var message = (res && res.data && res.data.message)
                    ? res.data.message
                    : qsTr("The sheet could not be checked.")
            showErrors([{ row: 0, column: "file", message: message }])
            return
        }
        showPlan(res.data)
    }

    function commitImport() {
        if (!previewReady || !parsedRows || parsedRows.length === 0)
            return
        if (!dsPermissionManager.canCreateInventory || !dsPermissionManager.canUpdateInventory) {
            showPermissionDeniedWarning(toast)
            return
        }
        importRequest.clear()
        importRequest.body = {
            dry_run: false,
            rows: parsedRows
        }
        var res = importRequest.send()
        if (res && res.status === 200) {
            var created = res.data.created || 0
            var updated = res.data.updated || 0
            root.imported(created, updated)
            root.close()
            return
        }
        if (res && res.data && res.data.errors && res.data.errors.length) {
            showPlan(res.data)
            return
        }
        var message = (res && res.data && res.data.message)
                ? res.data.message
                : qsTr("The import was not saved. Nothing was changed.")
        toast.error(message)
    }

    function downloadSample() {
        var path = dsController.saveStockImportSample()
        if (!path) {
            toast.error(qsTr("The sample workbook could not be saved."))
            return
        }
        if (dsController.openContainingFolder(path))
            toast.success(qsTr("Sample workbook saved"))
        else
            toast.success(qsTr("Sample saved to ") + path)
    }

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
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
                    text: qsTr("Import stock")
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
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

            Rectangle {
                height: 1
                color: Theme.shadowColor
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing
                spacing: Theme.smSpacing

                DsButton {
                    iconType: IconType.download
                    text: qsTr("Download sample")
                    onClicked: root.downloadSample()
                }

                DsButton {
                    iconType: IconType.fileSpreadsheet
                    text: qsTr("Choose file")
                    onClicked: fileDialog.open()
                }

                DsLabel {
                    Layout.fillWidth: true
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                    elide: Text.ElideMiddle
                    text: root.fileName === ""
                          ? qsTr("Excel workbook (.xlsx) in the sample layout")
                          : root.fileName
                }
            }

            Rectangle {
                visible: root.previewReady
                Layout.fillWidth: true
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing
                Layout.preferredHeight: warningLabel.implicitHeight + Theme.baseSpacing
                color: Theme.warningAltColor
                radius: Theme.btnRadius

                DsLabel {
                    id: warningLabel
                    width: parent.width - 2 * Theme.baseSpacing
                    anchors.centerIn: parent
                    wrapMode: Text.WordWrap
                    fontSize: Theme.smFontSize
                    color: Theme.txtPrimaryColor
                    text: qsTr("Import replaces data on products that already exist. A matching barcode, or a matching SKU when the barcode cell is empty, overwrites that product's name, unit, buying price, selling price, stock, reorder level, and tags. The stock figure becomes the on-hand count. It is not added to the quantity you already have. New rows are added. Nothing is saved until you choose Import, and any error cancels the whole sheet.")
                }
            }

            ScrollView {
                id: reviewScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing
                clip: true

                    Column {
                    width: reviewScroll.width
                    spacing: Theme.smSpacing

                    Repeater {
                        model: errorModel
                        delegate: DsLabel {
                            required property string line
                            width: parent.width
                            wrapMode: Text.WordWrap
                            fontSize: Theme.baseFontSize
                            color: Theme.dangerColor
                            text: line
                        }
                    }

                    DsLabel {
                        visible: createModel.count > 0
                        fontSize: Theme.h2
                        color: Theme.txtPrimaryColor
                        text: qsTr("Will be added")
                    }

                    Repeater {
                        model: createModel
                        delegate: DsLabel {
                            required property string line
                            width: parent.width
                            wrapMode: Text.WordWrap
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            text: line
                        }
                    }

                    DsLabel {
                        visible: updateModel.count > 0
                        fontSize: Theme.h2
                        color: Theme.txtPrimaryColor
                        text: qsTr("Will be replaced")
                    }

                    Repeater {
                        model: updateModel
                        delegate: Column {
                            required property string title
                            required property string detail
                            width: parent.width
                            spacing: Theme.xsSpacing

                            DsLabel {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                fontSize: Theme.baseFontSize
                                isBold: true
                                color: Theme.txtPrimaryColor
                                text: title
                            }

                            DsLabel {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                fontSize: Theme.smFontSize
                                color: Theme.txtHintColor
                                text: detail
                            }
                        }
                    }

                    DsLabel {
                        visible: root.unchangedCount > 0
                        width: parent.width
                        wrapMode: Text.WordWrap
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        text: qsTr("%1 already match the sheet and will be left as they are.").arg(root.unchangedCount)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing
                Layout.bottomMargin: Theme.baseSpacing

                Item { Layout.fillWidth: true; height: 1 }

                DsButton {
                    busy: importRequest.running
                    enabled: root.previewReady
                             && dsPermissionManager.canCreateInventory
                             && dsPermissionManager.canUpdateInventory
                    iconType: IconType.fileImport
                    text: qsTr("Import")
                    bgColor: Theme.baseColor
                    borderWidth: 1
                    borderColor: Theme.baseAlt3Color
                    onClicked: root.commitImport()
                }
            }
        }
    }

    ListModel { id: errorModel }
    ListModel { id: createModel }
    ListModel { id: updateModel }

    DsToast { id: toast }

    Requests {
        id: importRequest
        method: "POST"
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/import-stock"
    }

    FileDialog {
        id: fileDialog
        title: qsTr("Choose a stock sheet")
        folder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        fileMode: FileDialog.OpenFile
        nameFilters: [qsTr("Excel workbook (*.xlsx)")]
        onAccepted: root.loadFile(file)
    }
}
