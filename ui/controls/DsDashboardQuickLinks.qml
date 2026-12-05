import QtQuick
import app.digisto.modules

Rectangle {
    id: root
    radius: Theme.btnRadius
    color: Theme.baseColor
    border.width: 1
    border.color: Theme.shadowColor
    implicitHeight: linksCol.implicitHeight + 2 * Theme.xsSpacing
    clip: true

    signal closeDayClicked()
    signal priceListClicked()
    signal reprintClicked()

    Column {
        id: linksCol
        width: parent.width - 2 * Theme.xsSpacing
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Theme.xsSpacing
        spacing: Theme.btnRadius

        DsLabel {
            width: parent.width
            text: qsTr("Quick Links")
            fontSize: Theme.xlFontSize
            height: Theme.btnHeight
            color: Theme.txtHintColor
            isBold: true
            elide: DsLabel.ElideRight
            bottomPadding: Theme.xsSpacing
        }

        DsDashboardQuickLinksDelegate {
            width: parent.width
            text: qsTr("Close day")
            onClicked: root.closeDayClicked()
        }

        DsDashboardQuickLinksDelegate {
            width: parent.width
            text: qsTr("Price list")
            onClicked: root.priceListClicked()
        }

        DsDashboardQuickLinksDelegate {
            width: parent.width
            text: qsTr("Reprint last slip")
            onClicked: root.reprintClicked()
        }
    }
}
