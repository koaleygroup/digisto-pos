import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import Qt.labs.platform
import QtQuick.Controls.Basic
import app.digisto.modules

import "../controls"

Popup {
    id: root
    width: 800
    height: 600
    modal: true
    x: (mainApp.width-width)/2
    y: (mainApp.height-height)/2
    closePolicy: Popup.NoAutoClose

    property bool submitCheckoutEnabled: false
    property bool creditPaymentSelected: false
    property bool creditSignOff: false

    // Passed in Data
    property real totals: 1000
    property var model: null

    property ListModel availablePaymentMethodsModel: ListModel{}
    property ListModel selectedPaymentMethodsModel: ListModel{}

    // Cached for receipt printing after a successful checkout.
    property var lastSaleRecord: ({})
    property var lastSaleProducts: []
    property var lastSalePayments: ({})

    property string customerId: ""
    property real loyaltyPoints: 0
    property real quoteDiscount: 0

    signal checkoutSuccessful()

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
    }

    contentItem: Item {
        anchors.fill: parent

        ColumnLayout {
            spacing: Theme.smSpacing
            anchors.fill: parent
            anchors.leftMargin: Theme.baseSpacing
            anchors.rightMargin: Theme.baseSpacing
            anchors.bottomMargin: Theme.baseSpacing

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.btnHeight
                Layout.topMargin: Theme.xsSpacing

                Rectangle {
                    width: parent.width; height: 1
                    color: Theme.baseAlt1Color
                    anchors.bottom: parent.bottom
                }

                DsLabel {
                    fontSize: Theme.h1
                    color: Theme.txtHintColor
                    text: qsTr("Checkout / Payments") + ` / ${orgCurrency.symbol} ${root.totals}`
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                }

                DsIconButton {
                    iconType: IconType.x
                    textColor: Theme.txtPrimaryColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                    bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                    radius: height/2
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right

                    onClicked: root.close()
                }
            }

            Column {
                visible: (globalModels.businessSettings && globalModels.businessSettings.loyalty_enabled)
                         || (globalModels.businessSettings && globalModels.businessSettings.allow_manual_discount)
                         || root.quoteDiscount > 0
                spacing: Theme.xsSpacing
                Layout.fillWidth: true

                DsLabel {
                    visible: root.quoteDiscount > 0
                    text: qsTr("Discount") + ": " + root.quoteDiscount.toFixed(2)
                    color: Theme.txtPrimaryColor
                }

                Row {
                    visible: globalModels.businessSettings && globalModels.businessSettings.loyalty_enabled
                    spacing: Theme.xsSpacing
                    width: parent.width

                    DsInputWithLabel {
                        id: phoneLookup
                        width: parent.width * 0.45
                        label: qsTr("Customer phone")
                    }

                    DsButton {
                        text: qsTr("Find")
                        anchors.bottom: parent.bottom
                        onClicked: root.lookupCustomer()
                    }

                    DsInputWithLabel {
                        id: pointsInput
                        width: parent.width * 0.25
                        label: qsTr("Points")
                        input.text: "0"
                    }
                }

                Row {
                    visible: globalModels.businessSettings && globalModels.businessSettings.allow_manual_discount
                    spacing: Theme.xsSpacing
                    width: parent.width

                    DsInputWithLabel {
                        id: ticketDiscountInput
                        width: parent.width * 0.3
                        label: qsTr("Ticket % off")
                        input.text: "0"
                    }

                    DsInputWithLabel {
                        id: managerPinInput
                        width: parent.width * 0.3
                        label: qsTr("Manager PIN")
                        isPasswordInput: true
                    }
                }

                Row {
                    visible: root.creditSignOff
                    spacing: Theme.xsSpacing
                    width: parent.width

                    DsInputWithLabel {
                        id: creditPinInput
                        width: parent.width * 0.3
                        label: qsTr("Manager PIN")
                        isPasswordInput: true
                    }

                    DsLabel {
                        width: parent.width * 0.65
                        text: qsTr("Credit is above the limit. A manager must sign off.")
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                    }
                }
            }

            RowLayout {
                spacing: Theme.baseSpacing

                Layout.fillWidth: true
                Layout.fillHeight: true

                Item {
                    Layout.preferredWidth: 200
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: Theme.xsSpacing

                        DsLabel {
                            color: Theme.txtHintColor
                            fontSize: Theme.lgFontSize
                            text: qsTr("Payment Methods")
                            Layout.fillWidth: true
                        }

                        ListView {
                            id: paymentModesLV
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            spacing: Theme.xsSpacing
                            clip: true
                            model: root.availablePaymentMethodsModel
                            delegate: DsButton {
                                id: selectedPaymentMethodsModelvDelegate
                                width: paymentModesLV.width
                                height: 150
                                radius: Theme.btnRadius
                                bgColor: Theme.baseColor
                                bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                                bgDown: withOpacity(Theme.baseAlt1Color, 0.6)

                                onClicked: {
                                    var existsAtIndex = -1;

                                    // Find the index of the payment method in the payment Model
                                    for( var i=0; i<root.selectedPaymentMethodsModel.count; i++ ) {
                                        if( root.selectedPaymentMethodsModel.get(i).uid === model.uid ) {
                                            existsAtIndex = i;
                                            break;
                                        }
                                    }

                                    // If the payment method was not found, lets add it to the model
                                    if( existsAtIndex === -1 ) {
                                        const payment = {
                                            amount: selectedPaymentMethodsModel.count===0 ? root.totals : 0,
                                            label: model.label,
                                            uid: model.uid,
                                            kind: model.kind || "",
                                            type: model.kind || model.uid,
                                            requireRef: !!model.requireRef,
                                            refHint: model.refHint || "",
                                            reference: "",
                                            creditCap: Number(model.creditCap) || 0,
                                            data: {}
                                        };

                                        root.selectedPaymentMethodsModel.append(payment)
                                        paymentMethodsLV.currentIndex = root.selectedPaymentMethodsModel.count - 1
                                        paymentMethodsLV.recomputePaydVsTotals()
                                    }

                                    else {
                                        // If we have added the method already, make it the current index
                                        // so that we can edit it.
                                        paymentMethodsLV.currentIndex = existsAtIndex;
                                    }
                                }

                                contentItem: Item {
                                    anchors.fill: parent

                                    ColumnLayout {
                                        spacing: Theme.btnRadius
                                        anchors.fill: parent
                                        anchors.margins: Theme.btnRadius

                                        Image {
                                            fillMode: Image.PreserveAspectCrop
                                            source: model.image
                                            sourceSize.width: implicitWidth
                                            sourceSize.height: implicitHeight
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                        }

                                        DsLabel {
                                            color: Theme.txtPrimaryColor
                                            text: model.label
                                            fontSize: Theme.smFontSize
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Rectangle {
                                        visible: selectedPaymentMethodsModelvDelegate.hovered
                                        anchors.fill: parent
                                        color: Qt.rgba(0,0,0,0.3)
                                        opacity: visible ? 1 : 0

                                        Behavior on opacity { NumberAnimation{} }

                                        DsIcon {
                                            iconType: IconType.categoryPlus
                                            iconColor: Theme.baseColor
                                            iconSize: selectedPaymentMethodsModelvDelegate.hovered ? Theme.lgBtnHeight : 0
                                            anchors.centerIn: parent

                                            Behavior on iconSize { NumberAnimation{} }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    spacing: Theme.baseSpacing
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    DsInputSelectorWithSearch {
                        id: creditorSelector
                        visible: root.creditPaymentSelected
                        label: qsTr("Approved Creditor")
                        mandatory: true
                        allowMultipleSelection: false
                        displayFields: ["name", "id_number"]
                        collection: "creditors"
                        extraFilter: "approved=true"
                        searchInput.placeholderText: qsTr("Search approved creditors…")
                        Layout.fillWidth: true
                        sortByKey: "name"
                        sortAsc: true
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.selectedPaymentMethodsModel.count === 0

                        Column {
                            spacing: Theme.smSpacing
                            anchors.centerIn: parent

                            DsIcon {
                                iconSize: Theme.lgBtnHeight
                                iconType: IconType.scanPosition
                                iconColor: Theme.txtHintColor
                                anchors.horizontalCenter: parent.horizontalCenter
                            }

                            DsLabel {
                                color: Theme.txtHintColor
                                fontSize: Theme.lgFontSize
                                text: qsTr("No payment method selected, yet!")
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }
                    }

                    ListView {
                        id: paymentMethodsLV
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        signal recomputePaydVsTotals

                        visible: root.selectedPaymentMethodsModel.count > 0
                        currentIndex: -1
                        spacing: Theme.xsSpacing/2.0
                        model: root.selectedPaymentMethodsModel
                        delegate: Column {
                            width: paymentMethodsLV.width
                            spacing: Theme.btnRadius

                            DsCheckoutPaymentMethod {
                            property bool selected: paymentMethodsLV.currentIndex===index
                            property real amountPaid: model.amount

                            id: paymentMethodDelegate
                            label: model.label
                            width: parent.width
                            readOnly: !paymentMethodDelegate.selected || !forceInputActiveFocusOnClick
                            forceInputActiveFocusOnClick: model.uid !== "cash"
                            input.placeholderText: qsTr("0.0")
                            input.text: model.amount===0 ? '' : model.amount.toString()
                            input.validator: DoubleValidator{ bottom: 0 }

                            onInputTextChanged: (val) => amountUpdated(val)
                            onClicked: paymentMethodsLV.currentIndex = index
                            onRemovePayment: removePaymentMethod()
                            onSelectedChanged: if(selected) input.forceActiveFocus(Qt.MouseFocusReason)
                            onAmountPaidChanged: input.text = model.amount;

                            function amountUpdated(val) {
                                var num = parseFloat(val.trim())
                                val = isNaN(num) ? 0 : num
                                root.selectedPaymentMethodsModel.setProperty(index, "amount", val)

                                updateCashPaymentAmount(model.uid)
                                paymentMethodsLV.recomputePaydVsTotals()
                            }

                            function removePaymentMethod() {
                                root.selectedPaymentMethodsModel.remove(index)
                                updateCashPaymentAmount("")
                                paymentMethodsLV.recomputePaydVsTotals()
                            }

                            Component.onCompleted: input.text = model.amount;
                            }

                            TextField {
                                visible: model.requireRef === true
                                width: parent.width
                                height: Theme.inputHeight
                                leftPadding: Theme.smSpacing
                                color: Theme.txtPrimaryColor
                                placeholderTextColor: Theme.txtDisabledColor
                                font.pixelSize: Theme.smFontSize
                                placeholderText: model.refHint || qsTr("Reference")
                                background: Rectangle {
                                    radius: Theme.btnRadius
                                    color: Theme.baseColor
                                    border.width: 1
                                    border.color: Theme.shadowColor
                                }
                                onTextChanged: root.selectedPaymentMethodsModel.setProperty(index, "reference", text)
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Theme.btnHeight
                        Layout.leftMargin: Theme.baseSpacing
                        Layout.rightMargin: Theme.baseSpacing
                        Layout.bottomMargin: Theme.baseSpacing

                        Row {
                            spacing: Theme.smSpacing
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right

                            DsButton {
                                busy: checkoutrequest.running
                                text: qsTr("Submit Payment")
                                endIcon: IconType.arrowRight
                                onClicked: submitSale()
                                enabled: root.submitCheckoutEnabled
                            }
                        }
                    }
                }
            }
        }
    }

    Requests {
        id: checkoutrequest
        method: "POST"
        path: "/fn/checkout"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: quoteRequest
        method: "POST"
        path: "/fn/quote"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: customerLookupRequest
        method: "GET"
        path: "/fn/customer-lookup"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    function cartProducts() {
        var products = []
        var mp = new Map()
        if (!model)
            return products
        for (var j = 0; j < model.count; j++) {
            var obj = model.get(j)
            if (mp.has(obj.id)) {
                products[mp.get(obj.id)].quantity += obj.quantity
            } else {
                products.push({ id: obj.id, quantity: obj.quantity })
                mp.set(obj.id, products.length - 1)
            }
        }
        return products
    }

    function refreshQuote() {
        quoteRequest.clear()
        quoteRequest.body = { products: cartProducts(), totals: root.totals }
        var res = quoteRequest.send()
        if (res.status === 200 && res.data) {
            root.totals = res.data.totals
            root.quoteDiscount = res.data.discount || 0
        }
    }

    function lookupCustomer() {
        customerLookupRequest.clear()
        customerLookupRequest.query = { phone: phoneLookup.input.text.trim() }
        var res = customerLookupRequest.send()
        if (res.status === 200 && res.data && res.data.items && res.data.items.length > 0) {
            var person = res.data.items[0]
            root.customerId = person.id
            root.loyaltyPoints = person.loyalty_points || 0
            toast.success(person.name + " · " + root.loyaltyPoints + " " + qsTr("points"))
        } else {
            root.customerId = ""
            toast.info(qsTr("No customer matched that phone"))
        }
    }

    Connections {
        target: paymentMethodsLV

        function onRecomputePaydVsTotals() {
            var payedSum = 0;
            var hasCredit = false;
            var signOff = false;

            for(var j=0; j<root.selectedPaymentMethodsModel.count; j++) {
                var paymentMethod = root.selectedPaymentMethodsModel.get(j)
                payedSum += paymentMethod.amount
                if (paymentMethod.kind === "credit" || paymentMethod.uid === "credit") {
                    hasCredit = true
                    if (Number(paymentMethod.creditCap) > 0 && paymentMethod.amount > Number(paymentMethod.creditCap))
                        signOff = true
                }
            }

            root.creditSignOff = signOff
            root.creditPaymentSelected = hasCredit
            if (!hasCredit)
                creditorSelector.dataModel.clear()
            root.submitCheckoutEnabled = root.totals > 0 && payedSum >= root.totals
        }
    }

    function submitSale() {
        if(!model) {
            showMessage(
                        qsTr("Ooops!"),
                        qsTr("We encountered a problem, the cart is empty! Pick some few items and try again.")
                        )
            return;
        }

        var paymentTotals = 0;
        var cashPayment = 0;

        // Compute payment totals vs checkout totals
        for(var j=0; j<selectedPaymentMethodsModel.count; j++) {
            const paymentObject = selectedPaymentMethodsModel.get(j)
            paymentTotals += paymentObject.amount

            // Record cash payment done for computing balance due.
            if(paymentObject.kind === "cash" || paymentObject.uid === "cash") cashPayment = paymentObject.amount;
        }

        if(paymentTotals === 0) {
            showMessage("Payment Error",
                        "Payment Methods Are Zero")
            return
        }

        if(paymentTotals < root.totals) {
            showMessage("Payment Error",
                        "Payments can't be less than cart totals.")
            return
        }

        if(paymentTotals > root.totals) {
            showMessage("Payment Error",
                        "Payments can't exeed the cart totals.")
            return
        }

        for(let r=0; r<selectedPaymentMethodsModel.count; r++) {
            var refLine = selectedPaymentMethodsModel.get(r)
            if(refLine.requireRef && refLine.amount > 0 && String(refLine.reference || "").trim().length < 4) {
                showMessage(qsTr("Payment reference"),
                            qsTr("Enter %1 for %2.").arg(refLine.refHint || qsTr("a reference")).arg(refLine.label))
                return
            }
        }

        var creditPayload = null
        for(let c=0; c<selectedPaymentMethodsModel.count; c++) {
            var creditLine = selectedPaymentMethodsModel.get(c)
            if((creditLine.kind === "credit" || creditLine.uid === "credit")
                    && creditLine.amount > 0) {
                if(creditorSelector.dataModel.count === 0) {
                    showMessage(qsTr("Credit Error"),
                                qsTr("Select an approved creditor for the credit payment."))
                    return
                }
                const creditor = creditorSelector.dataModel.get(0)
                creditPayload = {
                    creditor_id: creditor.id,
                    creditor_name: creditor.name || "",
                    id_number: creditor.id_number || ""
                }
                break
            }
        }

        var payments = {}
        for(let j=0; j<selectedPaymentMethodsModel.count; j++) {
            const paymentObject = selectedPaymentMethodsModel.get(j)
            if(paymentObject.amount > 0) { // Only append if value is non zero
                // Set the payment uid key to payment object [JSON]
                var isCreditPay = paymentObject.kind === "credit" || paymentObject.uid === "credit"
                var paymentData = (isCreditPay && creditPayload)
                        ? creditPayload
                        : (paymentObject.data || {})
                if(paymentObject.reference)
                    paymentData = Object.assign({}, paymentData, { reference: String(paymentObject.reference).trim() })
                if(isCreditPay && Number(paymentObject.creditCap) > 0)
                    paymentData = Object.assign({}, paymentData, { credit_cap: Number(paymentObject.creditCap) })
                payments[paymentObject.uid] = {
                    label: paymentObject.label,
                    uid: paymentObject.uid,
                    kind: paymentObject.kind || "",
                    type: paymentObject.kind || paymentObject.type,
                    amount: paymentObject.amount,
                    data: paymentData
                }
            }
        }

        var products = []
        var mp = new Map();

        for(j=0; j<model.count; j++) {
            var obj = model.get(j)

            if(mp.has(obj.id)) {
                var indx = mp.get(obj.id)
                var old_obj = products[indx]
                var old_qty = old_obj.quantity
                var new_qty = old_qty + obj.quantity
                old_obj.quantity = new_qty
                products[indx] = old_obj
            }
            else {
                products.push({
                                  id: obj.id,
                                  name: obj.name,
                                  unit: obj.unit,
                                  barcode: obj.barcode,
                                  buying_price: obj.buying_price,
                                  selling_price: obj.selling_price,
                                  quantity: obj.quantity
                              })
                mp.set(obj.id, products.length-1)
            }
        }

        var body = {
            totals: root.totals,
            payments,
            products,
            customer_id: root.customerId,
            loyalty_points: Number(pointsInput.input.text || 0)
        }
        var ticketOff = Number(ticketDiscountInput.input.text || 0)
        if (ticketOff > 0) {
            body.ticket_discount = { kind: "percent", value: ticketOff, reason: "Manual" }
            body.manager_pin = managerPinInput.input.text
        }
        if (root.creditSignOff) {
            var signOffPin = creditPinInput.text.trim()
            if (signOffPin === "") {
                showMessage(qsTr("Manager sign-off"),
                            qsTr("Credit is above the limit. A manager must enter their PIN."))
                return
            }
            body.manager_pin = signOffPin
        }
        var points = Number(pointsInput.input.text || 0)
        var redeemValue = (globalModels.businessSettings && globalModels.businessSettings.loyalty_redeem_value) || 1
        var loyaltyMoney = points * redeemValue
        if (loyaltyMoney > 0 && payments.cash && payments.cash.amount >= loyaltyMoney) {
            payments.cash.amount = payments.cash.amount - loyaltyMoney
            payments.loyalty = { amount: loyaltyMoney, label: qsTr("Loyalty"), uid: "loyalty", type: "loyalty", data: {} }
            body.payments = payments
            body.loyalty_points = points
        }

        checkoutrequest.clear()
        checkoutrequest.body = body
        var res = checkoutrequest.send();


        if(res.status===200) {
            lastSaleRecord = (res.data && typeof res.data === "object") ? res.data : {
                id: (res.data && res.data.id) ? res.data.id : "",
                totals: root.totals,
                created: new Date().toISOString()
            }
            lastSaleProducts = (res.data && res.data.products) ? res.data.products : products
            lastSalePayments = (res.data && res.data.payments) ? res.data.payments : payments

            // If we dont have cash payment, just end the session
            if(cashPayment === 0) {
                completeCheckoutSession()
                toast.info(qsTr("Checkout Successful!"))
            }

            // Spin up cash input popup, otherwise
            else {
                console.log("Opening checkout complete dialog")
                // Open the amount entry dialog, compute balance
                checkoutCompletePopup.open()
                checkoutCompletePopup.cashAmountPaid = cashPayment;
            }
        }

        else if (res.status === 409 && res.data && res.data.server_total) {
            root.totals = res.data.server_total
            messageBox.title = qsTr("Prices changed")
            messageBox.info = res.data.message || qsTr("Review the total and take payment again.")
            messageBox.open()
        }

        else {
            messageBox.title = qsTr("Checkout Error!")
            messageBox.info = Utils.error(res)
            messageBox.open()
        }
    }

    function printPaymentReceipt() {
        var sale = lastSaleRecord || { totals: root.totals }
        if (!sale.totals)
            sale.totals = root.totals

        // Silently ignored when no printer is attached.
        receiptPrinter.printSaleReceipt(
                    sale,
                    lastSaleProducts || [],
                    lastSalePayments || {},
                    dsController.resolvedBusinessProfile())
    }

    function saleTookCash() {
        var payments = lastSalePayments || {}
        var keys = Object.keys(payments)
        for (var i = 0; i < keys.length; i++) {
            var payment = payments[keys[i]]
            if (!payment)
                continue
            var took = keys[i] === "cash" || payment.uid === "cash" || payment.kind === "cash" || payment.type === "cash"
            if (took && Number(payment.amount) > 0)
                return true
        }
        return false
    }

    function completeCheckoutSession() {
        printPaymentReceipt()

        var devices = dsController.deviceSettings()
        if (devices.drawerEnabled !== false && devices.drawerOnCash !== false && saleTookCash())
            dsController.emitOpenCashDrawer()

        root.checkoutSuccessful()
        clearInputs()
        selectedPaymentMethodsModel.clear()
        lastSaleRecord = {}
        lastSaleProducts = []
        lastSalePayments = {}

        root.close()
    }

    function clearInputs() {
        root.totals = 0;
        root.model = null
        paymentMethodsLV.currentIndex = -1
    }

    /// TODO
    /// Adding cash later after removing it does not
    /// update cash value to the full
    function updateCashPaymentAmount(uid) {
        var cash = { index: -1, amount: 0}
        var paidSum = 0;

        // Get cash payment data
        for(var i=0; i<selectedPaymentMethodsModel.count; i++) {
            if( selectedPaymentMethodsModel.get(i).kind === "cash"
                    || selectedPaymentMethodsModel.get(i).uid === "cash" ) {
                cash.amount = selectedPaymentMethodsModel.get(i).amount
                cash.index = i
            }

            else {
                paidSum += selectedPaymentMethodsModel.get(i).amount
            }
        }

        if( paidSum <= root.totals && cash.amount > 0 && cash.index >= 0) {
            root.selectedPaymentMethodsModel.setProperty(cash.index, "amount", root.totals - paidSum)
        }
    }

    function reloadAvailablePaymentMethods() {
        availablePaymentMethodsModel.clear()
        var methods = globalModels.allowedPaymentMethods()
        for (var i = 0; i < methods.length; i++) {
            availablePaymentMethodsModel.append({
                image: methods[i].image,
                label: methods[i].label,
                uid: methods[i].uid,
                kind: methods[i].kind || "",
                requireRef: !!methods[i].requireRef,
                refHint: methods[i].refHint || "",
                creditCap: (methods[i].kind === "credit" && methods[i].config && methods[i].config.capEnabled)
                           ? Number(methods[i].config.capAmount) || 0 : 0
            })
        }
    }

    Component.onCompleted: reloadAvailablePaymentMethods()

    onOpened: {
        // Clear fields
        clearInputs()
        selectedPaymentMethodsModel.clear()
        creditorSelector.dataModel.clear()
        creditPaymentSelected = false
        reloadAvailablePaymentMethods()

        paymentMethodsLV.recomputePaydVsTotals()
        paymentMethodsLV.currentIndex = -1
        refreshQuote()
    }

    onClosed: {
        clearInputs()
        selectedPaymentMethodsModel.clear()
    }

    // Popups
    DsCheckoutCompletePopup {
        id: checkoutCompletePopup
        onSessionFinished: completeCheckoutSession()
    }
}
