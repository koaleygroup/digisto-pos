import QtQuick
import QtQuick.Controls
import app.digisto.modules

import "../controls"

DsDrawer {
    id: root
    title: qsTr("Help")
    width: 440
    closePolicy: Drawer.CloseOnEscape | Drawer.CloseOnPressOutside

    readonly property var topics: [
        {
            title: qsTr("Till"),
            body: qsTr("Ring up a sale, take cash or another payment you have switched on, and print a receipt when a printer is connected.")
        },
        {
            title: qsTr("Stock"),
            body: qsTr("Keep products, receive goods, and look up suppliers. Promotions appear here when they are switched on for the business.")
        },
        {
            title: qsTr("Books"),
            body: qsTr("Review sales for today, this week, this month, or a range you choose.")
        },
        {
            title: qsTr("Staff"),
            body: qsTr("Add people who can sign in, and see who is a teller, a manager, or a stock manager.")
        },
        {
            title: qsTr("Clients"),
            body: qsTr("Keep credit customers and record the payments they make against what they owe.")
        },
        {
            title: qsTr("Settings"),
            body: qsTr("Appearance, the business on receipts, payment methods, printers, scanners, the cash drawer and other devices, outgoing mail, and your password. Open Settings from this Help menu.")
        }
    ]

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: topicCol.implicitHeight + Theme.baseSpacing * 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick

        Column {
            id: topicCol
            width: parent.width - Theme.baseSpacing * 2
            x: Theme.baseSpacing
            y: Theme.smSpacing
            spacing: Theme.smSpacing

            DsLabel {
                width: parent.width
                text: qsTr("A short guide to the parts of Digisto you will use at the counter.")
                fontSize: Theme.baseFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
            }

            Repeater {
                model: root.topics

                delegate: Column {
                    width: topicCol.width
                    spacing: Theme.btnRadius

                    DsLabel {
                        width: parent.width
                        text: modelData.title
                        fontSize: Theme.xlFontSize
                        color: Theme.txtPrimaryColor
                    }

                    DsLabel {
                        width: parent.width
                        text: modelData.body
                        fontSize: Theme.baseFontSize
                        color: Theme.txtHintColor
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }
}
