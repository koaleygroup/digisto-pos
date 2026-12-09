
import QtQuick
import QtQuick.Controls

ApplicationWindow {
    visible: true
    width: 300
    height: 200

    component DrawerBase: Drawer {
        id: root
        width: 200
        height: 200
        default property alias body: bodyHost.data
        property alias tools: tools.data
        contentItem: Item {
            objectName: "content"
            Item {
                id: bodyHost
                objectName: "body"
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 30
            }
            Row {
                id: tools
                objectName: "tools"
                height: 20
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                spacing: 4
            }
        }
        property string report: ""
        Component.onCompleted: {
            var lines = []
            lines.push("bodyChildren=" + bodyHost.children.length)
            for (var i = 0; i < bodyHost.children.length; ++i)
                lines.push("body:" + bodyHost.children[i].objectName)
            lines.push("toolChildren=" + tools.children.length)
            for (var j = 0; j < tools.children.length; ++j)
                lines.push("tool:" + tools.children[j].objectName)
            lines.push("contentChildren=" + contentItem.children.length)
            var visual = [childRect, childText, toolA]
            // ids not in scope? they are outside. Can't see instance children ids from type.
            report = lines.join(" | ")
        }
    }

    DrawerBase {
        id: d
        property string report2: ""
        Rectangle { id: childRect; objectName: "childRect"; width: 10; height: 10; color: "blue" }
        Text { id: childText; objectName: "childText"; text: "hi" }
        tools: Rectangle { id: toolA; objectName: "toolA"; width: 8; height: 8; color: "red" }
        Component.onCompleted: {
            function vp(it) {
                var p = it.parent
                return (p ? (p.objectName || p.toString()) : "null") + " x=" + it.x + " y=" + it.y + " w=" + it.width
            }
            d.report2 = "rectParent=" + vp(childRect) + " ;; textParent=" + vp(childText) + " ;; toolParent=" + vp(toolA)
        }
    }
}
