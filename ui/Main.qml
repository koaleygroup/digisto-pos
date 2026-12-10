import QtQuick
import app.digisto.modules

import "controls"
import "flow"
import "popups"

import "js/main.js" as Djs

Window {
    id: mainApp
    width: 1080
    height: 720
    minimumWidth: 720
    minimumHeight: 480
    visible: true
    title: "Digisto POS"
    color: Theme.bodyColor
    flags: dsController.systemWindowBorder ? Qt.Window : (Qt.Window | Qt.FramelessWindowHint)

    // Hold Current Date/Time
    property var currentDateTime: new Date()

    // Expose the tabler icons font loader
    property alias tablerIconsFontLoader: tablerIconsFontLoader

    // Application Flow
    // property alias appFlow: appFlow
    property alias toast: toast

    // Create UserPermission object: Manage all user permissions centrally
    property UserPermissions dsPermissions: UserPermissions{}

    // Add Global Models to the mainApp
    property GlobalModels globalModels: GlobalModels{}

    FontLoader {
        id: tablerIconsFontLoader
        source: "qrc:/assets/fonts/tabler-icons.ttf"
    }

    ApplicationFlow {
        id: appFlow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.top: parent.top
        anchors.topMargin: guestBar.visible ? guestBar.height : 0
    }

    // Sign-in has no top bar, so the frameless window still has a drag strip and buttons.
    Rectangle {
        id: guestBar
        visible: !dsController.systemWindowBorder && !dsController.isLoggedIn
        width: parent.width
        height: visible ? 40 : 0
        z: 20
        color: Theme.bodyColor

        MouseArea {
            anchors.fill: parent
            onPressed: mainApp.beginWindowMove()
            onDoubleClicked: mainApp.toggleMaximized()
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.baseAlt1Color
            anchors.bottom: parent.bottom
        }
    }

    DsWindowEdges {
        z: 30
    }

    DsWindowButtons {
        visible: !dsController.systemWindowBorder
        anchors.top: parent.top
        anchors.right: parent.right
        height: guestBar.visible ? guestBar.height : (Theme.lgBtnHeight + Theme.xsSpacing)
        z: 40
    }

    DsToast { id: toast }

    DsConfirmPasswordPopup {
        id: confirmPasswordPopup
    }

    DsUpdateAvailablePopup {
        id: updateAvailablePopup
    }

    function openUpdateAvailablePopup() {
        updateAvailablePopup.open()
    }

    function confirmSettingsChange(module, action, area, onOk, onCancel) {
        confirmPasswordPopup.ask(module, action, area, onOk, onCancel)
    }

    property var orgCurrency: ({})

    function withOpacity(color, opacity) {
        return Utils.withOpacity(color, opacity)
    }

    function beginWindowMove() {
        if (!dsController.systemWindowBorder)
            startSystemMove()
    }

    function beginWindowResize(edges) {
        if (!dsController.systemWindowBorder && visibility !== Window.Maximized)
            startSystemResize(edges)
    }

    function toggleMaximized() {
        if (visibility === Window.Maximized)
            showNormal()
        else
            showMaximized()
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: currentDateTime = new Date()
    }

    function hasOrgPermissions(access) {
        return dsPermissionManager.hasPermission("organization", "write")
    }

    // Show the toast widget
    function showPermissionDeniedWarning(toastWidget=null) {
        if(toastWidget) toastWidget.warning(qsTr("Access denied!"))
        else toast.warning(qsTr("Access denied!"))
    }

    // Convert response object to error string
    function toErrorString(resObj) {
        return Utils.error(resObj)
    }

    // ------------------------------------------------------------------------------ //
    // Connection for dsController signals
    // ------------------------------------------------------------------------------ //

    // Lets monitor the token changes,
    // TODO remove this before production
    Connections {
        target: dsController

        // Signal handler for window size state change saved in the
        // application settings.
        function onStartWindowMaximizedChanged() {
            if(dsController.startWindowMaximized) {
                mainApp.showMaximized();    // Maximize the window
            } else {
                mainApp.showNormal();       // Show the default size window (1080x720px)
            }
        }

        function onSystemWindowBorderChanged() {
            var mode = mainApp.visibility
            Qt.callLater(function() {
                if (mode === Window.Maximized)
                    mainApp.showMaximized()
                else if (mode === Window.FullScreen)
                    mainApp.showFullScreen()
                else
                    mainApp.showNormal()
            })
        }

        function onOrganizationChanged() {
            if(!dsController.organization) {
                orgCurrency = {}
                return
            }

            refreshOrgCurrency()
        }
    }

    function resolveCurrencyCode() {
        var business = globalModels.businessSettings && globalModels.businessSettings.currency
        if (business && String(business).trim() !== "")
            return String(business)
        var settings = dsController.organization && dsController.organization.settings
        if (settings && settings.currency)
            return String(settings.currency)
        return dsController.suggestedCurrencyCode() || "USD"
    }

    function refreshOrgCurrency() {
        var code = resolveCurrencyCode()
        var obj = StaticModels.findCurrencyFromModel(code, "cc", function(left, right) {
            return String(left).toLowerCase() === String(right).toLowerCase()
        })
        orgCurrency = obj || { cc: code, symbol: code, name: code }
    }

    function rememberCurrency(code) {
        refreshOrgCurrency()
        if (!dsController.organization || !code)
            return
        var settings = Object.assign({}, dsController.organization.settings || {})
        if (String(settings.currency || "").toLowerCase() === String(code).toLowerCase())
            return
        settings.currency = String(code).toLowerCase()
        var org = Object.assign({}, dsController.organization)
        org.settings = settings
        dsController.organization = org
    }

    // ------------------------------------------------------------------------------ //
    // onCompleted signal handler
    // ------------------------------------------------------------------------------ //

    Component.onCompleted: {
        applyDevices()
        if (dsController.checkUpdatesOnBoot)
            bootUpdateCheckTimer.start()
    }

    Timer {
        id: bootUpdateCheckTimer
        interval: 2500
        repeat: false
        onTriggered: appUpdater.checkForUpdates(dsController.includeBetaUpdates, true)
    }

    Connections {
        target: appUpdater

        function onCheckFinished(updateAvailable, silent) {
            if (updateAvailable) {
                openUpdateAvailablePopup()
                return
            }
            if (!silent && appUpdater.statusMessage)
                toast.info(appUpdater.statusMessage)
        }

        function onDownloadFinished(ok, pathOrError) {
            if (updateAvailablePopup.visible)
                return
            if (ok) {
                toast.success(qsTr("Update saved to Downloads"))
                dsController.openContainingFolder(pathOrError)
            } else if (pathOrError) {
                toast.error(pathOrError)
            }
        }
    }

    function applyDevices() {
        var devices = dsController.deviceSettings()
        receiptPrinter.receiptsEnabled = devices.printerEnabled !== false
        receiptPrinter.printerName = devices.printerName || ""
    }
}
