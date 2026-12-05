import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

// User imports
import "../controls"
import "../views"
import "../popups"
import "../views/auth"

Item {
    id: root
    anchors.fill: parent

    // Flag to hold whether sidebar is visible
    property bool sidebarShown: true
    readonly property bool mobileNav: width < 720
    readonly property bool tellerSession: {
        var role = (dsController.loggedUser && dsController.loggedUser.role)
                ? String(dsController.loggedUser.role).toLowerCase() : ""
        return dsController.isLoggedIn && role === "cashier"
    }

    ColumnLayout {
        id: collayout
        spacing: 0
        anchors.fill: parent

        RowLayout {
            spacing: 0
            Layout.fillWidth: true
            Layout.fillHeight: true

            DsSideBar {
                id: sideBar
                visible: dsController.isLoggedIn && !root.mobileNav && !root.tellerSession
                Layout.preferredWidth: dsController.isLoggedIn && sidebarShown && !root.mobileNav && !root.tellerSession
                                           ? Theme.appSidebarWidth : 0
                Layout.fillHeight: true

                onMenuSelected: function(label) {
                    handleMenuSelected(label)
                }
            }

            Loader {
                id: applicationLoader
                active: true
                sourceComponent: dsController.isLoggedIn ? postAuthComponent : preAuthComponent
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }

        DsBottomNavBar {
            id: bottomNav
            visible: dsController.isLoggedIn && root.mobileNav && !root.tellerSession
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? Theme.lgBtnHeight + Theme.smSpacing : 0

            onMenuSelected: function(label) {
                handleMenuSelected(label)
            }
            onMoreClicked: moreDrawer.open()
        }
    }

    DsMoreMenuDrawer {
        id: moreDrawer
        width: root.width
        onMenuSelected: function(label) {
            handleMenuSelected(label)
        }
    }

    function handleMenuSelected(label) {
        if (!applicationLoader.item || !dsController.isLoggedIn)
            return

        // pre-auth stack has no AppStackLayout
        if (!applicationLoader.item.hasOwnProperty("dashboardLoader"))
            return

        var appStackLayout = applicationLoader.item
        switch(label) {
        case "dashboard": {
            appStackLayout.currentIndex = 0
            appStackLayout.dashboardLoader.active = true
            break
        }
        case "teller": {
            appStackLayout.currentIndex = 1
            appStackLayout.tellerLoader.active = true
            break
        }
        case "inventory": {
            appStackLayout.currentIndex = 2
            appStackLayout.inventoryLoader.active = true
            break
        }
        case "sales": {
            appStackLayout.currentIndex = 4
            appStackLayout.salesLoader.active = true
            break
        }
        case "creditors": {
            appStackLayout.currentIndex = 7
            appStackLayout.creditorsLoader.active = true
            break
        }
        case "staff": {
            appStackLayout.currentIndex = 3
            appStackLayout.staffLoader.active = true
            break
        }
        case "settings": {
            appStackLayout.currentIndex = 5
            appStackLayout.settingsLoader.active = true
            break
        }
        case "profile": {
            profilePopup.open()
            break
        }
        }
    }

    Component {
        id: preAuthComponent

        DsNavigationStack {
            id: preAuthStack

            Onboarding {
                id: onboardingPage
            }
        }
    }

    DsUserProfileContextPopup {
        id: profilePopup
    }

    Component {
        id: postAuthComponent

        AppStackLayout {
            id: appStackLayout

            Component.onCompleted: {
                var role = (dsController.loggedUser && dsController.loggedUser.role)
                        ? dsController.loggedUser.role : ""
                if (role === "cashier") {
                    globalModels.currentSideBarMenu = "teller"
                    appStackLayout.currentIndex = 1
                    appStackLayout.tellerLoader.active = true
                } else if (role === "stock_manager") {
                    globalModels.currentSideBarMenu = "inventory"
                    appStackLayout.currentIndex = 2
                    appStackLayout.inventoryLoader.active = true
                } else {
                    globalModels.currentSideBarMenu = "dashboard"
                    appStackLayout.dashboardLoader.active = true
                }
            }

            function overrideActiveTab() {
                globalModels.currentSideBarMenu = "inventory"
                appStackLayout.currentIndex = 2
                appStackLayout.inventoryLoader.active = true
            }
        }
    }
}
