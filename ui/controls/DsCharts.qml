import QtQuick
import app.digisto.modules

import "../chartjs"

Item {
    id: root

    function randomScalingFactor() {
        return Math.random().toFixed(1);
    }

    property bool chartTitleShown: true
    property string chartTitle: qsTr("Sales Data")

    // Chart x/y-axis legend
    property var xAxisLabels
    property var yAxisData

    // Stable chart payload — avoid rebinding a new object on every Theme/layout tick,
    // which used to leave Chart.js holding a detached/undefined data reference.
    property var chartDataStore: ({
        labels: ['-','-','-','-','-','-','-','-'],
        datasets: [
            {
                label: 'Sales Data',
                backgroundColor: Theme.warningAltColor,
                stack: 'Stack 0',
                data: [0,0,0,0,0,0,0,0]
            }
        ]
    })

    onXAxisLabelsChanged: {
        if (!xAxisLabels || !chartDataStore || !chartDataStore.datasets)
            return
        chartDataStore.labels = xAxisLabels
        canvasBars.requestPaint()
    }

    onYAxisDataChanged: {
        if (!yAxisData || !chartDataStore || !chartDataStore.datasets || !chartDataStore.datasets[0])
            return
        chartDataStore.datasets[0].data = yAxisData
        canvasBars.requestPaint()
    }

    property alias chart: canvasBars

    Chart {
        id: canvasBars
        chartType: "bar"
        animationEasingType: Easing.Linear
        animationDuration: 200
        anchors.fill: parent
        chartData: root.chartDataStore

        chartOptions: {
            return {
                maintainAspectRatio: false,
                title: {
                    display: root.chartTitleShown,
                    text: root.chartTitle
                },
                tooltips: {
                    mode: 'index',
                    intersect: false
                },
                responsive: true,
                scales: {
                    xAxes: [{
                            stacked: true,
                            position: 'bottom',
                            id: 'x-axis-1'
                        }],
                    yAxes: [{
                            stacked: true,
                            display: true,
                            position: 'left',
                            id: 'y-axis-1',
                            ticks: {
                                min: 0
                            }
                        }]
                }
            }
        }
    }

    Connections {
        target: dsController
        function onIsDarkThemeChanged() {
            if (root.chartDataStore && root.chartDataStore.datasets && root.chartDataStore.datasets[0])
                root.chartDataStore.datasets[0].backgroundColor = Theme.warningAltColor
            canvasBars.requestPaint()
        }
    }
}
