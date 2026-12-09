import QtQuick
import QtQuick.Controls.Basic as QQCB
import QtQuick.Layouts
import app.digisto.modules

import "../controls"
import "../popups"
import "../js/main.js" as Djs

DsPage {
    id: tellerpage
    title: ""
    headerShown: false

    property ListModel searchModel: ListModel{}
    property ListModel cartModel: ListModel{}
    property real checkoutTotals: 0
    property string shiftLabel: qsTr("No shift is open")
    property bool shiftOpen: false
    property var stockProduct: null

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
                text: qsTr("Sell")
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
                text: (globalModels.businessSettings && globalModels.businessSettings.vertical === "restaurant")
                      ? qsTr("By category")
                      : qsTr("Scan or search")
                Layout.alignment: Qt.AlignVCenter
            }

            DsLabel {
                text: shiftLabel
                color: Theme.txtHintColor
                fontSize: Theme.smFontSize
                elide: DsLabel.ElideRight
                Layout.fillWidth: true
            }

            DsButton {
                visible: dsPermissionManager.canUpdateInventory
                text: qsTr("Stock")
                enabled: tellerpage.shiftOpen
                onClicked: stockPopup.open()
            }

            DsButton {
                text: qsTr("Log out")
                onClicked: Djs.logout()
            }

            Rectangle {
                height: Theme.lgBtnHeight
                border.width: 1
                border.color: Theme.dangerAltColor
                color: "transparent"
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: totalsrow.width

                Row {
                    id: totalsrow
                    height: parent.height

                    Rectangle {
                        height: parent.height
                        width: 100
                        radius: Theme.btnRadius
                        color: Theme.dangerAltColor

                        DsLabel {
                            text: qsTr("TOTALS")
                            fontSize: Theme.h2
                            color: Theme.txtPrimaryColor
                            isBold: true
                            anchors.centerIn: parent
                        }
                    }

                    DsLabel {
                        text: `${orgCurrency.symbol} ${checkoutTotals}`
                        fontSize: Theme.h1
                        color: Theme.txtPrimaryColor
                        isBold: true
                        leftPadding: Theme.baseSpacing
                        rightPadding: Theme.baseSpacing
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            DsButton {
                enabled: cartModel.count > 0 &&
                         dsPermissionManager.canCreateSales &&
                         tellerpage.shiftOpen
                iconType: IconType.basketShare
                text: qsTr("Checkout")
                Layout.preferredHeight: Theme.lgBtnHeight

                onClicked: {
                    if(dsPermissionManager.canCreateSales) {
                        checkoutpopup.open()
                        checkoutpopup.totals = checkoutTotals
                        checkoutpopup.model = cartModel
                    } else {
                        toast.warning("You don't have permissions to do this action!")
                    }
                }
            }
        }

        DsSearchInput {
            id: dsSearchInput
            model: searchModel
            searchEnabled: dsPermissionManager.canCreateSales && tellerpage.shiftOpen
            busy: searchitemrequest.running
            placeHolderText: qsTr("What are you looking for?")
            Layout.preferredHeight: Theme.lgBtnHeight
            Layout.fillWidth: true
            Layout.leftMargin: Theme.baseSpacing
            Layout.rightMargin: Theme.baseSpacing

            onTextChanged: function (text) {
                searchItem(text)
            }

            onEnabledChanged: console.log('Enabled Changed: ', enabled, dsPermissionManager.canCreateSales)

            onAccepted: function(obj) {
                var quantity = 1;
                var cartObj = {
                    id: obj.id,
                    collectionId: obj.collectionId,
                    fullname: `${obj.unit} ${obj.name}`,
                    name: obj.name,
                    unit: obj.unit,
                    barcode: obj.barcode,
                    buying_price: obj.buying_price,
                    selling_price: obj.selling_price,
                    stock: obj.stock,
                    thumbnail: obj.thumbnail,
                    organization: obj.organization,
                    quantity,
                    subtotal: quantity * obj.selling_price
                }

                // Push new item to cart model
                cartModel.append(cartObj)

                // Recalculate cart totals on append
                calculateTotals()

                // Force the current index for the table to
                // remain on last added item, that way the
                // added item can be edited immediately
                table.currentIndex = cartModel.count - 1
                if(table.currentIndex >= 0)
                    table.selectionChanged(table.currentIndex, cartModel.get(table.currentIndex))
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            DsTable {
                id: table
                headerModel: ListModel{ id: headermodel }
                dataModel: cartModel
                busy: searchitemrequest.running
                headerAcionIconType: IconType.eraser
                delegateActionIconType: IconType.shoppingBagEdit
                accessAllowed: dsPermissionManager.canCreateSales
                anchors.fill: parent

                onHeaderActionButtonSelected: {
                    table.currentIndex = -1
                    cartModel.clear()
                    calculateTotals()
                }

                onDelegateActionButtonSelected: function(index, model) {
                    currentIndex=index;
                    selectionChanged(index, model);
                }

                onCurrentIndexChanged: if(table.currentIndex===-1)
                                           selectedObjectItem.selectedObject=null

                onSelectionChanged: function(_, obj) {
                    selectedObjectItem.selectedObject={
                        id: obj.id,
                        collectionId: obj.collectionId,
                        fullname: `${obj.unit} ${obj.name}`,
                        name: obj.name,
                        unit: obj.unit,
                        barcode: obj.barcode,
                        buying_price: obj.buying_price,
                        selling_price: obj.selling_price,
                        stock: obj.stock,
                        thumbnail: obj.thumbnail,
                        organization: obj.organization,
                        quantity: obj.quantity,
                        subtotal: obj.quantity * obj.selling_price
                    }
                }

                // Build headers
                Component.onCompleted: addheaders()
            }

        }

        Rectangle {
            id: selectedObjectItem
            color: Theme.shadowColor
            radius: Theme.btnRadius
            visible: selectedObject
            implicitHeight: selectedObject ? Theme.lgBtnHeight : 0
            Layout.fillWidth: true
            Layout.leftMargin: Theme.smSpacing
            Layout.rightMargin: Theme.smSpacing
            Layout.bottomMargin: Theme.baseSpacing

            Behavior on implicitHeight { NumberAnimation {} }

            property var selectedObject: null

            DsBusyIndicator {
                width: Theme.btnHeight
                height: Theme.btnHeight
                running: searchitemrequest.running
                visible: running
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
            }

            RowLayout {
                spacing: Theme.btnRadius
                anchors.fill: parent
                anchors.rightMargin: Theme.xsSpacing/2
                anchors.leftMargin: Theme.xsSpacing/2

                property alias obj: selectedObjectItem.selectedObject

                DsIconButton {
                    enabled: !searchitemrequest.running
                    iconType: IconType.x
                    textColor: Theme.dangerColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.dangerAltColor, 0.8)
                    bgDown: withOpacity(Theme.dangerAltColor, 0.6)
                    radius: height/2
                    Layout.alignment: Qt.AlignVCenter

                    onClicked: table.currentIndex=-1
                }

                DsLabel {
                    text: qsTr("Name")
                    color: Theme.txtHintColor
                    fontSize: Theme.lgFontSize
                    rightPadding: Theme.smSpacing
                    Layout.alignment: Qt.AlignVCenter
                    Layout.leftMargin: Theme.smSpacing
                }

                DsLabel {
                    text: parent.obj ? `${parent.obj.unit} ${parent.obj.name}` : ""
                    color: Theme.txtPrimaryColor
                    fontSize: Theme.lgFontSize
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                }

                DsLabel {
                    text: qsTr("Quantity")
                    color: Theme.txtHintColor
                    fontSize: Theme.lgFontSize
                    rightPadding: Theme.smSpacing
                    Layout.alignment: Qt.AlignVCenter
                }

                QQCB.SpinBox {
                    id: qtysbox
                    Layout.preferredHeight: Theme.btnHeight
                    Layout.preferredWidth: 200
                    value: parent.obj ? parent.obj.quantity : 1
                    from: 1
                    editable: true
                }

                Item { height: 1; Layout.preferredWidth: 50 }

                DsButton {
                    text: qsTr("Update")
                    iconType: IconType.circleCheck

                    onClicked: {
                        var index = table.currentIndex
                        var qty = qtysbox.value
                        var sp = parent.obj.selling_price

                        cartModel.set(index, { quantity: qty, subtotal: qty*sp })
                        calculateTotals()

                        table.currentIndex=-1
                    }
                }

                DsButton {
                    text: qsTr("Remove")
                    iconType: IconType.trashX
                    textColor: Theme.dangerColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.dangerAltColor, 0.8)
                    bgDown: withOpacity(Theme.dangerAltColor, 0.6)
                    borderColor: Theme.dangerColor
                    borderWidth: 1

                    onClicked: {
                        cartModel.remove(table.currentIndex);
                        calculateTotals();
                    }
                }
            }
        }
    }

    // Components
    DsCheckoutPopup {
        id: checkoutpopup
        totals: root.checkoutTotals ? root.checkoutTotals : 0
        model: root.cartModel

        // On successful checkout, clear cart model and search input
        onCheckoutSuccessful: {
            cartModel.clear()
            searchitemrequest.clear()
            calculateTotals()
        }
    }

    Requests {
        id: searchitemrequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/sell-catalog"
    }

    function getProducts() {}

    function searchItem(input, targetModel) {
        var model = targetModel || searchModel
        var query = { q: input }

        searchitemrequest.clear()
        searchitemrequest.query = query;
        var res = searchitemrequest.send();

        model.clear()
        if (res.status !== 200 || !res.data || !res.data.items)
            return

        var items = res.data.items
        for (var i = 0; i < items.length; i++) {
            var obj = items[i]
            obj.fullname = `${obj.unit} ${obj.name}`
            model.append(obj)
        }
    }

    function calculateTotals() {
        var totals = 0;

        // Recalculate totals when the data changes
        for(var i=0; i<cartModel.count; i++) {
            var obj = cartModel.get(i);
            totals += obj.selling_price * obj.quantity;
        }

        checkoutTotals = totals;
    }

    function addheaders() {
        headermodel.append(
                    [
                        {
                            title: qsTr("Barcode"),
                            sortable: false,
                            width: 150,
                            flex: 0,
                            value: "barcode"
                        },
                        {
                            title: qsTr("Product Name"),
                            sortable: false,
                            width: 300,
                            flex: 2,
                            value: "fullname"
                        },
                        {
                            title: qsTr("Quantity"),
                            sortable: false,
                            width: 200,
                            flex: 1,
                            value: "quantity"
                        },
                        {
                            title: qsTr("Selling Price"),
                            sortable: false,
                            width: 200,
                            flex: 1,
                            value: "selling_price"
                        },
                        {
                            title: qsTr("Sub Total"),
                            sortable: false,
                            width: 200,
                            flex: 1,
                            value: "subtotal"
                        }
                    ])
    }

    function loadShift() {
        shiftRequest.clear()
        var res = shiftRequest.send()
        if (res.status !== 200 || !res.data || !res.data.open) {
            shiftOpen = false
            shiftLabel = qsTr("No shift is open")
            shiftPopup.open()
            return
        }
        shiftOpen = true
        shiftLabel = qsTr("Shift open · float %1").arg(res.data.opening_float || 0)
        shiftPopup.close()
    }

    function openShift() {
        shiftOpenRequest.clear()
        shiftOpenRequest.body = { opening_float: Number(floatInput.input.text || 0) }
        var res = shiftOpenRequest.send()
        if (res.status !== 200) {
            toast.error(Utils.error(res))
            return
        }
        toast.success(qsTr("Shift opened"))
        loadShift()
    }

    function saveStock() {
        if (!stockProduct || !stockProduct.id) {
            toast.warning(qsTr("Choose a product first"))
            return
        }
        stockAdjustRequest.clear()
        stockAdjustRequest.body = {
            product_id: stockProduct.id,
            stock: Number(stockCountInput.input.text || 0)
        }
        var res = stockAdjustRequest.send()
        if (res.status !== 200) {
            toast.error(Utils.error(res))
            return
        }
        toast.success(qsTr("Stock updated"))
        stockPopup.close()
    }

    Requests {
        id: shiftRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/shift"
        method: "GET"
    }

    Requests {
        id: shiftOpenRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/shift-open"
        method: "POST"
    }

    Requests {
        id: stockAdjustRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/stock-adjust"
        method: "POST"
    }

    QQCB.Popup {
        id: shiftPopup
        modal: true
        closePolicy: QQCB.Popup.NoAutoClose
        width: 420
        padding: Theme.baseSpacing
        x: (tellerpage.width - width) / 2
        y: (tellerpage.height - height) / 2

        background: Rectangle {
            color: Theme.bodyColor
            radius: Theme.btnRadius
            border.color: Theme.shadowColor
            border.width: 1
        }

        contentItem: Column {
            spacing: Theme.smSpacing
            width: shiftPopup.availableWidth

            DsLabel {
                width: parent.width
                fontSize: Theme.h2
                color: Theme.txtPrimaryColor
                text: qsTr("Open the shift")
            }

            DsLabel {
                width: parent.width
                wrapMode: Text.WordWrap
                color: Theme.txtHintColor
                text: qsTr("Enter the cash already in the drawer. Selling stays closed until this shift is open.")
            }

            DsInputWithLabel {
                id: floatInput
                width: parent.width
                label: qsTr("Opening float")
                input.text: "0"
            }

            DsButton {
                width: parent.width
                text: qsTr("Open shift")
                onClicked: tellerpage.openShift()
            }

            DsButton {
                width: parent.width
                text: qsTr("Log out")
                onClicked: Djs.logout()
            }
        }
    }

    ListModel { id: stockSearchModel }

    QQCB.Popup {
        id: stockPopup
        modal: true
        width: 460
        padding: Theme.baseSpacing
        x: (tellerpage.width - width) / 2
        y: (tellerpage.height - height) / 2
        closePolicy: QQCB.Popup.CloseOnEscape | QQCB.Popup.CloseOnPressOutside

        background: Rectangle {
            color: Theme.bodyColor
            radius: Theme.btnRadius
            border.color: Theme.shadowColor
            border.width: 1
        }

        contentItem: Column {
            spacing: Theme.smSpacing
            width: stockPopup.availableWidth

            DsLabel {
                width: parent.width
                fontSize: Theme.h2
                color: Theme.txtPrimaryColor
                text: qsTr("Adjust stock")
            }

            DsSearchInput {
                width: parent.width
                model: stockSearchModel
                searchEnabled: true
                placeHolderText: qsTr("Find a product")
                onTextChanged: function (text) {
                    tellerpage.searchItem(text, stockSearchModel)
                }
                onAccepted: function (obj) {
                    tellerpage.stockProduct = obj
                    stockCountInput.input.text = String(obj.stock || 0)
                }
            }

            DsLabel {
                width: parent.width
                elide: Text.ElideRight
                color: Theme.txtHintColor
                text: tellerpage.stockProduct
                      ? (tellerpage.stockProduct.name || "")
                      : qsTr("No product selected")
            }

            DsInputWithLabel {
                id: stockCountInput
                width: parent.width
                label: qsTr("Counted stock")
            }

            DsButton {
                width: parent.width
                text: qsTr("Save stock")
                onClicked: tellerpage.saveStock()
            }
        }
    }

    Component.onCompleted: loadShift()
}
