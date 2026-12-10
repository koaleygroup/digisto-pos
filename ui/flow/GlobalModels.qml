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

    readonly property var paymentKindCatalog: [
        { id: "cash", label: qsTr("Cash"), blurb: qsTr("Notes and coins in the drawer."), icon: IconType.cash, image: "qrc:/assets/imgs/payments/1.jpg" },
        { id: "mobile", label: qsTr("Mobile money"), blurb: qsTr("A phone payment such as M-Pesa."), icon: IconType.deviceMobile, image: "qrc:/assets/imgs/payments/2.jpg" },
        { id: "card", label: qsTr("Card"), blurb: qsTr("A PDQ on this counter, or a separate machine."), icon: IconType.creditCard, image: "qrc:/assets/imgs/payments/4.png" },
        { id: "online", label: qsTr("Online"), blurb: qsTr("Taken through a payment service."), icon: IconType.link, image: "qrc:/assets/imgs/payments/4.png" },
        { id: "cheque", label: qsTr("Cheque"), blurb: qsTr("A bank cheque against the sale."), icon: IconType.receipt, image: "qrc:/assets/imgs/payments/5.png" },
        { id: "credit", label: qsTr("On credit"), blurb: qsTr("The customer pays later."), icon: IconType.clock, image: "qrc:/assets/imgs/payments/3.png" },
        { id: "voucher", label: qsTr("Voucher"), blurb: qsTr("A gift card or voucher code."), icon: IconType.gift, image: "qrc:/assets/imgs/payments/3.png" },
        { id: "other", label: qsTr("Other"), blurb: qsTr("A method you name yourself."), icon: IconType.dots, image: "qrc:/assets/imgs/payments/1.jpg" }
    ]

    function paymentMethodById(uid) {
        for (var i = 0; i < paymentMethodsCatalog.length; i++) {
            if (paymentMethodsCatalog[i].uid === uid)
                return paymentMethodsCatalog[i]
        }
        return null
    }

    function paymentKindById(kind) {
        for (var i = 0; i < paymentKindCatalog.length; i++) {
            if (paymentKindCatalog[i].id === kind)
                return paymentKindCatalog[i]
        }
        return paymentKindCatalog[paymentKindCatalog.length - 1]
    }

    function paymentReferenceHint(method) {
        if (!method)
            return ""
        var kind = method.kind || ""
        var cfg = method.config || {}
        if (kind === "card" && cfg.attachment !== "physical" && cfg.requireTxnId !== false)
            return qsTr("Part of the transaction id")
        if ((kind === "mobile" || kind === "online") && cfg.requireTxnCode)
            return qsTr("Transaction code")
        if (kind === "cheque" && cfg.requireReference !== false)
            return qsTr("Cheque number")
        if (kind === "voucher" && cfg.requireReference !== false)
            return qsTr("Voucher code")
        if (kind === "other" && cfg.requireReference)
            return qsTr("Reference")
        return ""
    }

    function allowedPaymentMethods() {
        var methods = dsController.paymentMethods()
        var out = []
        for (var i = 0; i < methods.length; i++) {
            var method = methods[i]
            if (!method || !method.enabled)
                continue
            var kind = paymentKindById(method.kind)
            var legacy = paymentMethodById(method.id)
            out.push({
                uid: method.id,
                kind: method.kind,
                label: method.name || kind.label,
                image: legacy && legacy.image ? legacy.image : kind.image,
                icon: kind.icon,
                config: method.config || {},
                requireRef: paymentReferenceHint(method) !== "",
                refHint: paymentReferenceHint(method)
            })
        }
        if (out.length === 0) {
            var cash = paymentKindById("cash")
            out.push({
                uid: "cash", kind: "cash", label: cash.label, image: cash.image,
                icon: cash.icon, config: {}, requireRef: false, refHint: ""
            })
        }
        return out
    }

    // Email Regex Validator
    readonly property RegularExpressionValidator emailRegex: RegularExpressionValidator { // Email Regex
        regularExpression: /^\w+([\.-]?\w+)*@\w+([\.-]?\w+)*(\.\w{2,3})+$/
    }

    property string currentSideBarMenu: "dashboard"
    property ListModel sideMenu: ListModel{}
    property ListModel sideMenuExtras: ListModel{}

    // Top-bar destinations and the one-shot action the destination page should run.
    property var viewMenus: []
    property var sectionMenus: []
    property var pendingAction: null
    property int pendingSerial: 0

    property var rolesModel: [
        {id: 'admin', label: qsTr('Admin')},
        {id: 'cashier', label: qsTr('Teller')},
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
        var cashier = role === "cashier"
        var stock = role === "stock_manager"
        var showStock = vertical !== "service" && (manager || stock)
        var modes = businessSettings.payment_modes || ["credit"]
        var showPeople = manager && (businessSettings.loyalty_enabled || modes.indexOf("credit") >= 0)
        var views = []
        var sections = []

        if (cashier || manager)
            pushView(views, "teller", qsTr("Teller"))

        if (manager) {
            appendMenu(sideMenu, "dashboard", qsTr("Today"), IconType.chalkboard)
            pushView(views, "dashboard", qsTr("Today"))
        }

        if (showStock) {
            appendMenu(sideMenu, "inventory", qsTr("Stock"), IconType.database)
            pushView(views, "inventory", qsTr("Stock"))
        }

        if (manager) {
            appendMenu(sideMenu, "sales", qsTr("Books"), IconType.chartBarPopular)
            appendMenu(sideMenu, "staff", qsTr("Staff"), IconType.users)
            pushView(views, "sales", qsTr("Books"))
            pushView(views, "staff", qsTr("Staff"))

            if (showPeople) {
                appendMenu(sideMenu, "creditors", qsTr("Clients"), IconType.userDollar)
                pushView(views, "creditors", qsTr("Clients"))
            }

            appendMenu(sideMenuExtras, "settings", qsTr("Settings"), IconType.settings)
            pushView(views, "settings", qsTr("Settings"))
        }

        if (!cashier && showStock) {
            var stockItems = []
            if (dsPermissionManager.canViewInventory)
                stockItems.push({ id: "catalog", label: qsTr("Inventory") })
            if (dsPermissionManager.canCreateInventory)
                stockItems.push({ id: "new-product", label: qsTr("Add product") })
            if (dsPermissionManager.canCreateInventory && dsPermissionManager.canUpdateInventory)
                stockItems.push({ id: "import-stock", label: qsTr("Import") })
            if (dsPermissionManager.canCreateSupply)
                stockItems.push({ id: "new-supply", label: qsTr("Goods in") })
            var promosOn = businessSettings && businessSettings.promotions_enabled
            if (promosOn && (dsPermissionManager.hasPermission("promotions", "view")
                             || dsPermissionManager.canUpdateInventory))
                stockItems.push({ id: "promotions", label: qsTr("Promotions") })
            if (dsPermissionManager.canViewSupply)
                stockItems.push({ id: "suppliers", label: qsTr("Suppliers") })
            if (dsPermissionManager.canCreateSuppliers)
                stockItems.push({ id: "new-supplier", label: qsTr("New supplier") })
            if (dsPermissionManager.canViewSupply)
                stockItems.push({ id: "supply-history", label: qsTr("Receipts") })
            pushSection(sections, "inventory", qsTr("Stock"), "inventory", stockItems)
        }

        if (manager && dsPermissionManager.canViewSales) {
            pushSection(sections, "sales", qsTr("Books"), "sales", [
                { id: "Today", label: qsTr("Today") },
                { id: "This Week", label: qsTr("This Week") },
                { id: "Last 7 Days", label: qsTr("Last 7 Days") },
                { id: "Last Week", label: qsTr("Last Week") },
                { id: "This Month", label: qsTr("This Month") },
                { id: "This Year", label: qsTr("This Year") },
                { id: "Custom", label: qsTr("Custom") }
            ])
        }

        if (manager && dsPermissionManager.canViewUserAccounts) {
            var staffItems = [
                { id: "all", label: qsTr("All staff") },
                { id: "admin", label: qsTr("Admins") },
                { id: "manager", label: qsTr("Managers") },
                { id: "cashier", label: qsTr("Tellers") },
                { id: "stock_manager", label: qsTr("Stock managers") }
            ]
            if (dsPermissionManager.canCreateUserAccounts)
                staffItems.push({ id: "add", label: qsTr("Add staff") })
            pushSection(sections, "staff", qsTr("Staff"), "staff", staffItems)
        }

        if (showPeople && dsPermissionManager.canViewCreditors) {
            var clientItems = [
                { id: "creditors", label: qsTr("Creditors") },
                { id: "payments", label: qsTr("Credit payments") }
            ]
            if (dsPermissionManager.canCreateCreditors)
                clientItems.push({ id: "new", label: qsTr("New creditor") })
            if (dsPermissionManager.canUpdateCreditors)
                clientItems.push({ id: "repay", label: qsTr("Record repayment") })
            pushSection(sections, "creditors", qsTr("Clients"), "creditors", clientItems)
        }

        var helpItems = []
        if (manager) {
            helpItems.push({
                id: "settings",
                label: qsTr("Settings"),
                kind: "page",
                view: "settings"
            })
        }
        helpItems.push({ id: "help", label: qsTr("Help"), kind: "popup" })
        helpItems.push({ id: "about", label: qsTr("About"), kind: "popup" })
        pushSection(sections, "help", qsTr("Help"), manager ? "settings" : "", helpItems)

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
        viewMenus = views
        sectionMenus = sections
    }

    function queueAction(view, action) {
        if (!view)
            return
        pendingSerial = pendingSerial + 1
        pendingAction = {
            view: view,
            action: action || "",
            serial: pendingSerial
        }
    }

    function pushView(list, id, label) {
        list.push({ id: id, label: label, view: id })
    }

    function pushSection(list, id, label, view, items) {
        if (!items || items.length === 0)
            return
        list.push({ id: id, label: label, view: view, items: items })
    }

    Connections {
        target: dsController

        // Update model only when user logs in
        function onIsLoggedInChanged() {
            if (dsController.isLoggedIn) {
                gridModel.setProperty(0, 'description', qsTr("Revenue generated in") + ` ${ mainApp.orgCurrency.symbol }`)
                populateSideMenuModel()
                loadBusinessSettings()
            } else {
                pendingAction = null
                pendingSerial = 0
                populateSideMenuModel()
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
            mainApp.refreshOrgCurrency()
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
