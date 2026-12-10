import QtQuick
import app.digisto.modules

import "../controls"

DsPopup {
    id: root
    width: 380
    padding: Theme.baseSpacing
    modal: true
    focus: true
    height: aboutCol.implicitHeight + padding * 2

    component AboutLink : Item {
        id: link
        property string label: ""
        property string linkUrl: ""
        width: parent ? parent.width : 0
        height: linkText.implicitHeight + Theme.btnRadius

        DsLabel {
            id: linkText
            width: parent.width
            text: link.label
            fontSize: Theme.smFontSize
            color: linkMa.containsMouse ? Theme.primaryColor : Theme.infoColor
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            anchors.verticalCenter: parent.verticalCenter
        }

        MouseArea {
            id: linkMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Qt.openUrlExternally(link.linkUrl)
        }
    }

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
                text: qsTr("Version %1").arg(appUpdater.currentVersion || Qt.application.version || "0.0.0")
                fontSize: Theme.smFontSize
                color: Theme.txtPrimaryColor
                horizontalAlignment: Text.AlignHCenter
            }

            DsButton {
                text: qsTr("Check for Updates")
                width: parent.width
                busy: appUpdater.checking
                enabled: !appUpdater.checking && !appUpdater.downloading
                onClicked: appUpdater.checkForUpdates(dsController.includeBetaUpdates, false)
            }

            DsLabel {
                width: parent.width
                text: qsTr("A product of Koaley Group")
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                horizontalAlignment: Text.AlignHCenter
            }

            AboutLink {
                label: qsTr("digisto.koaleygroup.dev")
                linkUrl: "https://digisto.koaleygroup.dev"
            }

            AboutLink {
                label: qsTr("Star the git repo")
                linkUrl: "https://github.com/codeartstudios/digisto-app"
            }

            AboutLink {
                label: qsTr("Report an issue")
                linkUrl: "https://github.com/codeartstudios/digisto-app/issues/new"
            }

            AboutLink {
                label: qsTr("Enjoying Digisto? Support the mission")
                linkUrl: "https://koaleygroup.dev"
            }

            DsButton {
                text: qsTr("Close")
                width: parent.width
                onClicked: root.close()
            }
        }
    }
}
