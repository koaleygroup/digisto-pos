import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"
import "../popups"

DsPage {
    id: root
    title: ""
    headerShown: false

    property int activeTab: 0
    property int consumedSerial: -1
    property real pageNo: 1
    property real totalPages: 0
    property real totalItems: 0
    property real itemsPerPage: 100
    property string sortByKey: "name"
    property bool sortAsc: true
    property ListModel datamodel: ListModel {}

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
                text: qsTr("People")
                Layout.alignment: Qt.AlignVCenter
            }

            DsLabel {
                fontSize: Theme.h1
                color: Theme.txtHintColor
                text: qsTr("/")
                Layout.alignment: Qt.AlignVCenter
            }

            DsLabel {
                fontSize: Theme.h2
                color: Theme.txtPrimaryColor
                text: activeTab === 0 ? qsTr("Approved Accounts") : qsTr("Credit Payments")
                Layout.alignment: Qt.AlignVCenter
            }

            DsIconButton {
                enabled: !listrequest.running
                iconType: IconType.reload
                textColor: Theme.txtPrimaryColor
                bgColor: "transparent"
                bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                radius: height/2
                Layout.alignment: Qt.AlignVCenter
                onClicked: reloadCurrent()
            }

            Item { Layout.fillWidth: true; height: 1 }
        }

        Flow {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.baseSpacing
            Layout.rightMargin: Theme.baseSpacing
            Layout.preferredHeight: childrenRect.height
            spacing: Theme.smSpacing

            DsButton {
                visible: activeTab === 0 && dsPermissionManager.canCreateCreditors
                iconType: IconType.userPlus
                text: qsTr("New creditor")
                onClicked: openNewCreditor()
            }

            DsButton {
                visible: activeTab === 0 && dsPermissionManager.canUpdateCreditors
                iconType: IconType.receiptRefund
                text: qsTr("Record repayment")
                onClicked: openRepayment()
            }

            DsButton {
                visible: activeTab === 0
                iconType: IconType.creditCardPay
                text: qsTr("Credit payments")
                onClicked: showPayments()
            }

            DsButton {
                visible: activeTab === 1 && dsPermissionManager.canUpdateCreditors
                iconType: IconType.plus
                text: qsTr("Add repayment")
                onClicked: openRepayment()
            }

            DsButton {
                visible: activeTab === 1
                iconType: IconType.userDollar
                text: qsTr("Creditors")
                onClicked: showCreditors()
            }
        }

        DsSearchInputNoPopup {
            id: searchInput
            busy: listrequest.running
            placeHolderText: activeTab === 0
                             ? qsTr("Search creditors by name, mobile, or ID…")
                             : qsTr("Search payments by creditor or sale…")
            Layout.preferredHeight: Theme.lgBtnHeight
            Layout.fillWidth: true
            Layout.leftMargin: Theme.baseSpacing
            Layout.rightMargin: Theme.baseSpacing
            onAccepted: {
                pageNo = 1
                reloadCurrent()
            }
        }

        DsTable {
            id: table
            Layout.fillWidth: true
            Layout.fillHeight: true
            headerModel: activeTab === 0 ? creditorsHeader : paymentsHeader
            dataModel: datamodel
            busy: listrequest.running
            pageNo: root.pageNo - 1
            itemsPerPage: root.itemsPerPage
            accessAllowed: dsPermissionManager.canViewCreditors

            onSortBy: function(key) {
                if (key === sortByKey)
                    sortAsc = !sortAsc
                else
                    sortAsc = true
                sortByKey = key
                reloadCurrent()
            }

            onCurrentIndexChanged: {
                if (currentIndex < 0)
                    return
                // Payments tab: open audit for that creditor.
                if (activeTab === 1) {
                    var row = datamodel.get(currentIndex)
                    if (row.creditor_id) {
                        auditDrawer.creditor = {
                            id: row.creditor_id,
                            name: row.creditor_name,
                            balance: row.balance_after
                        }
                        auditDrawer.open()
                    }
                }
            }

            onDelegateActionButtonSelected: function(index, data) {
                if (activeTab !== 0)
                    return
                // Snapshot plain object — ListModel rows are not stable across reloads.
                var creditor = {
                    id: data.id,
                    name: data.name,
                    email: data.email,
                    mobile: data.mobile,
                    id_number: data.id_number,
                    notes: data.notes,
                    approved: !!data.approved,
                    balance: Number(data.balance || 0),
                    organization: data.organization
                }
                var pos = table.mapToItem(Overlay.overlay, Math.max(0, table.width - 280), 90)
                contextMenu.openFor(creditor, index, pos.x, pos.y)
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.btnHeight
            Layout.bottomMargin: Theme.baseSpacing

            DsBusyIndicator {
                width: Theme.btnHeight
                height: Theme.btnHeight
                running: listrequest.running
                visible: running
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: Theme.baseSpacing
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
                    enabled: pageNo > 1 && !listrequest.running
                    iconType: IconType.arrowLeft
                    textColor: Theme.txtPrimaryColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                    bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                    onClicked: {
                        pageNo -= 1
                        reloadCurrent()
                    }
                }

                DsLabel {
                    text: `${pageNo} / ${Math.max(totalPages, 1)}`
                    color: Theme.txtHintColor
                    fontSize: Theme.smFontSize
                    anchors.verticalCenter: parent.verticalCenter
                }

                DsIconButton {
                    enabled: pageNo < totalPages && !listrequest.running
                    iconType: IconType.arrowRight
                    textColor: Theme.txtPrimaryColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                    bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                    onClicked: {
                        pageNo += 1
                        reloadCurrent()
                    }
                }
            }
        }
    }

    ListModel {
        id: creditorsHeader
        ListElement { title: qsTr("Name"); sortable: true; width: 220; flex: 2; value: "name" }
        ListElement { title: qsTr("ID No."); sortable: true; width: 140; flex: 1; value: "id_number" }
        ListElement { title: qsTr("Mobile"); sortable: false; width: 160; flex: 1; value: "mobile_label" }
        ListElement { title: qsTr("Approved"); sortable: true; width: 110; flex: 1; value: "approved_label" }
        ListElement { title: qsTr("Balance"); sortable: true; width: 140; flex: 1; value: "balance_label" }
    }

    ListModel {
        id: paymentsHeader
        ListElement { title: qsTr("When"); sortable: true; width: 180; flex: 1; value: "created_label" }
        ListElement { title: qsTr("Creditor"); sortable: true; width: 180; flex: 2; value: "creditor_name" }
        ListElement { title: qsTr("Type"); sortable: true; width: 130; flex: 1; value: "entry_type_label" }
        ListElement { title: qsTr("Amount"); sortable: true; width: 130; flex: 1; value: "amount_label" }
        ListElement { title: qsTr("Balance After"); sortable: false; width: 140; flex: 1; value: "balance_after_label" }
        ListElement { title: qsTr("Method"); sortable: false; width: 110; flex: 1; value: "payment_method" }
    }

    DsNewCreditorDrawer {
        id: newCreditorDrawer
        onCreditorAdded: reloadCurrent()
    }

    DsCreditRepayDrawer {
        id: repayDrawer
        onRepaid: {
            reloadCurrent()
            if (auditDrawer.opened)
                auditDrawer.loadAudit()
        }
    }

    DsCreditorAuditDrawer {
        id: auditDrawer
        onClosed: table.currentIndex = -1
        onRequestRepayment: function(c) {
            openRepayment(c, true)
        }
    }

    DsCreditorContextMenu {
        id: contextMenu
        parent: Overlay.overlay
        onViewAudit: function(c) {
            auditDrawer.creditor = c
            auditDrawer.open()
        }
        onRecordRepayment: function(c) {
            openRepayment(c, true)
        }
        onToggleApproved: function(c) {
            setCreditorApproved(c, !c.approved)
        }
        onDeleteCreditor: function(c) {
            confirmDeleteCreditor(c)
        }
    }

    Requests {
        id: listrequest
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: mutrequest
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    function formatMobile(mobile) {
        if (!mobile)
            return "--"
        if (typeof mobile === "object")
            return ((mobile.dial_code || "") + " " + (mobile.number || "")).trim() || "--"
        return String(mobile)
    }

    function entryTypeLabel(type) {
        switch (type) {
        case "sale_credit": return qsTr("Sale on credit")
        case "repayment": return qsTr("Repayment")
        case "adjustment": return qsTr("Adjustment")
        default: return type || "--"
        }
    }

    function reloadCurrent() {
        if (activeTab === 0)
            getCreditors()
        else
            getCreditPayments()
    }

    function setCreditorApproved(creditor, approved) {
        if (!creditor || !creditor.id)
            return
        if (!dsPermissionManager.canUpdateCreditors) {
            showPermissionDeniedWarning(toast)
            return
        }

        mutrequest.clear()
        mutrequest.method = "PATCH"
        mutrequest.path = `/api/collections/creditors/records/${creditor.id}`
        mutrequest.body = { approved: !!approved }
        var res = mutrequest.send()
        if (res.status === 200) {
            toast.success(approved
                          ? qsTr("Creditor approved for credit sales")
                          : qsTr("Creditor disapproved for credit sales"))
            reloadCurrent()
        } else {
            toast.error(Utils.error(res))
        }
    }

    function confirmDeleteCreditor(creditor) {
        if (!creditor || !creditor.id)
            return
        if (Math.abs(Number(creditor.balance || 0)) >= 0.0001) {
            showMessage(qsTr("Cannot delete"),
                        qsTr("Only creditors with a zero balance can be deleted."))
            return
        }
        if (!dsPermissionManager.canDeleteCreditors) {
            showPermissionDeniedWarning(toast)
            return
        }

        deleteConfirm.targetCreditor = creditor
        deleteConfirm.open()
    }

    function deleteCreditorNow(creditor) {
        mutrequest.clear()
        mutrequest.method = "DELETE"
        mutrequest.path = `/api/collections/creditors/records/${creditor.id}`
        mutrequest.body = {}
        var res = mutrequest.send()
        if (res.status === 200 || res.status === 204) {
            toast.success(qsTr("Creditor deleted"))
            reloadCurrent()
        } else {
            toast.error(Utils.error(res))
        }
    }

    Popup {
        id: deleteConfirm
        modal: true
        width: 420
        padding: Theme.baseSpacing
        x: (mainApp.width - width) / 2
        y: (mainApp.height - height) / 2
        property var targetCreditor: null

        background: Rectangle {
            color: Theme.bodyColor
            radius: Theme.btnRadius
        }

        contentItem: Column {
            spacing: Theme.smSpacing
            width: deleteConfirm.availableWidth

            DsLabel {
                width: parent.width
                text: qsTr("Delete Creditor")
                fontSize: Theme.h1
                color: Theme.txtHintColor
            }

            DsLabel {
                width: parent.width
                wrapMode: Text.WordWrap
                text: deleteConfirm.targetCreditor
                      ? qsTr("Delete \"%1\"? This cannot be undone.")
                            .arg(deleteConfirm.targetCreditor.name || "")
                      : ""
                color: Theme.txtPrimaryColor
                fontSize: Theme.baseFontSize
            }

            Row {
                spacing: Theme.smSpacing
                anchors.right: parent.right

                DsButton {
                    text: qsTr("Cancel")
                    bgColor: Theme.baseAlt1Color
                    onClicked: deleteConfirm.close()
                }

                DsButton {
                    text: qsTr("Delete")
                    textColor: Theme.dangerColor
                    bgColor: Theme.dangerAltColor
                    onClicked: {
                        var c = deleteConfirm.targetCreditor
                        deleteConfirm.close()
                        deleteCreditorNow(c)
                    }
                }
            }
        }
    }

    function getCreditors() {
        if (!dsPermissionManager.canViewCreditors) {
            showPermissionDeniedWarning(toast)
            return
        }

        var txt = searchInput.text.trim()
        var filter = txt === "" ? "" : `(name ~ '${txt}' || id_number ~ '${txt}' || email ~ '${txt}')`
        if (dsController.workspaceId && dsController.workspaceId !== "")
            filter = `organization='${dsController.workspaceId}'` + (filter === "" ? "" : ` && ${filter}`)

        listrequest.clear()
        listrequest.path = "/api/collections/creditors/records"
        listrequest.method = "GET"
        listrequest.query = {
            page: pageNo,
            perPage: itemsPerPage,
            sort: `${sortAsc ? "+" : "-"}${sortByKey}`,
            filter: filter
        }
        var res = listrequest.send()
        datamodel.clear()
        table.currentIndex = -1

        if (res.status === 200) {
            var data = res.data || {}
            pageNo = data.page || 1
            totalPages = data.totalPages || 1
            totalItems = data.totalItems || 0
            var items = data.items || []
            for (var i = 0; i < items.length; i++) {
                var row = items[i]
                row.mobile_label = formatMobile(row.mobile)
                row.approved_label = row.approved ? qsTr("Yes") : qsTr("No")
                row.balance_label = orgCurrency.symbol + " " + Utils.commafy(row.balance || 0)
                datamodel.append(row)
            }
        } else if (res.status === 0) {
            toast.error(qsTr("Could not connect to the server."))
        } else {
            toast.error(Utils.error(res))
        }
    }

    function getCreditPayments() {
        if (!dsPermissionManager.canViewCreditors) {
            showPermissionDeniedWarning(toast)
            return
        }

        var txt = searchInput.text.trim()
        var filter = txt === "" ? "" : `(creditor_name ~ '${txt}' || sales_id ~ '${txt}' || notes ~ '${txt}')`
        if (dsController.workspaceId && dsController.workspaceId !== "")
            filter = `organization='${dsController.workspaceId}'` + (filter === "" ? "" : ` && ${filter}`)

        listrequest.clear()
        listrequest.path = "/api/collections/credit_payments/records"
        listrequest.method = "GET"
        listrequest.query = {
            page: pageNo,
            perPage: itemsPerPage,
            sort: `${sortAsc ? "+" : "-"}${sortByKey}`,
            filter: filter
        }
        var res = listrequest.send()
        datamodel.clear()
        table.currentIndex = -1

        if (res.status === 200) {
            var data = res.data || {}
            pageNo = data.page || 1
            totalPages = data.totalPages || 1
            totalItems = data.totalItems || 0
            var items = data.items || []
            for (var i = 0; i < items.length; i++) {
                var row = items[i]
                var amount = Number(row.amount || 0)
                var signed = (row.entry_type === "repayment") ? -amount : amount
                row.created_label = Qt.formatDateTime(new Date(row.created), "ddd MMM d, yyyy hh:mm AP")
                row.entry_type_label = entryTypeLabel(row.entry_type)
                row.amount_label = (signed < 0 ? "-" : "+") + " " + orgCurrency.symbol + " " + Utils.commafy(amount)
                row.balance_after_label = orgCurrency.symbol + " " + Utils.commafy(row.balance_after || 0)
                row.payment_method = row.payment_method || "--"
                datamodel.append(row)
            }
        } else if (res.status === 0) {
            toast.error(qsTr("Could not connect to the server."))
        } else {
            toast.error(Utils.error(res))
        }
    }

    Connections {
        target: globalModels
        function onPendingActionChanged() { consumeNav() }
    }

    Component.onCompleted: {
        if (!consumeNav())
            reloadCurrent()
    }

    function showCreditors() {
        activeTab = 0
        pageNo = 1
        sortByKey = "name"
        sortAsc = true
        reloadCurrent()
    }

    function showPayments() {
        activeTab = 1
        pageNo = 1
        sortByKey = "created"
        sortAsc = false
        reloadCurrent()
    }

    function openNewCreditor() {
        newCreditorDrawer.open()
    }

    function openRepayment(creditor, lock) {
        repayDrawer.creditor = creditor || null
        repayDrawer.lockCreditor = !!lock
        repayDrawer.open()
    }

    function consumeNav() {
        var action = globalModels.pendingAction
        if (!action || action.view !== "creditors" || action.serial === consumedSerial)
            return false
        consumedSerial = action.serial
        if (action.action === "payments") {
            showPayments()
            return true
        }
        if (action.action === "new") {
            showCreditors()
            openNewCreditor()
            return true
        }
        if (action.action === "repay") {
            showCreditors()
            openRepayment()
            return true
        }
        showCreditors()
        return true
    }
}
