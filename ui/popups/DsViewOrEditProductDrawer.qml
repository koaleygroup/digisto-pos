import QtQuick
import QtQuick.Dialogs
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.platform
import app.digisto.modules

import "../controls"

DsDrawer {
    id: root
    width: 500

    property var dataModel: null

    // Flag to hold when we are editing the data
    property bool isEditing: false

    // Product add signals
    signal productAdded
    signal productUpdated
    signal productDeleted

    onOpened: {
        // Ensure scrollview scrolls back to the top
        sv.scrollToTop()

        // Reset input fields to defaults
        clearInputs()

        // Only if the model is valid
        if(!root.isEditing && dataModel) {
            internal.barcode.text   = dataModel['barcode']
            internal.units.text     = dataModel['unit']
            internal.name.text      = dataModel['name']
            internal.bp.text        = dataModel['buying_price']
            internal.sp.text        = dataModel['selling_price']
            internal.stock.text     = dataModel['stock']
            internal.thumbnail      = dataModel['thumbnail'] ? dataModel['thumbnail'] : ""
            var tagObjs = dataModel['tags']
            var tags = []

            for(var i=0; i<tagObjs.count; i++) {
                var obj = tagObjs.get(i)
                tags.push(obj.data)
            }
            internal.tags = tags;
        }

        // Force Active focus to the barcode input
        if(root.isEditing) {
            barcodeinput.input.forceActiveFocus()
        }
    }

    onClosed: {
        resetInputs()
        toast.close()
    }

    QtObject {
        id: internal

        property bool toEdit: root.isEditing===true && root.dataModel

        // Cant bind directly to the text value, throws an error
        // ie, with
        // property alias barcode: barcodeinput.input.text
        // Asigning as follows
        //  `barcode = "xyz"`
        // throws list assertation error

        property alias barcode: barcodeinput.input
        property alias units: unitinput.input
        property alias name: nameinput.input
        property alias bp: bpinput.input
        property alias sp: spinput.input
        property alias stock: stockinput.input
        property alias thumbnail: thumbnailinput.file
        property alias tags: categoryinput.dataModel
    }

    title: dataModel ? qsTr("Product View") : qsTr("Create Product")

    footerActions: [
        DsMenu {
            iconType: IconType.pencilCog
            text: qsTr("Options")
            visible: root.dataModel && !root.isEditing
            bgColor: Theme.baseColor
            borderWidth: 1
            borderColor: Theme.baseAlt3Color
            Layout.alignment: Qt.AlignVCenter

            Component.onCompleted: {
                menuModel.clear()

                menuModel.append({
                                     label: qsTr("Edit Product"),
                                     icon: IconType.databaseEdit
                                 })

                menuModel.append({
                                     type: "spacer"
                                 })

                menuModel.append({
                                     label: qsTr("Delete Product"),
                                     icon: IconType.databaseX,
                                     options: { textColor: Theme.dangerColor }
                                 })
            }

            onCurrentMenuChanged: (ind) => handleDropDownMenuIndexChange(ind)

            function handleDropDownMenuIndexChange(index) {
                switch(index) {
                case 0: {
                    if(!dsPermissionManager.canUpdateInventory) {
                        showPermissionDeniedWarning(toast)
                        return
                    }

                    root.isEditing=true
                    break
                }

                // case 1: is a separator

                case 2: {
                    if(!dsPermissionManager.canDeleteInventory) {
                        showPermissionDeniedWarning(toast)
                        return
                    }

                    dialog.open()
                    break
                }
                }
            }
        },

        DsButton {
            busy: updateproductrequest.running
            text: qsTr("Update Item")
            iconType: IconType.databaseEdit
            enabled: dsPermissionManager.canUpdateInventory
            visible: internal.toEdit && root.dataModel
            bgColor: Theme.baseColor
            borderWidth: 1
            borderColor: Theme.baseAlt3Color
            Layout.alignment: Qt.AlignVCenter

            onClicked: updateItem()
        },

        DsButton {
            busy: addproductrequest.running
            text: qsTr("Add Item")
            iconType: IconType.databasePlus
            enabled: dsPermissionManager.canCreateInventory
            visible: root.isEditing && !root.dataModel
            bgColor: Theme.baseColor
            borderWidth: 1
            borderColor: Theme.baseAlt3Color
            Layout.alignment: Qt.AlignVCenter

            onClicked: addItem()
        },

    ]

    ScrollView {
            id: sv
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.topMargin: Theme.smSpacing
            anchors.bottomMargin: Theme.baseSpacing

            function scrollToTop() {
                sv.contentItem.contentY = 0
            }

            Column {
                id: col
                width: sv.width
                spacing: Theme.smSpacing

                DsLabel {
                    color: Theme.txtPrimaryColor
                    fontSize: Theme.h3
                    text: qsTr("Product Details")
                    topPadding: Theme.xsSpacing

                    width: parent.width - 2*Theme.baseSpacing
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                DsInputWithLabel {
                    id: barcodeinput
                    label: qsTr("Barcode")
                    input.placeholderText: qsTr("i.e. 123431423")
                    readOnly: !(internal.toEdit || root.isEditing)
                    width: parent.width - 2*Theme.baseSpacing
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                DsInputWithLabel {
                    id: unitinput
                    label: qsTr("Unit")
                    mandatory: internal.toEdit || root.isEditing
                    readOnly: !(internal.toEdit || root.isEditing)
                    input.placeholderText: qsTr("i.e. 1pc")
                    width: parent.width - 2*Theme.baseSpacing
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                DsInputWithLabel {
                    id: nameinput
                    label: qsTr("Item Name")
                    mandatory: internal.toEdit || root.isEditing
                    readOnly: !(internal.toEdit || root.isEditing)
                    input.placeholderText: qsTr("i.e. Blue Pen")
                    width: parent.width - 2*Theme.baseSpacing
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                DsInputWithLabel {
                    id: bpinput
                    label: qsTr("Buying Price")
                    readOnly: !(internal.toEdit || root.isEditing)
                    input.placeholderText: qsTr("i.e. 500.0")
                    validator: IntValidator { bottom: 0 }
                    width: parent.width - 2*Theme.baseSpacing
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                DsInputWithLabel {
                    id: spinput
                    label: qsTr("Selling Price")
                    mandatory: internal.toEdit || root.isEditing
                    readOnly: !(internal.toEdit || root.isEditing)
                    input.placeholderText: qsTr("i.e. 800.0")
                    validator: IntValidator { bottom: 0 }
                    width: parent.width - 2*Theme.baseSpacing
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Column {
                    width: parent.width - 2*Theme.baseSpacing
                    spacing: Theme.btnRadius
                    anchors.horizontalCenter: parent.horizontalCenter

                    DsInputWithLabel {
                        id: stockinput
                        label: root.dataModel ? qsTr("Quantity on hand") : qsTr("Starting stock")
                        readOnly: root.dataModel
                                   ? !dsPermissionManager.canUpdateInventory
                                   : !root.isEditing
                        input.placeholderText: qsTr("i.e. 20")
                        validator: IntValidator{ bottom: 0 }
                        width: parent.width
                        onTextAccepted: if (root.dataModel && !internal.toEdit) setStock()
                    }

                    DsLabel {
                        visible: !!root.dataModel && !internal.toEdit
                        width: parent.width
                        text: qsTr("This is how many you have. Save count writes this number and leaves the name and prices as they are.")
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                    }

                    DsButton {
                        visible: !!root.dataModel && !internal.toEdit && dsPermissionManager.canUpdateInventory
                        busy: stockadjustrequest.running
                        text: qsTr("Save count")
                        enabled: dsPermissionManager.canUpdateInventory
                        bgColor: Theme.baseColor
                        borderWidth: 1
                        borderColor: Theme.baseAlt3Color
                        onClicked: setStock()
                    }
                }

                Column {
                    id: teardownsection
                    visible: !!root.dataModel && !internal.toEdit && dsPermissionManager.isAdmin
                    width: parent.width - 2*Theme.baseSpacing
                    spacing: Theme.btnRadius
                    anchors.horizontalCenter: parent.horizontalCenter

                    DsLabel {
                        width: parent.width
                        color: Theme.txtPrimaryColor
                        fontSize: Theme.h3
                        text: qsTr("Write off stock")
                        topPadding: Theme.xsSpacing
                    }

                    DsLabel {
                        width: parent.width
                        text: qsTr("Record spillage, expiry, or other loss. This lowers quantity on hand and keeps a movement trail.")
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                    }

                    DsInputWithLabel {
                        id: teardownqtyinput
                        label: qsTr("Quantity to write off")
                        input.placeholderText: qsTr("i.e. 2")
                        validator: IntValidator { bottom: 1 }
                        width: parent.width
                    }

                    Column {
                        width: parent.width
                        spacing: Theme.btnRadius

                        DsLabel {
                            text: qsTr("Reason")
                            color: Theme.txtPrimaryColor
                            fontSize: Theme.smFontSize
                        }

                        DsComboBox {
                            id: teardownreasoncb
                            width: parent.width
                            height: Theme.inputHeight + Theme.xsSpacing
                            radius: Theme.btnRadius
                            bgColor: Theme.bodyColor
                            textRole: "label"
                            model: [
                                { id: "spillage", label: qsTr("Spillage") },
                                { id: "expiry", label: qsTr("Expiry") },
                                { id: "other", label: qsTr("Other") }
                            ]
                        }
                    }

                    DsInputWithLabel {
                        id: teardownnoteinput
                        visible: teardownreasoncb.currentIndex === 2
                        label: qsTr("Note (optional)")
                        input.placeholderText: qsTr("Short detail for this write-off")
                        width: parent.width
                    }

                    DsButton {
                        busy: stockteardownrequest.running
                        text: qsTr("Write off stock")
                        iconType: IconType.packageBoxOff
                        enabled: dsPermissionManager.isAdmin
                        bgColor: Theme.baseColor
                        borderWidth: 1
                        borderColor: Theme.baseAlt3Color
                        onClicked: writeOffStock()
                    }
                }

                DsInputWithPreview {
                    id: thumbnailinput

                    property string filePath: ""
                    property string file: getFileName(filePath)

                    function clear() {
                        filePath = ""
                        file = ""
                    }

                    enabled: (!root.dataModel && root.isEditing) || internal.toEdit
                    value: file
                    label: qsTr("Thumbnail")
                    placeHolderText: qsTr("Picture .png|.jpg|.jpeg|etc")
                    onClicked: selectthumbnaildialog.open()

                    // Preview Pane setup
                    previewHeight: pimg.visible ? 150 : 0
                    previewContent: Image {
                        id: pimg
                        source: thumbnailinput.filePath!=="" ?
                                    getLocalUrl(thumbnailinput.filePath) : thumbnailinput.file !== "" ?
                                        getOnlineUrl(thumbnailinput.file) : ""
                        visible: thumbnailinput.file!=="" || source!==""
                        height: parent.height
                        width: parent.width
                        fillMode: Image.PreserveAspectFit
                    }

                    width: parent.width - 2*Theme.baseSpacing
                    anchors.horizontalCenter: parent.horizontalCenter

                    secondaryActionLabel {
                        text:qsTr("Remove")
                        color: Theme.dangerColor
                        visible: internal.toEdit && root.dataModel && file!==""
                    }

                    function getFileName(path) {
                        if(!path || path==="") return "";
                        return path.split("/").pop();
                    }

                    onSecondaryAction: {
                        console.log("Secondary Action")
                        filePath = ""
                        file = ""
                    }
                }

                DsInputSelector {
                    id: categoryinput
                    enabled: (!root.dataModel && root.isEditing) || internal.toEdit
                    label: qsTr("Tags")
                    hintText: qsTr("No tags added yet!")
                    placeHolderText: qsTr("Add new tag here")
                    allowMultipleSelection: false
                    width: parent.width - 2*Theme.baseSpacing
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

    // Native file dialog to allow picking of image thumbnails
    //  - If a picture is selected, we sanitize the path and
    //    pass it to the request engine for upload.
    FileDialog {
        id: selectthumbnaildialog
        folder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        fileMode: FileDialog.OpenFile
        nameFilters: ["Image Files (*.png *jpg *jpeg *bmp)"]

        onAccepted: {
            var filePath = file.toString(); // Get the file URL

            if (filePath.startsWith("file:///")) {
                if (dsController.platform==="windows") {
                    // Windows path (e.g., file:///C:/path/to/file.txt)
                    filePath = filePath.substring(8); // Remove "file:///"
                } else {
                    // Linux path (e.g., file:///home/user/file.txt)
                    filePath = filePath.substring(7); // Remove "file://"
                }
            }

            thumbnailinput.filePath=filePath
            thumbnailinput.file = thumbnailinput.getFileName(filePath)

            console.log(filePath, thumbnailinput.getFileName(filePath), thumbnailinput.file)
        }
    }

    Requests {
        id: addproductrequest
        method: "POST"
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/api/collections/product/records"
    }

    Requests {
        id: updateproductrequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        method: "PATCH"
    }

    Requests {
        id: stockadjustrequest
        method: "POST"
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/stock-adjust"
    }

    Requests {
        id: stockteardownrequest
        method: "POST"
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/stock-teardown"
    }

    Requests {
        id: deleteproductrequest
        method: "DELETE"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    MessageDialog {
        id: dialog
        text: qsTr("Deleting Product.")
        informativeText: qsTr("Are you sure you want to delete this item? This action can't be undone.")
        buttons: MessageDialog.Yes | MessageDialog.No
        onYesClicked: deleteItem()
    }

    DsToast{
        id: toast
        x: (parent.width - width)/2
        width: 300
    }

    Timer {
        id: closePopupDelayTimer
        interval: 1500
        repeat: false
        running: false
        onTriggered: root.close()
    }

    function addItem() {
        // Check for permissions before proceeding ...
        if(!dsPermissionManager.canCreateInventory) {
            toast.error(qsTr("Seems you don't have access to this feature, check with your admin!"))
            return;
        }

        var barcode     = barcodeinput.input.text.trim()
        var units       = unitinput.input.text.trim()
        var name        = nameinput.input.text.trim()
        var bp          = Number(bpinput.input.text.trim() || 0)
        var sp          = Number(spinput.input.text.trim() || 0)
        var stock       = Number(stockinput.input.text.trim() || 0)
        var thumbnail   = thumbnailinput.filePath.trim()
        var tags        = normalizeTags(categoryinput.dataModel)

        if(units.length===0) {
            toast.warning(qsTr("Product unit is missing! i.e. 1kg, 1pc, 20ml, 1pck, etc"))
            return;
        }

        if(name.length <= 2) {
            toast.warning(qsTr("Product name is too short, atleast 3 characters long!"))
            return;
        }

        if(isNaN(bp) || isNaN(sp) || isNaN(stock)) {
            toast.warning(qsTr("Buying price, selling price and stock must be valid numbers!"))
            return;
        }

        var body = {
            name,
            unit: units,
            barcode,
            buying_price: bp,
            selling_price: sp,
            stock: stock,
            tags
        }
        if (dsController.workspaceId && dsController.workspaceId !== "") {
            body.organization = dsController.workspaceId
        }

        var files = {
            thumbnail
        }

        addproductrequest.clear()
        addproductrequest.body = body
        if(thumbnail!=="") addproductrequest.files = files

        var res = addproductrequest.send();
        // console.log(JSON.stringify(res))

        if(res.status===200 || res.status===201) {
            toast.success(qsTr('Product added to your inventory!'))

            // Emit product add success
            root.productAdded()     // Emit product added signal
            clearInputs()           // Clear Input Fields
            closePopupDelayTimer.restart()      // Close drawer after a delay of 1.5s
        } else {
            toast.error(qsTr("We encountered an error") + `: ${Utils.error(res)}`)
        }
    }

    function setStock() {
        if (!dsPermissionManager.canUpdateInventory) {
            showPermissionDeniedWarning(toast)
            return
        }
        if (!dataModel || !dataModel.id) {
            toast.error(qsTr("Unique product id seems to be missing, something is not right here!"))
            return
        }

        var stock = Number(stockinput.input.text.trim())
        if (isNaN(stock) || stock < 0) {
            toast.warning(qsTr("Counted stock must be zero or more."))
            return
        }

        stockadjustrequest.clear()
        stockadjustrequest.body = {
            product_id: dataModel.id,
            stock: stock
        }
        var res = stockadjustrequest.send()
        if (res.status === 200) {
            dataModel.stock = res.data.stock
            toast.success(qsTr("Quantity on hand saved"))
            root.productUpdated()
        } else {
            toast.error(qsTr("We encountered an error") + `: ${Utils.error(res)}`)
        }
    }

    function writeOffStock() {
        if (!dsPermissionManager.isAdmin) {
            showPermissionDeniedWarning(toast)
            return
        }
        if (!dataModel || !dataModel.id) {
            toast.error(qsTr("Unique product id seems to be missing, something is not right here!"))
            return
        }

        var qty = Number(teardownqtyinput.input.text.trim())
        if (isNaN(qty) || qty <= 0) {
            toast.warning(qsTr("Enter how much stock to write off."))
            return
        }

        var onHand = Number(dataModel.stock || 0)
        if (qty > onHand) {
            toast.warning(qsTr("Write-off quantity cannot be more than quantity on hand."))
            return
        }

        var reasonRow = teardownreasoncb.model[teardownreasoncb.currentIndex]
        var reason = reasonRow && reasonRow.id ? reasonRow.id : "other"
        var note = teardownnoteinput.input.text.trim()

        stockteardownrequest.clear()
        stockteardownrequest.body = {
            product_id: dataModel.id,
            qty: qty,
            reason: reason,
            note: note
        }
        var res = stockteardownrequest.send()
        if (res.status === 200) {
            dataModel.stock = res.data.stock
            stockinput.input.text = String(res.data.stock)
            teardownqtyinput.input.text = ""
            teardownnoteinput.input.text = ""
            teardownreasoncb.currentIndex = 0
            toast.success(qsTr("Stock write-off recorded"))
            root.productUpdated()
        } else {
            toast.error(qsTr("We encountered an error") + `: ${Utils.error(res)}`)
        }
    }

    function deleteItem() {
        // Archive keeps sale history. Stock managers can update the catalog.
        if(!dsPermissionManager.canUpdateInventory) {
            toast.error(qsTr("Seems you don't have access to this feature, check with your admin!"))
            return;
        }

        if(!dataModel.id) {
            toast.error(qsTr("Unique product id seems to be missing, something is not right here!"))
            return;
        }

        deleteproductrequest.clear()
        deleteproductrequest.method = "POST"
        deleteproductrequest.path = "/fn/product-archive"
        deleteproductrequest.body = { id: dataModel.id }
        var res = deleteproductrequest.send();

        if(res.status===200) {
            var item = `"${dataModel.unit} ${dataModel.name}" `
            clearInputs()

            // Emit product delete success
            root.productDeleted();
            root.isEditing = false;
            toast.success(item + qsTr("archived. Past sales stay intact."))
            closePopupDelayTimer.restart()
        } else {
            toast.error(qsTr("We encountered an error") + `: ${Utils.error(res)}`)
        }
    }

    function updateItem() {
        // Check for permissions before proceeding ...
        if(!dsPermissionManager.canUpdateInventory) {
            toast.error(qsTr("Seems you don't have access to this feature, check with your admin!"))
            return;
        }

        var barcode     = barcodeinput.input.text.trim()
        var units       = unitinput.input.text.trim()
        var name        = nameinput.input.text.trim()
        var bp          = Number(bpinput.input.text.trim() || 0)
        var sp          = Number(spinput.input.text.trim() || 0)
        var thumbnail   = thumbnailinput.filePath.trim()
        var tags        = normalizeTags(categoryinput.dataModel)

        if(units.length===0) {
            toast.warning(qsTr("Product unit is missing! i.e. 1kg, 1pc, 20ml, 1pck, etc"))
            return;
        }

        if(name.length <= 2) {
            toast.warning(qsTr("Product name is too short, atleast 3 characters long!"))
            return;
        }

        if(!dataModel.id) {
            toast.warning(qsTr("Unique product id seems to be missing, something is not right here!"))
            return;
        }

        if(isNaN(bp) || isNaN(sp)) {
            toast.warning(qsTr("Buying price and selling price must be valid numbers!"))
            return;
        }

        var body = {
            name,
            unit: units,
            selling_price: sp
        }
        if (dsController.workspaceId && dsController.workspaceId !== "") {
            body.organization = dsController.workspaceId
        }

        if(dataModel.barcode !== barcode)
            body["barcode"] = barcode

        if(Number(dataModel.buying_price) !== bp)
            body["buying_price"] = bp

        if(JSON.stringify(dataModel.tags || []) !== JSON.stringify(tags))
            body["tags"] = tags

        updateproductrequest.clear()

        if(thumbnail!=="" && dataModel.thumbnail!==thumbnailinput.file && thumbnailinput.file!=="") {
            updateproductrequest.files = {
                thumbnail
            }
        }

        if(thumbnail==="") {
            body["thumbnail"] = null
        }

        updateproductrequest.body = body
        updateproductrequest.path = `/api/collections/product/records/${dataModel.id}`
        var res = updateproductrequest.send();

        if(res.status===200) {
            toast.success(qsTr("Prouduct updated successfully!"))

            // Emit product update success
            root.productUpdated();
            root.isEditing = false;
        } else {
            toast.error(qsTr("We encountered an error") + `: ${Utils.error(res)}`)
        }
    }

    function normalizeTags(rawTags) {
        var out = []
        if (!rawTags)
            return out

        for (var i = 0; i < rawTags.length; i++) {
            var item = rawTags[i]
            if (typeof item === "string") {
                if (item.trim() !== "")
                    out.push(item.trim())
            } else if (item && item.data) {
                var tag = ("" + item.data).trim()
                if (tag !== "")
                    out.push(tag)
            }
        }
        return out
    }

    function getOnlineUrl(file) {
        // console.log("FILE: ", file)
        if(file==="" || !root.dataModel) return ""
        return `${addproductrequest.baseUrl}/api/files/${root.dataModel.collectionId}/${root.dataModel.id}/${file}`
    }

    function getLocalUrl(path) {
        if(dsController.platform==="windows")
            return `file:///${path}`
        return `file://${path}`
    }

    function clearInputs() {
        barcodeinput.input.text=""
        unitinput.input.text=""
        nameinput.input.text=""
        bpinput.input.text=""
        spinput.input.text=""
        stockinput.input.text=""
        teardownqtyinput.input.text=""
        teardownnoteinput.input.text=""
        teardownreasoncb.currentIndex = 0
        selectthumbnaildialog.file=""
        categoryinput.dataModel = []
        thumbnailinput.clear()
    }

    function resetInputs() {
        clearInputs()

        // Reset model and flags
        root.isEditing = true
        root.dataModel = null
    }
}

