import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

Popup {
    id: root
    width: 700
    height: 480
    modal: true
    x: (mainApp.width-width)/2
    y: (mainApp.height-height)/2
    closePolicy: Popup.NoAutoClose

    signal creditorAdded()

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
    }

    contentItem: Item {
        anchors.fill: parent

        ColumnLayout {
            spacing: Theme.baseSpacing
            anchors.fill: parent

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.btnHeight
                Layout.leftMargin: Theme.baseSpacing
                Layout.rightMargin: Theme.baseSpacing
                Layout.topMargin: Theme.xsSpacing

                DsLabel {
                    fontSize: Theme.h1
                    color: Theme.txtHintColor
                    text: qsTr("New Creditor")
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

            ScrollView {
                id: scrollview
                Layout.fillWidth: true
                Layout.fillHeight: true

                Column {
                    width: scrollview.width
                    spacing: Theme.smSpacing

                    DsInputWithLabel {
                        id: nameinput
                        label: qsTr("Creditor Name")
                        mandatory: true
                        input.placeholderText: qsTr("Full name / business name")
                        width: parent.width - 2*Theme.baseSpacing
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    DsInputWithLabel {
                        id: idnumberinput
                        label: qsTr("ID / Passport No.")
                        input.placeholderText: qsTr("Optional national ID")
                        width: parent.width - 2*Theme.baseSpacing
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    Row {
                        spacing: Theme.smSpacing
                        width: parent.width - 2*Theme.baseSpacing
                        anchors.horizontalCenter: parent.horizontalCenter

                        DsInputWithLabel {
                            id: emailinput
                            label: qsTr("Email")
                            input.placeholderText: qsTr("user@email.com")
                            width: (parent.width-parent.spacing)/2
                        }

                        DsInputMobileNumber {
                            id: mobileinput
                            label: qsTr("Mobile")
                            input.placeholderText: qsTr("07xx xxx xxx")
                            width: (parent.width-parent.spacing)/2
                        }
                    }

                    DsInputWithLabel {
                        id: notesinput
                        label: qsTr("Notes")
                        input.placeholderText: qsTr("Optional approval notes")
                        width: parent.width - 2*Theme.baseSpacing
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    RowLayout {
                        width: parent.width - 2*Theme.baseSpacing
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Theme.xsSpacing

                        DsLabel {
                            text: qsTr("Approved for credit sales")
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                        }

                        DsSwitch {
                            id: approvedswitch
                            checked: true
                            Layout.alignment: Qt.AlignVCenter
                        }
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
                        enabled: dsPermissionManager.canCreateCreditors
                        busy: addcreditorrequest.running
                        text: qsTr("Submit")
                        iconType: IconType.playlistAdd
                        onClicked: addCreditor()
                    }
                }
            }
        }
    }

    Requests {
        id: addcreditorrequest
        path: "/api/collections/creditors/records"
        baseUrl: dsController.baseUrl
        token: dsController.token
        method: "POST"
    }

    function addCreditor() {
        if (!dsPermissionManager.canCreateCreditors) {
            showMessage(qsTr("Yuck!"),
                        qsTr("Seems you don't have access to this feature, check with your admin!"))
            return
        }

        var name = nameinput.input.text.trim()
        var email = emailinput.input.text.trim()
        var mobile = null

        if (name.length <= 2) {
            showMessage(qsTr("Creditor Error!"),
                        qsTr("Creditor name is required and must be more than 2 characters."))
            return
        }

        if (!mobileinput.selectedCountry && mobileinput.text.trim() !== "") {
            showMessage(qsTr("Creditor Error!"),
                        qsTr("Select country code for the mobile number."))
            return
        }

        if (mobileinput.selectedCountry && parseInt(mobileinput.input.text.trim()) < 10000000) {
            showMessage(qsTr("Creditor Error!"), qsTr("Mobile number is not valid!"))
            return
        }

        if (mobileinput.selectedCountry && parseInt(mobileinput.input.text.trim()) >= 10000000) {
            mobile = {
                dial_code: mobileinput.selectedCountry.dial_code,
                number: parseInt(mobileinput.input.text.trim())
            }
        }

        if (email !== "" && !/^\w+([\.-]?\w+)*@\w+([\.-]?\w+)*(\.\w{2,3})+$/.test(email)) {
            showMessage(qsTr("Creditor Error!"),
                        qsTr("The format of the email provided is not right."))
            return
        }

        var body = {
            name: name,
            email: email,
            id_number: idnumberinput.input.text.trim(),
            notes: notesinput.input.text.trim(),
            approved: approvedswitch.checked,
            balance: 0,
            organization: dsController.workspaceId
        }
        if (mobile)
            body["mobile"] = mobile

        addcreditorrequest.clear()
        addcreditorrequest.body = body
        var res = addcreditorrequest.send()

        if (res.status === 201) {
            root.close()
            toast.success(qsTr("Creditor added and ready for credit sales."))
            root.creditorAdded()
        } else {
            showMessage(qsTr("Creditor Error!"),
                        qsTr("Error creating creditor, error ") + res.status.toString())
        }
    }

    function clearInputs() {
        nameinput.input.text = ""
        idnumberinput.input.text = ""
        emailinput.input.text = ""
        notesinput.input.text = ""
        mobileinput.input.text = ""
        mobileinput.clear()
        approvedswitch.checked = true
    }

    onOpened: {
        clearInputs()
        nameinput.input.forceActiveFocus()
    }
}
