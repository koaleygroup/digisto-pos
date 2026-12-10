import QtQuick
import QtTest
import app.digisto.modules

TestCase {
    name: "ThemeSmoke"

    function test_lightThemeDimensions() {
        compare(Theme.btnHeight, 40)
        compare(Theme.baseRadius, 4)
        compare(Theme.appSidebarWidth, 188)
        compare(Theme.h1, 22)
    }

    function test_lightThemeColorsPresent() {
        verify(Theme.primaryColor.length > 0)
        verify(Theme.bodyColor.length > 0)
        verify(Theme.successColor.length > 0)
        verify(Theme.dangerColor.length > 0)
        // Light theme stub (isDarkTheme=false)
        compare(Theme.bodyColor, "#f8f9fa")
        compare(Theme.baseColor, "#ffffff")
    }

    function test_iconTypeSingletonLoads() {
        verify(IconType.activity.length > 0)
    }
}
