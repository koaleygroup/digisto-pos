import QtQuick
import QtTest
import app.digisto.modules

TestCase {
    name: "UtilsSmoke"

    function test_toSentenceCase() {
        compare(Utils.toSentenceCase("HELLO"), "Hello")
        compare(Utils.toSentenceCase("shop"), "Shop")
    }

    function test_isNullOrUndefined() {
        verify(Utils.isNullOrUndefined(null))
        verify(Utils.isNullOrUndefined(undefined))
        verify(!Utils.isNullOrUndefined(0))
        verify(!Utils.isNullOrUndefined(""))
    }

    function test_errorMessageFromPayload() {
        compare(Utils.error({ data: { message: "No stock" } }), "No stock")
        compare(Utils.error({ data: { error: "Denied" } }), "Denied")
        compare(Utils.error({ error: "Network" }), "Network")
    }

    function test_maybeJSON() {
        compare(Utils.maybeJSON(null), "{}")
        verify(Utils.maybeJSON({ a: 1 }).indexOf("\"a\"") !== -1)
    }
}
