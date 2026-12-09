
import QtQuick
import QtQuick.Controls
import TmpTest
ApplicationWindow {
    visible: true
    width: 100
    height: 100
    DrawerBase {
        Rectangle { objectName: "childRect"; width: 10; height: 10; color: "blue" }
        Text { objectName: "childText"; text: "hi" }
        tools: [
            Rectangle { objectName: "toolA"; width: 4; height: 4; color: "red" },
            Rectangle { objectName: "toolB"; width: 4; height: 4; color: "green" }
        ]
    }
}
