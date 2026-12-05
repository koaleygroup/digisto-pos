import QtQuick
import app.digisto.modules

ListView {
    id: root
    spacing: Theme.btnRadius

    signal menuSelected(var label)

    delegate: DsSidebarMenuItem {
        isActive: globalModels.currentSideBarMenu === model.label
        iconType: model.iconType
        toolTip: model.tooltip
        anchors.horizontalCenter: parent.horizontalCenter
        onActivated: function(label) { root.menuSelected(label) }
    }
}
