import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import Qt.labs.platform
import app.digisto.modules

import "../../controls"

DsSettingsStackPage {
    id: root
    title: qsTr("Business")

    property bool dirty: false
    property bool ready: false
    property string logoPreview: ""
    property string vertical: "shop"
    property string currencyCode: ""
    property bool currencySuggested: false

    readonly property var verticalChoices: [
        { id: "shop", title: qsTr("Shop"), detail: qsTr("Sell by barcode. Stock is counted.") },
        { id: "restaurant", title: qsTr("Restaurant"), detail: qsTr("Sell from a menu. Stock is still counted.") },
        { id: "service", title: qsTr("Service"), detail: qsTr("Sell time and services. Stock is not tracked.") }
    ]

    Component.onCompleted: loadFromController()

    function loadFromController() {
        ready = false
        const p = dsController.businessProfile || {}
        nameInput.text = p.name || ""
        mottoInput.text = p.motto || ""
        addressInput.text = p.address || ""
        phoneInput.text = p.phone || ""
        emailInput.text = p.email || ""
        taxIdInput.text = p.taxId || ""
        websiteInput.text = p.website || ""
        footerInput.text = p.receiptFooter || ""
        logoPreview = p.logoPath || ""
        var savedVertical = (globalModels.businessSettings && globalModels.businessSettings.vertical) || "shop"
        vertical = (savedVertical === "restaurant" || savedVertical === "service") ? savedVertical : "shop"
        signupBox.checked = !!(globalModels.businessSettings && globalModels.businessSettings.allow_self_signup)
        promoBox.checked = !!(globalModels.businessSettings && globalModels.businessSettings.promotions_enabled)
        manualBox.checked = !!(globalModels.businessSettings && globalModels.businessSettings.allow_manual_discount)
        loyaltyBox.checked = !!(globalModels.businessSettings && globalModels.businessSettings.loyalty_enabled)
        var savedCurrency = (globalModels.businessSettings && globalModels.businessSettings.currency)
                ? String(globalModels.businessSettings.currency).trim() : ""
        currencySuggested = savedCurrency === ""
        currencyCode = savedCurrency || dsController.suggestedCurrencyCode() || "USD"
        currencyBox.selectCode(currencyCode)
        dirty = false
        ready = true
    }

    function markDirty() {
        if (ready)
            dirty = true
    }

    function saveProfile() {
        mainApp.confirmSettingsChange("organization", "update", qsTr("business settings"), function() {
            root.commitProfile()
        })
    }

    function commitProfile() {
        const profile = {
            name: nameInput.text.trim(),
            motto: mottoInput.text.trim(),
            address: addressInput.text.trim(),
            phone: phoneInput.text.trim(),
            email: emailInput.text.trim(),
            taxId: taxIdInput.text.trim(),
            website: websiteInput.text.trim(),
            receiptFooter: footerInput.text.trim(),
            logoPath: logoPreview
        }
        dsController.businessProfile = profile
        businessSaveRequest.clear()
        businessSaveRequest.body = {
            profile: profile,
            vertical: root.vertical || "shop",
            currency: (root.currencyCode || "USD").toUpperCase(),
            allow_self_signup: signupBox.checked,
            promotions_enabled: promoBox.checked,
            allow_manual_discount: manualBox.checked,
            loyalty_enabled: loyaltyBox.checked
        }
        var res = businessSaveRequest.send()
        if (res.status === 200 && res.data) {
            globalModels.businessSettings = res.data
            mainApp.rememberCurrency(res.data.currency || root.currencyCode)
        }
        globalModels.populateSideMenuModel()
        dirty = false
        toast.success(qsTr("Business details saved"))
    }

    function clearLogo() {
        logoPreview = ""
        markDirty()
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Business Details")
        desc: qsTr("Shown on printed receipts and export documents such as price lists.")

        actions: [
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.saveProfile()
            }
        ]

        DsSettingsRowTextInput {
            id: nameInput
            label: qsTr("Business Name")
            placeholderText: qsTr("Acme Traders Ltd")
            onTextChanged: root.markDirty()
        }

        DsSettingsRowTextInput {
            id: mottoInput
            label: qsTr("Motto / Tagline")
            placeholderText: qsTr("Quality you can trust")
            onTextChanged: root.markDirty()
        }

        DsSettingsRowTextInput {
            id: addressInput
            label: qsTr("Address")
            placeholderText: qsTr("Street, City, Country")
            onTextChanged: root.markDirty()
        }

        DsSettingsRowTextInput {
            id: phoneInput
            label: qsTr("Phone")
            placeholderText: qsTr("+254 7xx xxx xxx")
            onTextChanged: root.markDirty()
        }

        DsSettingsRowTextInput {
            id: emailInput
            label: qsTr("Email")
            placeholderText: qsTr("sales@business.com")
            validator: globalModels.emailRegex
            onTextChanged: root.markDirty()
        }

        DsSettingsRowTextInput {
            id: taxIdInput
            label: qsTr("Tax / PIN")
            placeholderText: qsTr("P051234567A")
            onTextChanged: root.markDirty()
        }

        DsSettingsRowTextInput {
            id: websiteInput
            label: qsTr("Website")
            placeholderText: qsTr("https://business.com")
            onTextChanged: root.markDirty()
        }

        DsSettingsRowTextInput {
            id: footerInput
            label: qsTr("Receipt Footer")
            placeholderText: qsTr("Thank you for shopping with us!")
            onTextChanged: root.markDirty()
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("How this business sells")
        desc: qsTr("Pick the counter style, then choose which extras the till is allowed to use.")

        Column {
            width: parent.width
            spacing: Theme.btnRadius

            DsLabel {
                width: parent.width
                text: qsTr("Currency")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
            }

            DsLabel {
                width: parent.width
                text: root.currencySuggested
                      ? qsTr("Suggested from this computer's country and time zone. Save to keep it.")
                      : qsTr("Used on receipts, the till, and reports.")
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
            }

            DsComboBox {
                id: currencyBox
                width: Math.min(parent.width, 360)
                height: Theme.inputHeight + Theme.xsSpacing
                radius: Theme.btnRadius
                bgColor: Theme.bodyColor
                model: StaticModels.worldCurrencyModel
                popupHeight: 280
                formattingFunc: function(obj) {
                    return obj ? obj.name + " (" + obj.cc + " " + obj.symbol + ")" : ""
                }

                function selectCode(code) {
                    var wanted = String(code || "").toLowerCase()
                    for (var i = 0; i < model.length; i++) {
                        if (String(model[i].cc).toLowerCase() === wanted) {
                            currentIndex = i
                            return
                        }
                    }
                }

                onActivated: {
                    var item = currentIndex >= 0 ? model[currentIndex] : null
                    if (!item)
                        return
                    root.currencyCode = item.cc
                    root.currencySuggested = false
                    root.markDirty()
                }
            }
        }

        Column {
            width: parent.width
            spacing: Theme.xsSpacing

            Repeater {
                model: root.verticalChoices

                delegate: Rectangle {
                    width: parent.width
                    height: choiceCol.height + Theme.smSpacing
                    radius: Theme.btnRadius
                    color: root.vertical === modelData.id ? Theme.baseAlt1Color : "transparent"
                    border.width: 1
                    border.color: root.vertical === modelData.id ? Theme.baseAlt3Color : Theme.shadowColor

                    Column {
                        id: choiceCol
                        width: parent.width - Theme.smSpacing * 2
                        x: Theme.smSpacing
                        y: Theme.smSpacing / 2
                        spacing: Theme.btnRadius

                        DsLabel {
                            width: parent.width
                            text: modelData.title
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                        }

                        DsLabel {
                            width: parent.width
                            text: modelData.detail
                            fontSize: Theme.smFontSize
                            color: Theme.txtHintColor
                            wrapMode: Text.WordWrap
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.vertical === modelData.id)
                                return
                            root.vertical = modelData.id
                            root.markDirty()
                        }
                    }
                }
            }
        }

        Column {
            width: parent.width
            spacing: Theme.smSpacing

            RowLayout {
                width: parent.width
                spacing: Theme.smSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.btnRadius

                    DsLabel {
                        text: qsTr("Staff can create their own cashier login")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsLabel {
                        text: qsTr("Turn this off when only a manager should add people.")
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                DsSwitch {
                    id: signupBox
                    Layout.alignment: Qt.AlignVCenter
                    onCheckedChanged: root.markDirty()
                }
            }

            RowLayout {
                width: parent.width
                spacing: Theme.smSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.btnRadius

                    DsLabel {
                        text: qsTr("Apply promotions at checkout")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsLabel {
                        text: qsTr("Discounts set up under Stock are taken off the sale.")
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                DsSwitch {
                    id: promoBox
                    Layout.alignment: Qt.AlignVCenter
                    onCheckedChanged: root.markDirty()
                }
            }

            RowLayout {
                width: parent.width
                spacing: Theme.smSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.btnRadius

                    DsLabel {
                        text: qsTr("Allow a manual discount")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsLabel {
                        text: qsTr("The till asks for a manager PIN before it takes an extra amount off.")
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                DsSwitch {
                    id: manualBox
                    Layout.alignment: Qt.AlignVCenter
                    onCheckedChanged: root.markDirty()
                }
            }

            RowLayout {
                width: parent.width
                spacing: Theme.smSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.btnRadius

                    DsLabel {
                        text: qsTr("Loyalty points")
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    DsLabel {
                        text: qsTr("Customers can earn points on a sale when this is on.")
                        fontSize: Theme.smFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                DsSwitch {
                    id: loyaltyBox
                    Layout.alignment: Qt.AlignVCenter
                    onCheckedChanged: root.markDirty()
                }
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Business Logo")
        desc: qsTr("Optional logo printed at the top of receipts and exports. PNG or JPEG recommended.")

        actions: [
            DsButton {
                text: qsTr("Choose Logo")
                onClicked: logoDialog.open()
            },
            DsButton {
                visible: root.logoPreview !== ""
                text: qsTr("Remove")
                bgColor: Theme.dangerAltColor
                onClicked: root.clearLogo()
            },
            DsButton {
                visible: root.dirty
                text: qsTr("Save")
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: root.saveProfile()
            }
        ]

        RowLayout {
            width: parent.width
            spacing: Theme.baseSpacing

            Rectangle {
                Layout.preferredWidth: 96
                Layout.preferredHeight: 96
                radius: Theme.btnRadius
                color: Theme.bodyColor
                border.width: 1
                border.color: Theme.shadowColor
                clip: true

                Image {
                    anchors.fill: parent
                    anchors.margins: 6
                    source: root.logoPreview !== ""
                            ? (root.logoPreview.startsWith("file:")
                               ? root.logoPreview
                               : ("file://" + root.logoPreview))
                            : "qrc:/assets/imgs/logo-nobg.png"
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
            }

            DsLabel {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                wrapMode: Text.WordWrap
                fontSize: Theme.baseFontSize
                color: Theme.txtHintColor
                text: root.logoPreview !== ""
                      ? qsTr("Logo ready. Save to keep changes.")
                      : qsTr("No custom logo yet. The Digisto mark is used as a placeholder.")
            }
        }
    }

    Requests {
        id: businessSaveRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/business"
        method: "POST"
    }

    FileDialog {
        id: logoDialog
        folder: StandardPaths.writableLocation(StandardPaths.PicturesLocation)
        fileMode: FileDialog.OpenFile
        nameFilters: [ qsTr("Image Files (*.png *.jpg *.jpeg *.bmp *.webp)") ]

        onAccepted: {
            var filePath = file.toString()
            if (filePath.startsWith("file:///")) {
                if (dsController.platform === "windows")
                    filePath = filePath.substring(8)
                else
                    filePath = filePath.substring(7)
            }

            const imported = dsController.importBusinessLogo(filePath)
            if (!imported) {
                toast.error(qsTr("Could not import logo"))
                return
            }
            root.logoPreview = imported
            root.markDirty()
            toast.success(qsTr("Logo imported — click Save to apply"))
        }
    }
}
