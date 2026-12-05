import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../controls"
import "../js/dashboard.js" as Djs

DsPage {
    id: root
    title: qsTr("Dashboard Page")
    headerShown: false

    // Greeting object; { text: '', icon: ''}
    property var greeting: Djs.getGreeting(mainApp.currentDateTime, IconType)

    // Model to hold last 10 sales data
    property ListModel salesModel: ListModel {}
    property bool dayOpen: false
    property string shiftLabel: qsTr("No shift is open")

    // Responsive breakpoints for the content column width.
    readonly property bool isNarrow: width < 720
    readonly property bool isCompact: width < 520
    readonly property int pillColumns: isCompact ? 1 : (isNarrow ? 2 : 4)

    // Flag set if there is a running request
    property bool dashboardRequestRunning: fetchSalesTotalsRequest.running ||
                                           fetchCompletedSalesRequest.running ||
                                           fetchStockStatusRequest.running ||
                                           fetchLowStockStatsRequest.running ||
                                           chartCard.fetchSalesDataBusy

    DsSettingsStackPage {
        id: dashScroll
        spacing: Theme.baseSpacing
        anchors.fill: parent
        anchors.topMargin: Theme.smSpacing
        anchors.bottomMargin: Theme.xlSpacing
        columnHorizontalMargin: root.isNarrow ? Theme.smSpacing : Theme.xlSpacing

        // Greeting, quick action
        GridLayout {
            width: parent.width
            columns: root.isCompact ? 1 : 2
            rowSpacing: Theme.xsSpacing
            columnSpacing: Theme.baseSpacing

            Column {
                spacing: Theme.xsSpacing/2
                Layout.fillWidth: true
                Layout.columnSpan: root.isCompact ? 1 : 1

                DsLabel {
                    fontSize: Theme.h1
                    color: Theme.txtHintColor
                    text: qsTr("Today")
                }

                Row {
                    spacing: Theme.btnRadius
                    width: parent.width

                    DsIcon {
                        iconSize: Theme.baseFontSize
                        iconType: greeting.icon
                        iconColor: Theme.txtHintColor
                        anchors.bottom: parent.bottom
                    }

                    DsLabel {
                        color: Theme.txtPrimaryColor
                        fontSize: Theme.baseFontSize
                        text: getGreetings(greeting.text, dsController.loggedUser)
                        anchors.verticalCenter: parent.verticalCenter
                        elide: DsLabel.ElideRight
                        width: Math.max(0, parent.width - Theme.baseFontSize - parent.spacing)

                        // Create greeting string
                        function getGreetings() {
                            if(!dsController.isLoggedIn || !(dsController.loggedUser && dsController.loggedUser.name))
                                return `${greeting.text}`
                            return `${greeting.text}, ${dsController.loggedUser.name.split(' ')[0]}`
                        }
                    }
                }
            }

            Row {
                spacing: Theme.xsSpacing
                Layout.alignment: root.isCompact ? Qt.AlignLeft : Qt.AlignRight | Qt.AlignBottom

                Column {
                    spacing: Theme.btnRadius

                    DsLabel {
                        color: Theme.txtHintColor
                        fontSize: Theme.baseFontSize
                        text: Qt.formatDateTime(mainApp.currentDateTime, 'hh:mm AP')
                        anchors.right: root.isCompact ? undefined : parent.right
                    }

                    DsLabel {
                        color: Theme.txtPrimaryColor
                        fontSize: Theme.baseFontSize
                        text: Qt.formatDateTime(mainApp.currentDateTime, root.isCompact ? 'dd MMM yyyy' : 'ddd dd MMM, yyyy')
                        anchors.right: root.isCompact ? undefined : parent.right
                    }
                }

                // Reload button
                DsIconButton {
                    busy: root.dashboardRequestRunning
                    iconType: IconType.refresh
                    height: Theme.btnHeight
                    width: height
                    radius: height/2
                    bgColor: Theme.shadowColor
                    iconColor: Theme.txtPrimaryColor
                    bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                    bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                    toolTip: qsTr("Reload dashboard data")
                    toolTipSide: DsToolTip.Side.Bottom

                    onClicked: fetchDashboardData()
                }
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theme.xsSpacing

            DsLabel {
                text: root.shiftLabel
                color: Theme.txtPrimaryColor
                fontSize: Theme.baseFontSize
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            DsInputWithLabel {
                id: floatInput
                visible: !root.dayOpen
                Layout.preferredWidth: 180
                label: qsTr("Opening float")
                input.text: "0"
            }

            DsButton {
                visible: !root.dayOpen
                text: qsTr("Open shift")
                onClicked: root.openShift()
            }
        }

        Rectangle {
            id: announcementBar
            visible: announcementBarShown
            color: Theme.warningAltColor
            height: announcementBarShown ? Math.max(Theme.lgBtnHeight, announceBody.height + Theme.xsSpacing*2) : 0
            width: parent.width
            radius: Theme.btnRadius

            property string message: "Some funky message"
            property string buttonText: qsTr("Check it out!")

            // Visibility flags
            property bool announcementBarShown: false
            property bool actionButtonShown: true
            property bool closeButtonShown: true

            signal closeClicked()
            signal actionClicked()

            GridLayout {
                id: announceBody
                columns: root.isCompact ? 1 : 3
                rowSpacing: Theme.xsSpacing
                columnSpacing: Theme.xsSpacing
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Theme.xsSpacing
                anchors.rightMargin: Theme.xsSpacing
                anchors.verticalCenter: parent.verticalCenter

                DsLabel {
                    text: announcementBar.message
                    color: Theme.primaryColor
                    fontSize: Theme.baseFontSize
                    wrapMode: DsLabel.WordWrap
                    Layout.fillWidth: true
                    Layout.columnSpan: root.isCompact ? 1 : 1
                    Layout.alignment: Qt.AlignVCenter
                }

                RowLayout {
                    Layout.fillWidth: root.isCompact
                    Layout.alignment: root.isCompact ? Qt.AlignLeft : Qt.AlignVCenter
                    spacing: Theme.xsSpacing

                    DsButton {
                        text: announcementBar.buttonText
                        endIcon: IconType.arrowUpRight
                        bgColor: Theme.warningColor
                        textColor: Theme.baseColor
                        visible: announcementBar.actionButtonShown
                        Layout.fillWidth: root.isCompact

                        onClicked: announcementBar.actionClicked()
                    }

                    DsIconButton {
                        iconType: IconType.x
                        radius: height/2
                        width: Theme.btnHeight
                        height: Theme.btnHeight
                        textColor: Theme.dangerColor
                        bgColor: "transparent"
                        bgHover: withOpacity(Theme.dangerAltColor, 0.8)
                        bgDown: withOpacity(Theme.dangerAltColor, 0.8)
                        visible: announcementBar.closeButtonShown

                        onClicked: announcementBar.closeClicked()
                    }
                }
            }
        }

        // Metric pills — wrap into 1/2/4 columns instead of a cropped horizontal strip.
        GridLayout {
            id: pillsGrid
            width: parent.width
            columns: root.pillColumns
            rowSpacing: Theme.smSpacing
            columnSpacing: Theme.smSpacing

            Repeater {
                model: globalModels.gridModel
                delegate: DsDashboardPillValue {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    label: model.label
                    value: model.value
                    ref_value: model.refValue
                    deviationShown: model.deviationShown
                    description: model.description
                    trendIconShown: model.trendIconShown
                    periodSelectorShown: model.periodSelectorShown
                    deviation: model.calculateFunc(model.value, model.refValue)

                    onCurrentIndexChanged: function (cindex, lbl) {
                        globalModels.gridModel.setProperty(index, 'period', lbl )
                        fetchDataForPillIndex(index)
                    }
                }
            }
        }

        // Chart + quick links: ~3:1 on desktop, stacked on narrow.
        GridLayout {
            width: parent.width
            columns: root.isNarrow ? 1 : 2
            rowSpacing: Theme.baseSpacing
            columnSpacing: Theme.baseSpacing

            DsChartCard {
                id: chartCard
                Layout.fillWidth: true
                Layout.preferredWidth: root.isNarrow ? -1 : parent.width * 0.72
                Layout.preferredHeight: root.isNarrow ? 280 : 400
                Layout.minimumHeight: 220
            }

            DsDashboardQuickLinks {
                Layout.fillWidth: root.isNarrow
                Layout.preferredWidth: root.isNarrow ? -1 : Math.min(280, parent.width * 0.26)
                Layout.maximumWidth: root.isNarrow ? -1 : 320
                Layout.preferredHeight: root.isNarrow ? implicitHeight : 400
                Layout.minimumHeight: root.isNarrow ? 0 : 220
                onCloseDayClicked: root.closeDay()
                onPriceListClicked: root.printPriceList()
                onReprintClicked: {
                    if (!receiptPrinter.reprintLast())
                        toast.info(qsTr("Print a slip first, then it can be reprinted."))
                }
            }
        }

        Rectangle {
            radius: Theme.btnRadius
            color: Theme.baseColor
            border.width: 1
            border.color: Theme.shadowColor
            width: parent.width
            height: salesFlick.height + Theme.smSpacing
            clip: true

            Flickable {
                id: salesFlick
                width: parent.width
                height: recentSalesCol.height
                contentWidth: Math.max(width, root.isNarrow ? 560 : width)
                contentHeight: recentSalesCol.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: root.isNarrow && contentWidth > width
                                    ? Flickable.HorizontalFlick
                                    : Flickable.AutoFlickIfNeeded

                Column {
                    id: recentSalesCol
                    width: Math.max(salesFlick.width, root.isNarrow ? 560 : salesFlick.width)
                    x: 0

                    property var flexValues: [3, 1, 2, 2]
                    property var colWidths: [0,0,0,0]

                    onWidthChanged: {
                        var ts = 0
                        flexValues.forEach(v => ts+=v )
                        for(var i=0; i<flexValues.length; i++) {
                            var tw = width - (Theme.btnRadius*(flexValues.length-1))
                            var mult = (flexValues[i] / ts)
                            colWidths[i] = tw * mult
                        }
                        colWidths = colWidths
                    }

                // Header labela and sync button
                RowLayout {
                    spacing: Theme.smSpacing
                    width: parent.width - 2*Theme.xsSpacing
                    anchors.horizontalCenter: parent.horizontalCenter

                    DsLabel {
                        text: qsTr("Last 10 Sales")
                        fontSize: Theme.xlFontSize
                        color: Theme.txtHintColor
                        isBold: true
                        elide: DsLabel.ElideRight
                        bottomPadding: Theme.xsSpacing
                        topPadding: Theme.xsSpacing
                        leftPadding: Theme.xsSpacing/2
                        rightPadding: Theme.xsSpacing/2

                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                    }

                    DsLabel {
                        id: syncdateLabel
                        color: Theme.txtHintColor
                        fontSize: Theme.smFontSize
                        text: `Last Sync: ${formatDate}`
                        Layout.alignment: Qt.AlignVCenter

                        property var syncDate: null
                        property string formatDate: syncDate===null ? '--' : Qt.formatDateTime(syncDate, 'hh:mm:ss AP')

                        Connections {
                            target: fetchLast10SalesDataRequest

                            function onRunningChanged() {
                                if(!fetchLast10SalesDataRequest.running) {
                                    syncdateLabel.syncDate = new Date()
                                }
                            }
                        }
                    }

                    // Reload button
                    DsIconButton {
                        busy: fetchLast10SalesDataRequest.running
                        iconType: IconType.refresh
                        height: Theme.btnHeight
                        width: height
                        radius: height/2
                        bgColor: Theme.shadowColor
                        iconColor: Theme.txtPrimaryColor
                        bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                        bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                        toolTip: qsTr("Reload sales")
                        toolTipSide: DsToolTip.Side.Bottom
                        Layout.alignment: Qt.AlignVCenter

                        onClicked: Djs.fetchDashboardLast10Sales(fetchLast10SalesDataRequest, root.salesModel)
                    }
                }

                // Table header
                Rectangle {
                    height: Theme.btnHeight
                    color: Theme.shadowColor
                    width: parent.width

                    // Table Header
                    RowLayout {
                        spacing: Theme.btnRadius
                        anchors.fill: parent
                        anchors.leftMargin: Theme.xsSpacing
                        anchors.rightMargin: Theme.xsSpacing
                        anchors.horizontalCenter: parent.horizontalCenter

                        DsLabel {
                            text: qsTr('Day & Time')
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            verticalAlignment: DsLabel.AlignVCenter
                            horizontalAlignment: DsLabel.AlignLeft
                            leftPadding: Theme.xsSpacing/2
                            rightPadding: Theme.xsSpacing/2
                            Layout.fillHeight: true
                            Layout.preferredWidth: recentSalesCol.colWidths[0]
                        }

                        DsLabel {
                            text: qsTr('Amount')
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            verticalAlignment: DsLabel.AlignVCenter
                            horizontalAlignment: DsLabel.AlignLeft
                            leftPadding: Theme.xsSpacing/2
                            rightPadding: Theme.xsSpacing/2
                            Layout.fillHeight: true
                            Layout.preferredWidth: recentSalesCol.colWidths[1]
                        }

                        DsLabel {
                            text: qsTr('Teller')
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            verticalAlignment: DsLabel.AlignVCenter
                            horizontalAlignment: DsLabel.AlignLeft
                            leftPadding: Theme.xsSpacing/2
                            rightPadding: Theme.xsSpacing/2
                            Layout.fillHeight: true
                            Layout.preferredWidth: recentSalesCol.colWidths[2]
                        }

                        DsLabel {
                            text: qsTr("Payments")
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            verticalAlignment: DsLabel.AlignVCenter
                            horizontalAlignment: DsLabel.AlignLeft
                            leftPadding: Theme.xsSpacing/2
                            rightPadding: Theme.xsSpacing/2
                            Layout.fillHeight: true
                            Layout.preferredWidth: recentSalesCol.colWidths[3]
                        }
                    }

                }

                DsBusyOrEmptyOrAccessDeniedTableItem {
                    width: parent.width

                    itemShown: root.salesModel.count === 0 ||
                               !dsPermissionManager.canViewSales
                    busy: fetchLast10SalesDataRequest.running
                    accessAllowed: dsPermissionManager.canViewSales
                }

                Repeater {
                    id: rp
                    width: parent.width
                    model: salesModel
                    visible: root.salesModel.count > 0 &&   // Show for view sales personnel
                             dsPermissionManager.canViewSales
                    delegate: Rectangle {
                        color: hovered ? withOpacity(Theme.baseAlt1Color, 0.8) : Theme.baseColor
                        height: Theme.btnHeight
                        width: recentSalesCol.width

                        property bool hovered: false

                        // Bottom margin line
                        Rectangle {
                            height: 1
                            width: parent.width
                            color: Theme.shadowColor
                            anchors.bottom: parent.bottom
                        }

                        // Top margin line
                        Rectangle {
                            height: 1
                            width: parent.width
                            visible: index === 0
                            color: Theme.shadowColor
                            anchors.top: parent.top
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: parent.hovered=true
                            onExited: parent.hovered=false
                        }

                        RowLayout {
                            spacing: Theme.btnRadius
                            anchors.fill: parent
                            anchors.leftMargin: Theme.xsSpacing
                            anchors.rightMargin: Theme.xsSpacing
                            anchors.horizontalCenter: parent.horizontalCenter

                            DsLabel {
                                text: model.date
                                fontSize: Theme.baseFontSize
                                color: Theme.txtPrimaryColor
                                verticalAlignment: DsLabel.AlignVCenter
                                horizontalAlignment: DsLabel.AlignLeft
                                leftPadding: Theme.xsSpacing/2
                                rightPadding: Theme.xsSpacing/2
                                Layout.fillHeight: true
                                Layout.preferredWidth: recentSalesCol.colWidths[0]
                            }

                            DsLabel {
                                text: `${orgCurrency.symbol} ${Utils.commafy(model.totals)}`
                                fontSize: Theme.baseFontSize
                                color: Theme.txtPrimaryColor
                                verticalAlignment: DsLabel.AlignVCenter
                                horizontalAlignment: DsLabel.AlignLeft
                                leftPadding: Theme.xsSpacing/2
                                rightPadding: Theme.xsSpacing/2
                                Layout.fillHeight: true
                                Layout.preferredWidth: recentSalesCol.colWidths[1]
                            }

                            Item {
                                clip: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: recentSalesCol.colWidths[2]

                                DsLabel {
                                    text: getTeller(model)
                                    fontSize: Theme.smFontSize
                                    color: Theme.txtPrimaryColor
                                    verticalAlignment: DsLabel.AlignVCenter
                                    horizontalAlignment: DsLabel.AlignLeft
                                    leftPadding: Theme.xsSpacing/2
                                    rightPadding: Theme.xsSpacing/2
                                    bottomPadding: 4
                                    anchors.verticalCenter: parent.verticalCenter

                                    background: Rectangle {
                                        color: model.teller==='' ? 'transparent' : Theme.baseAlt1Color
                                        radius: height/2
                                    }

                                    function getTeller(model) {
                                        if (!model || model.teller==='')
                                            return qsTr("<deleted user>")

                                        return model.teller
                                    }
                                }
                            }
                            Item {
                                id: paymenttablepills
                                clip: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: recentSalesCol.colWidths[3]

                                property var paymentPillsModel: model.payments.split(',')

                                Item {
                                    clip: true
                                    height: parent.height
                                    width: parent.width - Theme.xsSpacing
                                    anchors.centerIn: parent

                                    Row {
                                        clip: true
                                        spacing: Theme.btnRadius
                                        width: parent.width
                                        anchors.verticalCenter: parent.verticalCenter

                                        Repeater {
                                            model: paymenttablepills.paymentPillsModel

                                            DsLabel {
                                                text: modelData.trim()
                                                fontSize: Theme.smFontSize
                                                color: Theme.txtPrimaryColor
                                                verticalAlignment: DsLabel.AlignVCenter
                                                horizontalAlignment: DsLabel.AlignLeft
                                                leftPadding: implicitHeight/2
                                                rightPadding: implicitHeight/2
                                                topPadding: 2
                                                bottomPadding: 2
                                                anchors.verticalCenter: parent.verticalCenter

                                                background: Rectangle {
                                                    color: model.teller==='' ? 'transparent' : Theme.infoAltColor
                                                    radius: height/2
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                } // recentSalesCol
            } // salesFlick
        } // recent sales card
    } // dashScroll

    // --------------------------------------- //
    // REQUEST Objects                         //
    // --------------------------------------- //
    Requests {
        id: fetchSalesTotalsRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: fetchCompletedSalesRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: fetchStockStatusRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: fetchLowStockStatsRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    Requests {
        id: fetchLast10SalesDataRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/api/collections/sales/records"
    }

    Requests {
        id: summaryRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/dashboard/summary"
        method: "GET"
    }

    Requests {
        id: closeDayRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/close-day"
        method: "POST"
    }

    function fetchSummary() {
        summaryRequest.clear()
        var res = summaryRequest.send()
        if (res.status !== 200 || !res.data)
            return
        globalModels.gridModel.setProperty(0, "value", res.data.today_sales || 0)
        globalModels.gridModel.setProperty(0, "refValue", res.data.yesterday_sales || 0)
        globalModels.gridModel.setProperty(1, "value", res.data.expected_cash || 0)
        globalModels.gridModel.setProperty(1, "deviationShown", false)
        globalModels.gridModel.setProperty(2, "value", res.data.open_credit || 0)
        globalModels.gridModel.setProperty(2, "deviationShown", false)
        globalModels.gridModel.setProperty(3, "value", res.data.low_stock || 0)
        globalModels.gridModel.setProperty(3, "description",
            (res.data.day_open ? qsTr("Day is still open. ") : qsTr("Day is closed. "))
            + qsTr("Products at or under their reorder level"))
        root.dayOpen = !!res.data.day_open
        root.shiftLabel = root.dayOpen
                ? qsTr("Shift open since %1 · float %2").arg(res.data.opened_at || "").arg(res.data.opening_float || 0)
                : qsTr("No shift is open. Enter the drawer float, then open the shift.")
    }

    function openShift() {
        shiftOpenRequest.clear()
        shiftOpenRequest.body = { opening_float: Number(floatInput.input.text || 0) }
        var res = shiftOpenRequest.send()
        if (res.status !== 200) {
            toast.error(Utils.error(res))
            return
        }
        toast.success(qsTr("Shift opened"))
        fetchSummary()
    }

    function printPriceList() {
        priceListRequest.clear()
        var res = priceListRequest.send()
        if (res.status !== 200 || !res.data) {
            toast.error(Utils.error(res))
            return
        }
        var path = receiptPrinter.savePriceListPdf(res.data.items || [], dsController.resolvedBusinessProfile())
        if (path)
            toast.success(qsTr("Price list saved to ") + path)
        else
            toast.error(qsTr("Could not write the price list"))
    }

    Requests {
        id: shiftOpenRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/shift-open"
        method: "POST"
    }

    Requests {
        id: priceListRequest
        token: dsController.token
        baseUrl: dsController.baseUrl
        path: "/fn/price-list"
        method: "GET"
    }

    function closeDay() {
        closeDayRequest.clear()
        closeDayRequest.body = { counted_cash: globalModels.gridModel.get(1).value || 0 }
        var res = closeDayRequest.send()
        if (res.status === 200) {
            toast.success(qsTr("Day closed"))
            fetchSummary()
        } else {
            toast.error(Utils.error(res))
        }
    }

    // ------------------------------------------------------- //

    function fetchDataForPillIndex(index) {
        fetchSummary()
    }

    // Fetch all dashboard data
    function fetchDashboardData() {
        if(dsPermissionManager.canViewSales || dsPermissionManager.isAdmin) {
            fetchSummary()
            Djs.fetchDashboardLast10Sales(fetchLast10SalesDataRequest,      root.salesModel)
            chartCard.onDurationChanged()
        }
    }

    Timer {
        id: fetchDataTimer
        interval: 2000
        repeat: false
        onTriggered: fetchDashboardData()
    }

    // ------------------------------------------ //
    // On Completed, Do ...                       //
    // ------------------------------------------ //
    Component.onCompleted: {
        fetchDataTimer.restart()    // Restart the timer
    }
}
