import QtQuick
import QtQuick.Layouts
import app.digisto.modules

Rectangle {
    id: root
    color: Theme.bodyColor
    height: Theme.lgBtnHeight + Theme.smSpacing
    border.width: 0

    signal menuSelected(var label)
    signal moreClicked()

    readonly property var primaryMenus: [
        { label: "dashboard", tooltip: qsTr("Dashboard"), iconType: IconType.chalkboard },
        { label: "teller", tooltip: qsTr("Teller"), iconType: IconType.shoppingCartBolt },
        { label: "inventory", tooltip: qsTr("Inventory"), iconType: IconType.database }
    ]

    // Top hairline
    Rectangle {
        width: parent.width
        height: 1
        color: Theme.baseAlt1Color
        anchors.top: parent.top
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.xsSpacing
        anchors.rightMargin: Theme.xsSpacing
        anchors.topMargin: Theme.btnRadius
        anchors.bottomMargin: Theme.btnRadius
        spacing: Theme.btnRadius

        Repeater {
            model: globalModels.bottomPrimary

            delegate: DsBottomNavItem {
                Layout.fillWidth: true
                Layout.fillHeight: true
                label: modelData.label
                title: modelData.tooltip
                iconType: modelData.iconType
                isActive: globalModels.currentSideBarMenu === modelData.label
                onClicked: {
                    globalModels.currentSideBarMenu = modelData.label
                    root.menuSelected(modelData.label)
                }
            }
        }

        DsBottomNavItem {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "more"
            title: qsTr("More")
            iconType: IconType.menu2
            isActive: false
            onClicked: root.moreClicked()
        }
    }
}
