import QtQuick
import QtQuick.Layouts

// User imports
import "../controls"
import "../popups"
import "../views/auth"

Item {
    id: root

    readonly property bool tellerSession: {
        var role = (dsController.loggedUser && dsController.loggedUser.role)
                ? String(dsController.loggedUser.role).toLowerCase() : ""
        return dsController.isLoggedIn && role === "cashier"
    }

    ColumnLayout {
        id: collayout
        spacing: 0
        anchors.fill: parent

        DsTopBar {
            id: topBar
            visible: dsController.isLoggedIn
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? implicitHeight : 0

            onNavigate: function(view, action) {
                requestNavigation(view, action)
            }
            onUtilityRequested: function(id) {
                if (id === "about")
                    aboutPopup.open()
                else
                    helpDrawer.open()
            }
            onProfileRequested: function(anchor) {
                profilePopup.openUnder(anchor)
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

    DsLeaveTillPopup {
        id: leaveTillPopup
        onAuthenticated: applyNavigation(leaveTillPopup.pendingView, leaveTillPopup.pendingAction)
    }

    DsUserProfileContextPopup {
        id: profilePopup
    }

    DsHelpDrawer {
        id: helpDrawer
    }

    DsAboutPopup {
        id: aboutPopup
    }

    function requestNavigation(view, action) {
        if (!view || !dsController.isLoggedIn)
            return

        var leavingTill = globalModels.currentSideBarMenu === "teller" && view !== "teller"
        if (leavingTill && !root.tellerSession) {
            leaveTillPopup.ask(view, action)
            return
        }
        applyNavigation(view, action)
    }

    function applyNavigation(view, action) {
        if (!applicationLoader.item || !dsController.isLoggedIn)
            return
        if (!applicationLoader.item.hasOwnProperty("dashboardLoader"))
            return

        if (!showView(applicationLoader.item, view))
            return

        globalModels.currentSideBarMenu = view
        globalModels.queueAction(view, action)
    }

    function showView(appStackLayout, view) {
        switch (view) {
        case "dashboard":
            appStackLayout.currentIndex = 0
            appStackLayout.dashboardLoader.active = true
            return true
        case "teller":
            appStackLayout.currentIndex = 1
            appStackLayout.tellerLoader.active = true
            return true
        case "inventory":
            appStackLayout.currentIndex = 2
            appStackLayout.inventoryLoader.active = true
            return true
        case "staff":
            appStackLayout.currentIndex = 3
            appStackLayout.staffLoader.active = true
            return true
        case "sales":
            appStackLayout.currentIndex = 4
            appStackLayout.salesLoader.active = true
            return true
        case "settings":
            appStackLayout.currentIndex = 5
            appStackLayout.settingsLoader.active = true
            return true
        case "creditors":
            appStackLayout.currentIndex = 7
            appStackLayout.creditorsLoader.active = true
            return true
        }
        return false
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
