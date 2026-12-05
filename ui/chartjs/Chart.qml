/*!
 * Elypson's Chart.qml adaptor to Chart.js
 * (c) 2020 ChartJs2QML contributors (starting with Elypson, Michael A. Voelkel, https://github.com/Elypson)
 * Released under the MIT License
 *
 * [FORK] https://github.com/allankoechke/ChartJs2QML/tree/master
 */

import QtQuick 2.13
import "Chart.js" as Chart

Canvas {
    id: root

    property var        jsChart: undefined
    property string     chartType
    property var        chartData
    property var        chartOptions
    property double     chartAnimationProgress: 0.1
    property int        animationEasingType: Easing.InOutExpo
    property double     animationDuration: 500
    property var        memorizedContext
    property var        memorizedData
    property var        memorizedOptions
    property alias      animationRunning: chartAnimator.running

    signal animationFinished()

    function hasUsableChartData() {
        return chartData && chartData.datasets && chartData.datasets.length > 0
    }

    function animateToNewData()
    {
        if (!jsChart || !hasUsableChartData())
            return

        chartAnimationProgress = 0.1;
        jsChart.update();
        chartAnimator.restart();
    }

    // During layout collapse (e.g. mobile width) the canvas context is reset and
    // Chart.js resize/draw against a dead instance. Debounce and rebuild via paint.
    function scheduleRebuild() {
        rebuildTimer.restart()
    }

    Timer {
        id: rebuildTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.width <= 0 || root.height <= 0)
                return
            memorizedContext = null
            root.requestPaint()
        }
    }

    MouseArea {
        id: event
        anchors.fill: root
        hoverEnabled: true
        enabled: true
        property var handler: undefined

        property QtObject mouseEvent: QtObject {
            property int left: 0
            property int top: 0
            property int x: 0
            property int y: 0
            property int clientX: 0
            property int clientY: 0
            property string type: ""
            property var target
        }

        function submitEvent(mouse, type) {
            mouseEvent.type = type
            mouseEvent.clientX = mouse ? mouse.x : 0;
            mouseEvent.clientY = mouse ? mouse.y : 0;
            mouseEvent.x = mouse ? mouse.x : 0;
            mouseEvent.y = mouse ? mouse.y : 0;
            mouseEvent.left = 0;
            mouseEvent.top = 0;
            mouseEvent.target = root;

            if(handler) {
                handler(mouseEvent);
            }

            root.requestPaint();
        }

        onClicked: {
            submitEvent(mouse, "click");
        }
        onPositionChanged: {
            submitEvent(mouse, "mousemove");
        }
        onExited: {
            submitEvent(undefined, "mouseout");
        }
        onEntered: {
            submitEvent(undefined, "mouseenter");
        }
        onPressed: {
            submitEvent(mouse, "mousedown");
        }
        onReleased: {
            submitEvent(mouse, "mouseup");
        }
    }

    PropertyAnimation {
        id: chartAnimator
        target: root
        property: "chartAnimationProgress"
        alwaysRunToEnd: true
        to: 1
        duration: root.animationDuration
        easing.type: root.animationEasingType
        onFinished: {
            root.animationFinished();
        }
    }

    onChartAnimationProgressChanged: {
        root.requestPaint();
    }

    onPaint: {
        // Skip while layout collapses the canvas (mobile ↔ desktop transitions).
        if (root.width <= 0 || root.height <= 0)
            return

        var ctx = root.getContext('2d')
        if (!ctx || !hasUsableChartData())
            return

        // Precedence fix: only rebuild when we have a real context AND something changed.
        var needsRebuild = (memorizedContext !== ctx)
                || (memorizedData !== root.chartData)
                || (memorizedOptions !== root.chartOptions)

        if (needsRebuild) {
            jsChart = new Chart.build(ctx, {
                                          type: root.chartType,
                                          data: root.chartData,
                                          options: root.chartOptions
                                      });

            memorizedData = root.chartData
            memorizedContext = ctx
            memorizedOptions = root.chartOptions

            if (root.jsChart && root.jsChart.bindEvents) {
                root.jsChart.bindEvents(function(newHandler) { event.handler = newHandler; });
            }

            chartAnimator.start();
        }

        if (jsChart && jsChart.config && jsChart.config.data)
            jsChart.draw(chartAnimationProgress);
    }

    onWidthChanged: scheduleRebuild()
    onHeightChanged: scheduleRebuild()
}
