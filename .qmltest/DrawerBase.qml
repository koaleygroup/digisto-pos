
import QtQuick
import QtQuick.Controls
Drawer {
    id: root
    width: 200
    height: 200
    default property alias body: bodyHost.data
    property alias tools: tools.data
    contentItem: Item {
        objectName: "content"
        Item { id: bodyHost; objectName: "body"; anchors.fill: parent }
        Row { id: tools; objectName: "tools"; height: 10; width: parent.width }
    }
    Component.onCompleted: {
        var names = []
        for (var i = 0; i < bodyHost.children.length; ++i)
            names.push(bodyHost.children[i].objectName + ":" + bodyHost.children[i].toString())
        console.log("BODY", bodyHost.children.length, names.join(" | "))
        var tnames = []
        for (var j = 0; j < tools.children.length; ++j)
            tnames.push(tools.children[j].objectName)
        console.log("TOOLS", tools.children.length, tnames.join(","))
        console.log("CONTENT", contentItem.children.length)
    }
}
