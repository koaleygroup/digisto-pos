import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../popups"

Drawer {
    id: root
    width: 400
    height: mainApp.height
    padding: 0
    edge: Qt.RightEdge
    modal: true
    closePolicy: Drawer.NoAutoClose

    // Title block. `crumb` is the segment after " / ". `subtitle` sits under the title.
    property string title: ""
    property string crumb: ""
    property string subtitle: ""

    // Right side of the title row (refresh and similar). Not for commit actions.
    property alias headerTrailing: headerTools.data

    // Commit actions. Leading is the left side of the footer, actions the right.
    property alias footerLeading: footerLead.data
    property alias footerActions: footerTools.data

    // Drawer body. Declared children of a DsDrawer land here, between header and footer.
    default property alias body: bodyHost.data

    property alias bgrect: bg
    property alias topCloseButtonShown: clsbtn.visible
    property alias toast: toast
    property alias messageBox: messageBox
    property alias request: r

    // Vertical center of the round close button, measured from the top of the drawer.
    readonly property real titleCenterY: clsbtn.y + clsbtn.height / 2
    readonly property real footerHeight: Theme.btnHeight + Theme.smSpacing * 2
    readonly property bool headerActive: title !== "" || crumb !== "" || subtitle !== ""
                                         || headerTools.visibleChildren.length > 0
    readonly property bool footerActive: footerLead.visibleChildren.length > 0
                                         || footerTools.visibleChildren.length > 0
    readonly property real headerHeight: {
        if (!headerActive)
            return 0
        var base = titleCenterY * 2
        if (subtitle === "")
            return base
        var needed = titleCenterY + titleLabel.implicitHeight / 2 + Theme.xsSpacing / 2
                + subtitleLabel.implicitHeight + Theme.smSpacing
        return Math.max(base, needed)
    }

    background: Rectangle {
        id: bg
        color: Theme.bodyColor

        Rectangle {
            id: clsbtn
            height: Theme.btnHeight
            width: Theme.btnHeight + Theme.btnHeight / 2
            color: parent.color
            radius: height / 2
            anchors.top: parent.top
            anchors.right: parent.left
            anchors.topMargin: Theme.btnHeight / 2
            anchors.rightMargin: -Theme.btnHeight / 2

            DsIconButton {
                height: parent.height - Theme.btnRadius
                width: height
                iconType: IconType.x
                radius: height / 2
                textColor: Theme.dangerColor
                bgColor: Theme.dangerAltColor
                toolTip: qsTr("Close")
                anchors.left: parent.left
                anchors.leftMargin: Theme.btnRadius / 2
                anchors.verticalCenter: parent.verticalCenter

                onClicked: root.close()
            }
        }
    }

    contentItem: Item {
        id: contentRoot

        Item {
            id: bodyHost
            clip: true
            anchors.top: headerBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: footerBar.height
        }

        Item {
            id: headerBar
            z: 2
            visible: root.headerActive
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.headerActive ? root.headerHeight : 0

            RowLayout {
                id: titleRow
                spacing: Theme.xsSpacing / 2
                anchors.left: parent.left
                anchors.leftMargin: Theme.baseSpacing
                anchors.right: headerTools.left
                anchors.rightMargin: Theme.smSpacing
                anchors.verticalCenter: parent.top
                anchors.verticalCenterOffset: root.titleCenterY

                DsLabel {
                    id: titleLabel
                    text: root.title
                    fontSize: Theme.h1
                    color: Theme.txtHintColor
                    topPadding: 0
                    bottomPadding: 0
                    elide: Text.ElideRight
                    Layout.fillWidth: root.crumb === ""
                    Layout.alignment: Qt.AlignVCenter
                }

                DsLabel {
                    visible: root.crumb !== ""
                    text: qsTr("/")
                    fontSize: Theme.h1
                    color: Theme.txtHintColor
                    topPadding: 0
                    bottomPadding: 0
                    Layout.alignment: Qt.AlignVCenter
                }

                DsLabel {
                    visible: root.crumb !== ""
                    text: root.crumb
                    fontSize: Theme.h2
                    color: Theme.txtPrimaryColor
                    topPadding: 0
                    bottomPadding: 0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            DsLabel {
                id: subtitleLabel
                visible: text !== ""
                text: root.subtitle
                fontSize: Theme.h2
                color: Theme.txtPrimaryColor
                elide: Text.ElideRight
                anchors.left: parent.left
                anchors.leftMargin: Theme.baseSpacing
                anchors.right: parent.right
                anchors.rightMargin: Theme.baseSpacing
                anchors.top: titleRow.bottom
                anchors.topMargin: Theme.xsSpacing / 2
            }

            RowLayout {
                id: headerTools
                spacing: Theme.smSpacing
                anchors.right: parent.right
                anchors.rightMargin: Theme.baseSpacing
                anchors.verticalCenter: parent.top
                anchors.verticalCenterOffset: root.titleCenterY
            }
        }

        RowLayout {
            id: footerLead
            z: 3
            spacing: Theme.smSpacing
            anchors.left: parent.left
            anchors.leftMargin: Theme.baseSpacing
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.max(0, (root.footerHeight - implicitHeight) / 2)
        }

        RowLayout {
            id: footerTools
            z: 3
            spacing: Theme.smSpacing
            anchors.right: parent.right
            anchors.rightMargin: Theme.baseSpacing
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.max(0, (root.footerHeight - implicitHeight) / 2)
        }

        Rectangle {
            id: footerBar
            z: 2
            visible: root.footerActive
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: root.footerActive ? root.footerHeight : 0
            color: Theme.baseAlt1Color

            Rectangle {
                anchors.top: parent.top
                width: parent.width
                height: 2
                color: Theme.baseAlt4Color
            }
        }

        DsMessageBox {
            id: messageBox
            width: Math.min(400, Math.max(280, root.width - Theme.baseSpacing * 2))
            x: (root.width - width) / 2
            y: (root.height - height) / 2
            z: 30

            function showMessage(_title, _info) {
                messageBox.title = _title
                messageBox.info = _info
                messageBox.open()
            }
        }

        DsToast {
            id: toast
            x: (parent.width - width) / 2
            width: 300
            z: 20
        }

        Requests {
            id: r
            token: dsController.token
            baseUrl: dsController.baseUrl
        }
    }

    function showMessage(title="", info="") {
        messageBox.showMessage(title, info)
    }
}
