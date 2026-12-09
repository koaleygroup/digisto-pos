
import QtQuick
import QtQuick.Controls
ApplicationWindow {
    visible: true
    width: 300
    height: 200
    component DrawerBase: Drawer {
        id: root
        width: 220
        height: 180
        default property alias body: bodyHost.data
        property alias tools: tools.data
        property string report: ""
        contentItem: Item {
            Item { id: bodyHost; objectName: "body"; anchors.fill: parent }
            Row { id: tools; objectName: "tools"; spacing: 6; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 30 }
        }
        Component.onCompleted: report = "tools=" + tools.children.length + " body=" + bodyHost.children.length
    }
    DrawerBase {
        id: d
        Rectangle { objectName: "bodyChild"; width: 4; height: 4 }
        tools: [
            Rectangle { objectName: "a"; width: 12; height: 12; color: "red" },
            Rectangle { objectName: "b"; implicitWidth: 20; implicitHeight: 12; color: "blue" }
        ]
    }
    Component.onCompleted: console.log("REPORT", d.report)
}
