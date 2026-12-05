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
    property string logoPreview: ""

    Component.onCompleted: loadFromController()

    function loadFromController() {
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
        verticalInput.text = (globalModels.businessSettings && globalModels.businessSettings.vertical) || "shop"
        signupBox.checked = !!(globalModels.businessSettings && globalModels.businessSettings.allow_self_signup)
        promoBox.checked = !!(globalModels.businessSettings && globalModels.businessSettings.promotions_enabled)
        manualBox.checked = !!(globalModels.businessSettings && globalModels.businessSettings.allow_manual_discount)
        loyaltyBox.checked = !!(globalModels.businessSettings && globalModels.businessSettings.loyalty_enabled)
        dirty = false
    }

    function markDirty() {
        dirty = true
    }

    function saveProfile() {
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
            vertical: (verticalInput.text || "shop").trim(),
            allow_self_signup: signupBox.checked,
            promotions_enabled: promoBox.checked,
            allow_manual_discount: manualBox.checked,
            loyalty_enabled: loyaltyBox.checked
        }
        var res = businessSaveRequest.send()
        if (res.status === 200 && res.data)
            globalModels.businessSettings = res.data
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
        desc: qsTr("Shop scans barcodes. Restaurant sells by category. Service does not track stock. Recipes stay off.")

        DsSettingsRowTextInput {
            id: verticalInput
            label: qsTr("Type (shop, restaurant, service)")
            placeholderText: qsTr("shop")
            onTextChanged: root.markDirty()
        }

        DsCheckBox {
            id: signupBox
            text: qsTr("Allow staff to sign themselves up as cashiers")
            onCheckedChanged: root.markDirty()
        }

        DsCheckBox {
            id: promoBox
            text: qsTr("Apply promotions at checkout")
            onCheckedChanged: root.markDirty()
        }

        DsCheckBox {
            id: manualBox
            text: qsTr("Allow a manual discount with a manager PIN")
            onCheckedChanged: root.markDirty()
        }

        DsCheckBox {
            id: loyaltyBox
            text: qsTr("Loyalty points")
            onCheckedChanged: root.markDirty()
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
