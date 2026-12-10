import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../../controls"
import "../../js/main.js" as DsMain

DsSettingsStackPage {
    id: root
    title: qsTr("Account")

    DsSettingsCard {
        width: root.width
        title: qsTr("Signed in")
        desc: qsTr("This till is using the account below.")

        Column {
            width: parent.width
            spacing: Theme.btnRadius

            DsLabel {
                width: parent.width
                text: displayName()
                fontSize: Theme.h2
                color: Theme.txtPrimaryColor
                elide: Text.ElideRight
            }

            DsLabel {
                width: parent.width
                text: roleLabel()
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                elide: Text.ElideRight
            }
        }

        DsSettingsRowLabel {
            label: qsTr("Email")
            value: userEmail()
        }

        DsSettingsRowLabel {
            label: qsTr("Mobile")
            value: mobileLabel()
        }

        DsSettingsRowLabel {
            label: qsTr("Organization")
            value: (dsController.organization && dsController.organization.name)
                   ? dsController.organization.name : ""
        }

        DsSettingsRowLabel {
            label: qsTr("Joined")
            value: joinedLabel()
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.baseAlt3Color
        }

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                text: qsTr("End the session on this till.")
                fontSize: Theme.baseFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            DsButton {
                text: qsTr("Sign out")
                bgColor: Theme.dangerAltColor
                textColor: Theme.dangerColor
                endIcon: IconType.logout
                Layout.alignment: Qt.AlignVCenter
                onClicked: signOut()
            }
        }
    }

    DsSettingsCard {
        id: passwordCard
        width: root.width
        title: qsTr("Password")
        desc: qsTr("Change the password you sign in with. You need the current one.")

        readonly property bool canUpdate: oldpasswordInput.text.trim() !== ""
                                          || newpasswordInput.text.trim() !== ""
                                          || cnewpasswordInput.text.trim() !== ""

        actions: [
            DsButton {
                visible: passwordCard.canUpdate
                text: qsTr("Update password")
                busy: changepasswordRequest.running
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: updatePassword()
            }
        ]

        Column {
            width: Math.min(parent.width, Theme.smWrapperWidth)
            spacing: Theme.xsSpacing

            DsInputWithLabel {
                id: oldpasswordInput
                width: parent.width
                mandatory: true
                isPasswordInput: true
                color: Theme.bodyColor
                label: qsTr("Current password")
                input.placeholderText: qsTr("Current password")
            }

            DsInputWithLabel {
                id: newpasswordInput
                width: parent.width
                mandatory: true
                isPasswordInput: true
                color: Theme.bodyColor
                label: qsTr("New password")
                input.placeholderText: qsTr("At least 8 characters")
            }

            DsInputWithLabel {
                id: cnewpasswordInput
                width: parent.width
                mandatory: true
                isPasswordInput: true
                color: Theme.bodyColor
                label: qsTr("Confirm new password")
                input.placeholderText: qsTr("Repeat the new password")
            }
        }

    }

    DsSettingsCard {
        id: recoveryCard
        width: root.width
        title: qsTr("Reset without the current password")
        desc: qsTr("Use this on a till that has no mail server. You are already signed in, so the new password is saved here. Email still needs Mail settings.")

        readonly property bool canSetLocal: localNewInput.text.trim() !== ""
                                            || localConfirmInput.text.trim() !== ""

        actions: [
            DsButton {
                visible: recoveryCard.canSetLocal
                text: qsTr("Set password")
                busy: localPasswordRequest.running
                bgColor: Theme.successColor
                textColor: Theme.baseColor
                onClicked: setLocalPassword()
            }
        ]

        Column {
            width: Math.min(parent.width, Theme.smWrapperWidth)
            spacing: Theme.xsSpacing

            DsInputWithLabel {
                id: localNewInput
                width: parent.width
                mandatory: true
                isPasswordInput: true
                color: Theme.bodyColor
                label: qsTr("New password")
                input.placeholderText: qsTr("At least 8 characters")
            }

            DsInputWithLabel {
                id: localConfirmInput
                width: parent.width
                mandatory: true
                isPasswordInput: true
                color: Theme.bodyColor
                label: qsTr("Confirm new password")
                input.placeholderText: qsTr("Repeat the new password")
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theme.smSpacing

            DsLabel {
                text: qsTr("Or email a temporary password. This works only after Mail is configured.")
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            DsButton {
                text: qsTr("Send email")
                busy: resetpasswordRequest.running
                Layout.alignment: Qt.AlignVCenter
                onClicked: resetPassword()
            }
        }
    }

    Requests {
        id: localPasswordRequest
        baseUrl: dsController.baseUrl
        token: dsController.token
        method: "POST"
        path: "/fn/set-own-password"
    }

    Requests {
        id: resetpasswordRequest
        baseUrl: dsController.baseUrl
        token: dsController.token
        method: "POST"
        path: "/api/v1/auth/tellers/password-reset/request"
    }

    Requests {
        id: changepasswordRequest
        baseUrl: dsController.baseUrl
        token: dsController.token
        method: "PATCH"
    }

    function displayName() {
        var user = dsController.loggedUser || {}
        if (!user.name || String(user.name).trim() === "")
            return qsTr("Account")
        return user.name
    }

    function roleLabel() {
        var user = dsController.loggedUser || {}
        if (!user.role)
            return qsTr("Staff")
        return Utils.toSentenceCase(String(user.role).replace(/_/g, " "))
    }

    function userEmail() {
        var user = dsController.loggedUser || {}
        return user.email ? user.email : ""
    }

    function mobileLabel() {
        var user = dsController.loggedUser || {}
        var mobile = user.mobile
        if (!mobile)
            return ""
        var dial = mobile.dial_code ? mobile.dial_code : "+--"
        var number = mobile.number ? mobile.number : ""
        if (number === "")
            return ""
        return dial + " " + number
    }

    function joinedLabel() {
        var user = dsController.loggedUser || {}
        if (!user.created)
            return ""
        var date = new Date(user.created)
        if (isNaN(date.getTime()))
            return ""
        return Qt.formatDateTime(date, "dd MMM yyyy")
    }

    function clearPasswordFields() {
        oldpasswordInput.text = ""
        newpasswordInput.text = ""
        cnewpasswordInput.text = ""
        oldpasswordInput.hasError = false
        newpasswordInput.hasError = false
        cnewpasswordInput.hasError = false
    }

    function updatePassword() {
        var oldpassword = oldpasswordInput.text.trim()
        var newpassword = newpasswordInput.text.trim()
        var cnewpassword = cnewpasswordInput.text.trim()

        oldpasswordInput.hasError = false
        newpasswordInput.hasError = false
        cnewpasswordInput.hasError = false

        if (oldpassword.length < 5) {
            oldpasswordInput.hasError = true
            oldpasswordInput.errorString = qsTr("Current password is too short.")
            return
        }

        if (newpassword.length < 8) {
            newpasswordInput.hasError = true
            newpasswordInput.errorString = qsTr("New password needs at least 8 characters.")
            return
        }

        if (newpassword !== cnewpassword) {
            cnewpasswordInput.hasError = true
            cnewpasswordInput.errorString = qsTr("New passwords do not match.")
            return
        }

        if (newpassword === oldpassword) {
            newpasswordInput.hasError = true
            newpasswordInput.errorString = qsTr("Choose a password that is different from the current one.")
            return
        }

        var user = dsController.loggedUser || {}
        changepasswordRequest.clear()
        changepasswordRequest.query = { expand: "organization" }
        changepasswordRequest.body = {
            password: newpassword,
            passwordConfirm: cnewpassword,
            oldPassword: oldpassword,
            name: user.name,
            permissions: user.permissions,
            mobile: user.mobile,
            reset_password_on_login: false
        }
        changepasswordRequest.path = "/api/v1/entities/tellers/" + user.id
        var res = changepasswordRequest.send()

        if (res.status === 200) {
            var updated = res.data
            var orgDataExists = updated && updated.expand && updated.expand.organization
            var org = (!updated || updated.organization === "" || !orgDataExists)
                    ? null : updated.expand.organization

            if (updated && updated.id !== "")
                dsController.loggedUser = updated

            if (org && org.id !== "") {
                dsController.organization = org
                dsController.workspaceId = org.id
            }

            clearPasswordFields()
            toast.success(qsTr("Password updated. Use it the next time you sign in."))
        } else {
            var detail = (res.data && res.data.message) ? res.data.message
                    : (res.error ? res.error
                                 : qsTr("We couldn't complete this request, please try again later."))
            toast.error(detail)
        }
    }

    function setLocalPassword() {
        var password = localNewInput.text.trim()
        var confirm = localConfirmInput.text.trim()
        localNewInput.hasError = false
        localConfirmInput.hasError = false

        if (password.length < 8) {
            localNewInput.hasError = true
            localNewInput.errorString = qsTr("New password needs at least 8 characters.")
            return
        }
        if (password !== confirm) {
            localConfirmInput.hasError = true
            localConfirmInput.errorString = qsTr("New passwords do not match.")
            return
        }

        localPasswordRequest.clear()
        localPasswordRequest.body = {
            password: password,
            passwordConfirm: confirm
        }
        var res = localPasswordRequest.send()
        if (res.status === 200) {
            localNewInput.text = ""
            localConfirmInput.text = ""
            toast.success(qsTr("Password updated on this till."))
        } else {
            var detail = (res.data && res.data.message) ? res.data.message
                    : qsTr("Could not set the password.")
            toast.error(detail)
        }
    }

    function resetPassword() {
        var user = dsController.loggedUser || {}
        if (!user.email || user.email === "") {
            toast.error(qsTr("This account has no email address on file."))
            return
        }

        resetpasswordRequest.clear()
        resetpasswordRequest.body = { email: user.email }
        var res = resetpasswordRequest.send()

        if (res.status === 204)
            toast.success(qsTr("Request submitted. Check your email."))
        else
            toast.error((res.data && res.data.message)
                        ? res.data.message
                        : qsTr("Could not send the temporary password."))
    }

    function signOut() {
        DsMain.logout()
    }
}
