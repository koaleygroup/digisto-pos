import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

Rectangle {
    id: root
    implicitHeight: Theme.lgBtnHeight + Theme.xsSpacing
    color: Theme.bodyColor

    signal navigate(string view, string action)
    signal utilityRequested(string id)
    signal profileRequested(Item anchor)

    property string menuView: ""
    property bool menuIsViewList: false

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.baseAlt1Color
        anchors.bottom: parent.bottom
    }

    MouseArea {
        anchors.fill: parent
        enabled: !dsController.systemWindowBorder
        onPressed: mainApp.beginWindowMove()
        onDoubleClicked: mainApp.toggleMaximized()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.smSpacing
        anchors.rightMargin: dsController.systemWindowBorder ? Theme.smSpacing : 46 * 3
        spacing: Theme.smSpacing

        Image {
            fillMode: Image.PreserveAspectFit
            source: "qrc:/assets/imgs/logo-nobg.png"
            Layout.preferredWidth: Theme.btnHeight
            Layout.preferredHeight: Theme.btnHeight
            Layout.alignment: Qt.AlignVCenter
        }

        Item {
            id: viewsButton
            visible: (globalModels.viewMenus || []).length > 1
            implicitWidth: viewsRow.implicitWidth + Theme.baseSpacing
            implicitHeight: Theme.btnHeight
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: visible ? implicitWidth : 0

            Rectangle {
                anchors.fill: parent
                radius: Theme.btnRadius
                color: viewsMa.pressed ? withOpacity(Theme.baseAlt1Color, 0.6)
                                       : viewsMa.containsMouse ? withOpacity(Theme.baseAlt1Color, 0.8)
                                                               : "transparent"
            }

            Row {
                id: viewsRow
                spacing: Theme.xsSpacing / 2
                anchors.centerIn: parent

                DsLabel {
                    text: root.currentViewLabel()
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                DsIcon {
                    iconType: IconType.caretDown
                    iconSize: 14
                    iconColor: Theme.txtHintColor
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: viewsMa
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.openMenu(viewsButton, globalModels.viewMenus, "", true)
            }
        }

        Flickable {
            id: sectionFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: sectionRow.implicitWidth
            contentHeight: height
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            interactive: contentWidth > width

            Row {
                id: sectionRow
                spacing: Theme.xsSpacing
                height: Theme.btnHeight
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: globalModels.sectionMenus

                    delegate: Item {
                        id: sectionBtn
                        width: sectionRowInner.implicitWidth + Theme.baseSpacing
                        height: Theme.btnHeight

                        readonly property bool active: globalModels.currentSideBarMenu === modelData.view

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.btnRadius
                            color: sectionMa.pressed ? withOpacity(Theme.baseAlt1Color, 0.6)
                                                     : sectionBtn.active || sectionMa.containsMouse ? Theme.baseAlt1Color
                                                                                                     : "transparent"
                        }

                        Row {
                            id: sectionRowInner
                            spacing: Theme.xsSpacing / 2
                            anchors.centerIn: parent

                            DsLabel {
                                text: modelData.label
                                fontSize: Theme.baseFontSize
                                color: Theme.txtPrimaryColor
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            DsIcon {
                                iconType: IconType.caretDown
                                iconSize: 14
                                iconColor: Theme.txtHintColor
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: sectionMa
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.openMenu(sectionBtn, modelData.items, modelData.view, false)
                        }
                    }
                }
            }
        }

        Item {
            id: profileButton
            implicitWidth: Math.min(200, profileRow.implicitWidth + Theme.smSpacing)
            implicitHeight: Theme.btnHeight
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                anchors.fill: parent
                radius: Theme.btnRadius
                color: profileMa.pressed ? withOpacity(Theme.baseAlt1Color, 0.6)
                                          : profileMa.containsMouse ? withOpacity(Theme.baseAlt1Color, 0.8)
                                                                    : "transparent"
            }

            Row {
                id: profileRow
                spacing: Theme.xsSpacing / 2
                anchors.centerIn: parent

                DsIcon {
                    iconType: IconType.userScreen
                    iconSize: 18
                    iconColor: Theme.txtPrimaryColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                DsLabel {
                    text: profileName()
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, 120)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: profileMa
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.profileRequested(profileButton)
            }
        }
    }

    Popup {
        id: menuPopup
        padding: Theme.xsSpacing / 2
        width: 220
        height: Math.min((entries ? entries.length : 0) * Theme.btnHeight + padding * 2, 420)
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        property var entries: []

        background: Rectangle {
            color: Theme.bodyColor
            radius: Theme.btnRadius
            border.width: 1
            border.color: Theme.baseAlt1Color
        }

        contentItem: Flickable {
            contentHeight: menuCol.implicitHeight
            contentWidth: width
            clip: true
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: menuCol
                width: parent.width

                Repeater {
                    model: menuPopup.entries

                    delegate: Rectangle {
                        width: menuCol.width
                        height: Theme.btnHeight
                        radius: Theme.btnRadius
                        color: itemMa.pressed ? withOpacity(Theme.baseAlt1Color, 0.6)
                                              : itemMa.containsMouse ? withOpacity(Theme.baseAlt1Color, 0.8)
                                                                     : "transparent"

                        DsLabel {
                            text: modelData.label
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.smSpacing
                            anchors.right: parent.right
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: itemMa
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                var entry = modelData
                                var isViewList = root.menuIsViewList
                                var view = root.menuView
                                menuPopup.close()
                                if (entry.kind === "popup")
                                    root.utilityRequested(entry.id)
                                else if (entry.kind === "page")
                                    root.navigate(entry.view || view, "")
                                else if (isViewList)
                                    root.navigate(entry.view, "")
                                else
                                    root.navigate(view, entry.id)
                            }
                        }
                    }
                }
            }
        }
    }

    function currentViewLabel() {
        var menus = globalModels.viewMenus || []
        for (var i = 0; i < menus.length; i++) {
            if (menus[i].view === globalModels.currentSideBarMenu)
                return menus[i].label
        }
        return qsTr("Views")
    }

    function profileName() {
        var user = dsController.loggedUser || {}
        if (!user.name)
            return qsTr("Account")
        return Utils.toSentenceCase(user.name)
    }

    function openMenu(anchor, entries, view, isViewList) {
        if (!anchor || !entries || entries.length === 0)
            return
        menuView = view || ""
        menuIsViewList = !!isViewList
        menuPopup.entries = entries
        var pos = anchor.mapToItem(root, 0, anchor.height)
        var menuX = pos.x
        if (menuX + menuPopup.width > root.width - Theme.xsSpacing)
            menuX = root.width - menuPopup.width - Theme.xsSpacing
        menuPopup.x = Math.max(Theme.xsSpacing, menuX)
        menuPopup.y = pos.y + Theme.btnRadius
        menuPopup.open()
    }
}
