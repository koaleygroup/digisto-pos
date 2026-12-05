import QtQuick
import app.digisto.modules

Item {
    // Organization Page Tab Model
    // Holds the tab information for tab switching
    property ListModel orgTabModel: ListModel{}

    property var businessSettings: ({
        vertical: "shop",
        allow_self_signup: false,
        loyalty_enabled: false,
        promotions_enabled: false,
        allow_manual_discount: false
    })

    property var bottomPrimary: []
    property var moreMenus: []

    readonly property var orgSettingsTemplate: {
        'currency': 'usd',
        'screen_timeout_enabled': true,
        'users_can_delete_own_accounts': false,
        'payment_modes': ['cash', 'mpesa', 'card', 'cheque', 'credit']
    }

    // Full payment-method catalog. Checkout shows only allowed IDs from settings.
    readonly property var paymentMethodsCatalog: [
        { uid: "cash", label: qsTr("Cash"), image: "qrc:/assets/imgs/payments/1.jpg", enabledByDefault: true },
        { uid: "mpesa", label: qsTr("M-Pesa"), image: "qrc:/assets/imgs/payments/2.jpg", enabledByDefault: true },
        { uid: "airtel_money", label: qsTr("Airtel Money"), image: "qrc:/assets/imgs/payments/2.jpg", enabledByDefault: false },
        { uid: "card", label: qsTr("Card / PDQ"), image: "qrc:/assets/imgs/payments/4.png", enabledByDefault: true },
        { uid: "cheque", label: qsTr("Cheque"), image: "qrc:/assets/imgs/payments/5.png", enabledByDefault: true },
        { uid: "credit", label: qsTr("On Credit"), image: "qrc:/assets/imgs/payments/3.png", enabledByDefault: true },
        { uid: "bank_transfer", label: qsTr("Bank Transfer"), image: "qrc:/assets/imgs/payments/5.png", enabledByDefault: false },
        { uid: "voucher", label: qsTr("Voucher / Gift Card"), image: "qrc:/assets/imgs/payments/3.png", enabledByDefault: false },
        { uid: "paypal", label: qsTr("PayPal"), image: "qrc:/assets/imgs/payments/4.png", enabledByDefault: false },
        { uid: "other", label: qsTr("Other"), image: "qrc:/assets/imgs/payments/1.jpg", enabledByDefault: false }
    ]

    function paymentMethodById(uid) {
        for (var i = 0; i < paymentMethodsCatalog.length; i++) {
            if (paymentMethodsCatalog[i].uid === uid)
                return paymentMethodsCatalog[i]
        }
        return null
    }

    function allowedPaymentMethods() {
        var allowed = dsController.allowedPaymentModeIds()
        var out = []
        // Keep catalog order, Cash first by design.
        for (var i = 0; i < paymentMethodsCatalog.length; i++) {
            var method = paymentMethodsCatalog[i]
            if (allowed.indexOf(method.uid) >= 0)
                out.push(method)
        }
        if (out.length === 0)
            out.push(paymentMethodById("cash"))
        return out
    }

    // Email Regex Validator
    readonly property RegularExpressionValidator emailRegex: RegularExpressionValidator { // Email Regex
        regularExpression: /^\w+([\.-]?\w+)*@\w+([\.-]?\w+)*(\.\w{2,3})+$/
    }

    property string currentSideBarMenu: "dashboard"
    property ListModel sideMenu: ListModel{}
    property ListModel sideMenuExtras: ListModel{}

    property var rolesModel: [
        {id: 'admin', label: qsTr('Admin')},
        {id: 'cashier', label: qsTr('Cashier')},
        {id: 'manager', label: qsTr('General Manager')},
        {id: 'stock_manager', label: qsTr('Stock Manager')}
    ]

    // Model to hold the top pill data
    property ListModel gridModel: ListModel {
        ListElement {
            period: '7days'
            label: qsTr("Today's sales")
            description: ''
            refValue: 0
            value: 0
            deviationShown: true
            trendIconShown: true
            periodSelectorShown: false
            canAccess: false
            calculateFunc: (n,o) => calculateFunc1(n,o)
        }

        ListElement {
            period: '7days'
            label: qsTr("Expected cash")
            description: qsTr("Cash taken today, plus the opening float")
            refValue: 0
            value: 0
            deviationShown: true
            trendIconShown: true
            periodSelectorShown: false
            canAccess: false
            calculateFunc: (n,o) => calculateFunc1(n,o)
        }

        ListElement {
            period: '7days'
            label: qsTr("Open credit")
            description: qsTr("Outstanding customer credit")
            refValue: 0
            value: 0
            deviationShown: true
            trendIconShown: false
            periodSelectorShown: false
            canAccess: false
            calculateFunc: (n,o) => calculateFunc2(n,o)
        }

        ListElement {
            period: '7days'
            label: qsTr("Needs attention")
            description: qsTr("Products at or under their reorder level")
            value: 0
            refValue: 0
            deviationShown: false
            trendIconShown: false
            periodSelectorShown: false
            canAccess: false
            calculateFunc: (n,o) => calculateFunc1(n,o)
        }
    }

    function calculateFunc1(_new, _old) {
        if(_old===null) return 0

        // Catch when _old is zero
        if(_old === _new && _old === 0) return 0

        // Calculate deviation
        var devt = 0
        if(_old===0)
            devt = _new * 100   // We can't divide by 0
        else
            devt = (_new - _old)/_old * 100

        // Return deviation percentage
        return devt%1 === 0 ? devt : devt.toFixed(1)
    }

    function calculateFunc2(val, tot) {
        if(tot === 0) return val*100
        else return ((val/tot) * 100).toFixed(1)
    }

    function staffRole() {
        var user = dsController.loggedUser || {}
        return (user.role || "").toLowerCase()
    }

    function isManagerRole() {
        var role = staffRole()
        return role === "admin" || role === "manager"
    }

    function appendMenu(model, label, tooltip, iconType) {
        model.append({
            checkable: true,
            label: label,
            tooltip: tooltip,
            isBusy: false,
            iconType: iconType
        })
    }

    function populateSideMenuModel() {
        sideMenu.clear()
        sideMenuExtras.clear()

        var role = staffRole()
        var vertical = (businessSettings && businessSettings.vertical) ? businessSettings.vertical : "shop"
        var manager = isManagerRole()
        var stock = role === "stock_manager"
        var cashier = role === "cashier"
        var showStock = vertical !== "service" && (manager || stock)
        var modes = businessSettings.payment_modes || ["credit"]
        var showPeople = manager && (businessSettings.loyalty_enabled || modes.indexOf("credit") >= 0)

        if (manager) {
            appendMenu(sideMenu, "dashboard", qsTr("Today"), IconType.chalkboard)
            appendMenu(sideMenu, "teller", qsTr("Sell"), IconType.shoppingCartBolt)
        } else if (cashier) {
            appendMenu(sideMenu, "teller", qsTr("Sell"), IconType.shoppingCartBolt)
        }

        if (showStock)
            appendMenu(sideMenu, "inventory", qsTr("Stock"), IconType.database)

        if (manager) {
            appendMenu(sideMenu, "sales", qsTr("Books"), IconType.chartBarPopular)
            appendMenu(sideMenu, "staff", qsTr("Staff"), IconType.users)

            if (showPeople)
                appendMenu(sideMenu, "creditors", qsTr("Clients"), IconType.userDollar)

            appendMenu(sideMenuExtras, "settings", qsTr("Settings"), IconType.settings)
        }

        sideMenuExtras.append({
            checkable: false,
            label: "profile",
            tooltip: qsTr("Profile"),
            isBusy: false,
            iconType: IconType.userScreen
        })

        var primary = []
        var limit = Math.min(3, sideMenu.count)
        for (var i = 0; i < limit; i++)
            primary.push(sideMenu.get(i))
        bottomPrimary = primary

        var more = []
        for (var j = limit; j < sideMenu.count; j++)
            more.push(sideMenu.get(j))
        for (var k = 0; k < sideMenuExtras.count; k++)
            more.push(sideMenuExtras.get(k))
        moreMenus = more
    }

    Connections {
        target: dsController

        // Update model only when user logs in
        function onIsLoggedInChanged() {
            if (dsController.isLoggedIn) {
                gridModel.setProperty(0, 'description', qsTr("Revenue generated in") + ` ${ mainApp.orgCurrency.symbol }`)
                loadBusinessSettings()
            }
        }

        function onOrganizationChanged() {
            if(dsController.organization) {
                gridModel.setProperty(0, 'description', qsTr("Revenue generated in") + ` ${ mainApp.orgCurrency.symbol }`)
            }
        }
    }

    function loadBusinessSettings() {
        if (!dsController.isLoggedIn || !dsController.token)
            return
        businessRequest.token = dsController.token
        businessRequest.clear()
        var res = businessRequest.send()
        if (res.status === 200 && res.data) {
            businessSettings = res.data
            if (res.data.profile && res.data.profile.name)
                dsController.businessProfile = res.data.profile
            populateSideMenuModel()
        }
    }

    Requests {
        id: businessRequest
        baseUrl: dsController.baseUrl
        path: "/fn/business"
        method: "GET"
    }

    Component.onCompleted: {
        populateSideMenuModel()
    }
}
