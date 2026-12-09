import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

DsPopup {
    id: root
    width: mainApp.width * 0.7
    height: mainApp.height * 0.7
    modal: true
    closePolicy: Popup.NoAutoClose

    property real pageNo: 1
    property real totalPages: 0
    property real totalItems: 0
    property real itemsPerPage: 100

    property string sortByKey: "created"
    property bool sortAsc: true

    property ListModel datamodel: ListModel{}

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
    }

    contentItem: Item {
        anchors.fill: parent

        ColumnLayout {
            spacing: Theme.baseSpacing
            anchors.fill: parent

            RowLayout { // Header
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.btnHeight
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing
                Layout.topMargin: Theme.xsSpacing

                DsLabel {
                    fontSize: Theme.h1
                    color: Theme.txtPrimaryColor
                    text: qsTr("Receipts")
                    Layout.alignment: Qt.AlignVCenter
                }

                DsIconButton {
                    enabled: !getsupplysrequest.running
                    iconType: IconType.reload
                    textColor: Theme.txtPrimaryColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                    bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                    radius: height/2
                    Layout.alignment: Qt.AlignVCenter

                    onClicked: getSupplys()
                }

                Item {
                    Layout.fillWidth: true
                    height: 1
                }

                DsButton {
                    visible: dsPermissionManager.canCreateSupply
                    enabled: dsPermissionManager.canCreateSupply
                    iconType: IconType.tablePlus
                    text: qsTr("Goods in")
                    onClicked: newsupplypopup.open()
                }

                DsIconButton {
                    iconType: IconType.x
                    textColor: Theme.txtPrimaryColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                    bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                    radius: height/2
                    Layout.alignment: Qt.AlignVCenter

                    onClicked: root.close()
                }
            } // Header

            DsSearchInputNoPopup {
                id: dsSearchInput
                busy: getsupplysrequest.running
                placeHolderText: qsTr("Search receipts by supplier or amount")
                Layout.preferredHeight: Theme.lgBtnHeight
                Layout.fillWidth: true
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing

                onAccepted: (txt) => getSupplys(txt)
            }

            DsTable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing

                headerModel: headermodel
                dataModel: root.datamodel
                busy: getsupplysrequest.running

                onSortBy: function(key) {
                    if(key===sortByKey) {
                        sortAsc = !sortAsc;
                    } else {
                        sortAsc = true;
                    }

                    sortByKey = key;

                    getSupplys()
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.btnHeight
                Layout.bottomMargin: Theme.baseSpacing

                DsBusyIndicator {
                    width: Theme.btnHeight
                    height: Theme.btnHeight
                    running: getsupplysrequest.running
                    visible: running
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                }

                Row {
                    spacing: Theme.btnRadius
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.baseSpacing

                    DsLabel {
                        text: qsTr("Total Items  ") + `${totalItems}  `
                        color: Theme.txtHintColor
                        fontSize: Theme.smFontSize
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DsIconButton {
                        enabled: pageNo>1 && !getsupplysrequest.running
                        iconType: IconType.arrowLeft
                        textColor: Theme.txtPrimaryColor
                        bgColor: "transparent"
                        bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                        bgDown: withOpacity(Theme.baseAlt1Color, 0.6)

                        onClicked: {
                            pageNo -= 1
                            getSupplys()
                        }
                    }

                    DsLabel {
                        text: `${pageNo} / ${totalPages}`
                        color: Theme.txtHintColor
                        fontSize: Theme.smFontSize
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DsIconButton {
                        enabled: pageNo<totalPages && !getsupplysrequest.running
                        iconType: IconType.arrowRight
                        textColor: Theme.txtPrimaryColor
                        bgColor: "transparent"
                        bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                        bgDown: withOpacity(Theme.baseAlt1Color, 0.6)

                        onClicked: {
                            pageNo += 1
                            getSupplys()
                        }
                    }
                }
            }
        }
    }

    ListModel {
        id: headermodel

        ListElement {
            title: qsTr("Date")
            sortable: true
            width: 220
            flex: 2
            value: "created"
            formatBy: (dt) => Qt.formatDateTime(new Date(dt), 'ddd MMM dd, yyyy hh:mm ap')
        }

        ListElement {
            title: qsTr("Supplier")
            sortable: true
            width: 220
            flex: 2
            value: "supplier_name"
        }

        ListElement {
            title: qsTr("Items")
            sortable: true
            width: 100
            flex: 1
            value: "item_count"
        }

        ListElement {
            title: qsTr("Amount")
            sortable: true
            width: 150
            flex: 1
            value: "amount"
            formatBy: (amount) => `${orgCurrency.symbol} ${amount}`
        }
    }

    Requests {
        id: getsupplysrequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/api/collections/supply/records"
    }

    Requests {
        id: getsuppliersrequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/api/collections/suppliers/records"
    }

    function supplierNames() {
        var names = {}
        getsuppliersrequest.clear()
        var query = { perPage: 500 }
        if (dsController.workspaceId && dsController.workspaceId !== "")
            query.filter = `organization='${dsController.workspaceId}'`
        getsuppliersrequest.query = query
        var res = getsuppliersrequest.send()
        if (res.status !== 200 || !res.data || !res.data.items)
            return names
        var items = res.data.items
        for (var i = 0; i < items.length; i++)
            names[items[i].id] = items[i].name || ""
        return names
    }

    function itemCount(products) {
        if (!products || typeof products === "string")
            return 0
        return products.length || 0
    }

    function getSupplys(txt='') {
        var needle = (txt || "").trim().toLowerCase()
        var filter = ""
        if (dsController.workspaceId && dsController.workspaceId !== "")
            filter = `organization='${dsController.workspaceId}'`

        var names = supplierNames()
        getsupplysrequest.clear()
        getsupplysrequest.query = {
            page: pageNo,
            perPage: itemsPerPage,
            sort: `${ sortAsc ? '+' : '-' }${ sortByKey }`,
            filter
        }
        var res = getsupplysrequest.send()
        root.datamodel.clear()

        if (res.status === 200) {
            var data = res.data
            var items = data.items || []
            var rows = []
            for (var i = 0; i < items.length; i++) {
                var supply = items[i]
                var supplierId = supply.supplier || ""
                var supplierName = names[supplierId] || (supplierId === "" ? qsTr("No supplier") : supplierId)
                if (needle !== ""
                        && supplierName.toLowerCase().indexOf(needle) < 0
                        && String(supply.amount).indexOf(needle) < 0)
                    continue
                rows.push({
                    created: supply.created,
                    supplier_name: supplierName,
                    item_count: itemCount(supply.products),
                    amount: supply.amount
                })
            }
            rows.sort(function(a, b) {
                var left = a[sortByKey]
                var right = b[sortByKey]
                if (sortByKey === "amount" || sortByKey === "item_count") {
                    left = Number(left) || 0
                    right = Number(right) || 0
                } else {
                    left = String(left || "")
                    right = String(right || "")
                }
                if (left === right)
                    return 0
                var order = left > right ? 1 : -1
                return sortAsc ? order : -order
            })

            pageNo = data.page || pageNo
            totalItems = needle === "" ? (data.totalItems || rows.length) : rows.length
            totalPages = data.totalPages || 1
            if (needle !== "")
                totalPages = 1
            for (var r = 0; r < rows.length; r++)
                root.datamodel.append(rows[r])
        } else if (res.status === 403) {
            showMessage(qsTr("Receipts"),
                        qsTr("You do not have access to goods-in receipts."))
        } else {
            showMessage(qsTr("Receipts"),
                        `${res.status.toString()} - ${res.data.message}`)
        }
    }

    // New Supply Addition
    DsNewSupplyPopup {
        id: newsupplypopup
    }

    // MessageBox popup for warnings/errors/info
    DsMessageBox {
        id: messageBox
    }

    function showMessage(title="", info="") {
        messageBox.title = title
        messageBox.info = info
        messageBox.open()
    }

    onOpened: getSupplys()
}
