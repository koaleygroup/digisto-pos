import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../views"

StackLayout {
    id: root

    property alias dashboardLoader: dashboardloader
    property alias tellerLoader: tellerloader
    property alias inventoryLoader: inventoryloader
    property alias salesLoader: salesloader
    property alias staffLoader: staffloader
    property alias settingsLoader: settingsloader
    property alias notificationLoader: notificationloader
    property alias creditorsLoader: creditorsloader

    // DashboardPage
    DsFlowLoader {
        id: dashboardloader
        active: false
        asynchronous: true
        sourceComponent: Component {
            id: dashboardComponent

            DashboardPage {
                id: dashboardPage
            }
        }
    } // DashboardPage Loader

    // TellerPage Loader
    DsFlowLoader {
        id: tellerloader
        active: false // root.currentIndex===1
        asynchronous: true
        sourceComponent: Component {
            id: tellerComponent

            TellerPage {
                id: tellerPage
            }
        }
    } // Teller Component [Checkout]

    // InventoryPage Loader
    DsFlowLoader {
        id: inventoryloader
        active: false // root.currentIndex===2
        asynchronous: true
        sourceComponent: Component {
            id: inventoryComponent

            InventoryPage {
                id: inventoryPage
            }
        }
    } // Inventory Component

    DsFlowLoader {
        id: staffloader
        active: false
        asynchronous: true
        sourceComponent: Component {
            id: staffComponent

            StaffPage {
                id: staffPage
            }
        }
    }

    // SalesPage Loader
    DsFlowLoader {
        id: salesloader
        active: false // root.currentIndex===4
        asynchronous: true
        sourceComponent: Component {
            id: salesComponent

            SalesPage {
                id: salesPage
            }
        }
    } // Sales Component

    // SettingsPage Loader
    DsFlowLoader {
        id: settingsloader
        active: false // root.currentIndex===5
        asynchronous: true
        sourceComponent: Component {
            id: settingsComponent

            SettingsPage {
                id: settingsPage
            }
        }
    } // Settings Component

    // NotificationPage Loader
    DsFlowLoader {
        id: notificationloader
        active: false // root.currentIndex===6
        asynchronous: true
        sourceComponent: Component {
            id: notificationComponent

            NotificationPage {
                id: notificationPage
            }
        }
    } // Notification Component

    // CreditorsPage Loader
    DsFlowLoader {
        id: creditorsloader
        active: false // root.currentIndex===7
        asynchronous: true
        sourceComponent: Component {
            id: creditorsComponent

            CreditorsPage {
                id: creditorsPage
            }
        }
    } // Creditors Component

    Component {
        id: loadingIndicator

        BusyIndicator {
            width: 100
            height: 100
            running: true
        }
    }
}
