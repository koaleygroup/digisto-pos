import QtQuick
import app.digisto.modules

ListView {
    id: root
    spacing: Theme.btnRadius

    signal menuSelected(var label)

    delegate: DsSidebarMenuItem {
        width: root.width
        isActive: globalModels.currentSideBarMenu === model.label
        iconType: model.iconType
        toolTip: model.tooltip
        toolTipShown: false
        onActivated: function(label) { root.menuSelected(label) }
    }
}
