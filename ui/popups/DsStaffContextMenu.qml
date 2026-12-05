import QtQuick
import QtQuick.Controls.Basic
import app.digisto.modules

import "../controls"

Popup {
    id: root
    width: 260
    padding: Theme.btnRadius
    modal: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property var person: null

    signal changeRole(var person)
    signal toggleHold(var person)
    signal resetPassword(var person)
    signal deletePerson(var person)

    function openFor(staff, x, y) {
        person = staff
        root.x = x
        root.y = y
        open()
    }

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
        border.width: 1
        border.color: Theme.baseAlt1Color
    }

    contentItem: Column {
        spacing: Theme.btnRadius
        width: root.availableWidth

        DsLabel {
            width: parent.width
            text: person ? (person.name || qsTr("Staff")) : ""
            elide: DsLabel.ElideRight
            color: Theme.txtHintColor
            fontSize: Theme.smFontSize
            leftPadding: Theme.btnRadius
            rightPadding: Theme.btnRadius
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.baseAlt1Color
        }

        DsButton {
            width: parent.width
            height: Theme.btnHeight
            text: qsTr("Change permissions")
            textColor: Theme.txtPrimaryColor
            bgColor: "transparent"
            bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
            bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
            onClicked: {
                root.close()
                root.changeRole(root.person)
            }
        }

        DsButton {
            width: parent.width
            height: Theme.btnHeight
            text: person && person.active ? qsTr("Put on hold") : qsTr("Restore")
            enabled: !!person && person.id !== (dsController.loggedUser && dsController.loggedUser.id)
            textColor: Theme.txtPrimaryColor
            bgColor: "transparent"
            bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
            bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
            onClicked: {
                root.close()
                root.toggleHold(root.person)
            }
        }

        DsButton {
            width: parent.width
            height: Theme.btnHeight
            text: qsTr("Reset password")
            textColor: Theme.txtPrimaryColor
            bgColor: "transparent"
            bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
            bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
            onClicked: {
                root.close()
                root.resetPassword(root.person)
            }
        }

        DsButton {
            width: parent.width
            height: Theme.btnHeight
            text: qsTr("Delete user")
            enabled: !!person && person.id !== (dsController.loggedUser && dsController.loggedUser.id)
            textColor: Theme.dangerColor
            bgColor: "transparent"
            bgHover: withOpacity(Theme.dangerAltColor, 0.8)
            bgDown: withOpacity(Theme.dangerAltColor, 0.6)
            onClicked: {
                root.close()
                root.deletePerson(root.person)
            }
        }
    }
}
