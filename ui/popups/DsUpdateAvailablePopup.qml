import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

DsPopup {
    id: root
    width: 420
    padding: Theme.baseSpacing
    modal: true
    focus: true
    height: contentCol.implicitHeight + padding * 2

    contentItem: Item {
        Column {
            id: contentCol
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                width: parent.width
                text: qsTr("Update available")
                fontSize: Theme.h3
                color: Theme.txtPrimaryColor
            }

            DsLabel {
                width: parent.width
                text: appUpdater.latestIsPrerelease
                      ? qsTr("A beta build is ready to try.")
                      : qsTr("A newer Digisto release is ready.")
                fontSize: Theme.baseFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
            }

            DsLabel {
                width: parent.width
                text: qsTr("Current: %1").arg(appUpdater.currentVersion)
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
            }

            DsLabel {
                width: parent.width
                text: qsTr("Latest: %1%2")
                      .arg(appUpdater.latestVersion || appUpdater.latestTag)
                      .arg(appUpdater.latestIsPrerelease ? qsTr(" (beta)") : "")
                fontSize: Theme.baseFontSize
                color: Theme.txtPrimaryColor
                wrapMode: Text.WordWrap
            }

            DsLabel {
                visible: appUpdater.downloading
                width: parent.width
                text: qsTr("Downloading… %1%")
                      .arg(Math.round((appUpdater.downloadProgress || 0) * 100))
                fontSize: Theme.smFontSize
                color: Theme.infoColor
            }

            DsLabel {
                visible: !!appUpdater.statusMessage && !appUpdater.downloading
                width: parent.width
                text: appUpdater.statusMessage
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
            }

            RowLayout {
                width: parent.width
                spacing: Theme.smSpacing

                DsButton {
                    text: qsTr("Later")
                    Layout.fillWidth: true
                    enabled: !appUpdater.downloading
                    onClicked: root.close()
                }

                DsButton {
                    text: qsTr("Open release")
                    Layout.fillWidth: true
                    enabled: !appUpdater.downloading
                    bgColor: Theme.baseAlt1Color
                    onClicked: appUpdater.openReleasePage()
                }

                DsButton {
                    visible: appUpdater.canDownload
                    text: qsTr("Download")
                    Layout.fillWidth: true
                    busy: appUpdater.downloading
                    bgColor: Theme.primaryColor
                    textColor: Theme.baseColor
                    onClicked: appUpdater.downloadUpdate()
                }
            }
        }
    }

    Connections {
        target: appUpdater
        function onDownloadFinished(ok, pathOrError) {
            if (!root.visible)
                return
            if (ok) {
                toast.success(qsTr("Saved to Downloads"))
                dsController.openContainingFolder(pathOrError)
                root.close()
            } else {
                toast.error(pathOrError || qsTr("Download failed"))
            }
        }
    }
}
