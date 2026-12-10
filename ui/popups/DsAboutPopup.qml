import QtQuick
import app.digisto.modules

import "../controls"

DsPopup {
    id: root
    width: 360
    padding: Theme.baseSpacing
    modal: true
    focus: true
    height: aboutCol.implicitHeight + padding * 2

    contentItem: Item {
        Column {
            id: aboutCol
            width: parent.width
            spacing: Theme.smSpacing

            Item {
                width: parent.width
                height: 56

                Image {
                    width: 56
                    height: 56
                    anchors.centerIn: parent
                    fillMode: Image.PreserveAspectFit
                    source: "qrc:/assets/imgs/logo-nobg.png"
                }
            }

            DsLabel {
                width: parent.width
                text: qsTr("Digisto")
                fontSize: Theme.h1
                color: Theme.txtPrimaryColor
                horizontalAlignment: Text.AlignHCenter
            }

            DsLabel {
                width: parent.width
                text: qsTr("Counter sales, stock, and credit in one till.")
                fontSize: Theme.baseFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }

            DsLabel {
                width: parent.width
                text: qsTr("Version %1").arg(Qt.application.version || "0.3.0")
                fontSize: Theme.smFontSize
                color: Theme.txtPrimaryColor
                horizontalAlignment: Text.AlignHCenter
            }

            DsLabel {
                width: parent.width
                text: qsTr("Codeart Studios")
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                horizontalAlignment: Text.AlignHCenter
            }

            DsButton {
                text: qsTr("Close")
                width: parent.width
                onClicked: root.close()
            }
        }
    }
}
