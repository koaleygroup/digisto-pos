import QtQuick
import QtQuick.Controls
import app.digisto.modules

import "../controls"
import "../js/main.js" as DsMain

DsPopup {
    id: root
    width: 240
    padding: Theme.xsSpacing / 2
    modal: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    height: col.implicitHeight + padding * 2

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
        border.width: 1
        border.color: Theme.baseAlt1Color
    }

    contentItem: Item {
        Column {
            id: col
            width: parent.width
            spacing: 0

            Column {
                width: parent.width
                spacing: 2
                topPadding: Theme.smSpacing
                bottomPadding: Theme.smSpacing
                leftPadding: Theme.smSpacing
                rightPadding: Theme.smSpacing

                DsLabel {
                    width: parent.width - Theme.smSpacing * 2
                    text: qsTr("Signed in")
                    fontSize: Theme.xsFontSize
                    color: Theme.txtHintColor
                }

                DsLabel {
                    width: parent.width - Theme.smSpacing * 2
                    text: displayName()
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    elide: Text.ElideRight
                }

                DsLabel {
                    width: parent.width - Theme.smSpacing * 2
                    text: roleLabel()
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                    elide: Text.ElideRight
                }

                DsLabel {
                    visible: emailText() !== ""
                    width: parent.width - Theme.smSpacing * 2
                    text: emailText()
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.baseAlt1Color
            }

            Rectangle {
                width: parent.width
                height: Theme.btnHeight
                radius: Theme.btnRadius
                color: signOutMa.pressed ? withOpacity(Theme.baseAlt1Color, 0.6)
                                          : signOutMa.containsMouse ? withOpacity(Theme.baseAlt1Color, 0.8)
                                                                    : "transparent"

                DsLabel {
                    text: qsTr("Sign out")
                    fontSize: Theme.baseFontSize
                    color: Theme.dangerColor
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.smSpacing
                    anchors.right: parent.right
                    elide: Text.ElideRight
                }

                MouseArea {
                    id: signOutMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        root.close()
                        DsMain.logout()
                    }
                }
            }
        }
    }

    function displayName() {
        var user = dsController.loggedUser || {}
        if (!user.name || String(user.name).trim() === "")
            return qsTr("Account")
        return Utils.toSentenceCase(user.name)
    }

    function roleLabel() {
        var user = dsController.loggedUser || {}
        var role = String(user.role || "")
        var roles = globalModels.rolesModel || []
        for (var i = 0; i < roles.length; i++) {
            if (roles[i].id === role)
                return roles[i].label
        }
        if (role.trim() === "")
            return qsTr("Staff")
        return Utils.toSentenceCase(role)
    }

    function emailText() {
        var user = dsController.loggedUser || {}
        return user.email ? String(user.email) : ""
    }

    function openUnder(item) {
        if (!item)
            return
        var overlay = Overlay.overlay
        if (!overlay)
            return
        parent = overlay
        var popupWidth = width > 0 ? width : 240
        var pos = item.mapToItem(overlay, 0, item.height)
        var nextX = pos.x + item.width - popupWidth
        x = Math.max(Theme.xsSpacing, Math.min(nextX, overlay.width - popupWidth - Theme.xsSpacing))
        y = pos.y + Theme.btnRadius
        open()
    }
}
