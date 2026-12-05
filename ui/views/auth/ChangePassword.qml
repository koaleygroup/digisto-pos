import QtQuick
import QtQuick.Dialogs
import Qt.labs.platform
import QtQuick.Controls.Basic
import app.digisto.modules

import "../../controls"
import "../../popups"
import "../../js/main.js" as Djs

DsPage {
    id: loginPage
    title: qsTr("Changed Password Page")
    headerShown: false

    required property var stack

    Item {
        width: 400
        height: col.height + 2*Theme.baseSpacing
        anchors.centerIn: parent

        Column {
            id: col
            width: parent.width - 2*Theme.baseSpacing
            spacing: Theme.xsSpacing
            anchors.centerIn: parent

            DsLabel {
                topPadding: Theme.baseSpacing
                bottomPadding: Theme.smSpacing
                text: qsTr("Let's set a new password for you!")
                fontSize: Theme.h2
                anchors.horizontalCenter: parent.horizontalCenter
            }

            DsInputWithLabel {
                id: oldpasswordInput
                width: parent.width
                isPasswordInput: true
                mandatory: true
                label: qsTr("Old Password")
                input.placeholderText: qsTr("********")
                errorString: qsTr("Empty or short password")
            }

            DsInputWithLabel {
                id: newpasswordInput
                width: parent.width
                isPasswordInput: true
                mandatory: true
                label: qsTr("New Password")
                input.placeholderText: qsTr("********")
                errorString: qsTr("Empty or short password")
            }

            DsInputWithLabel {
                id: cnewpasswordInput
                width: parent.width
                isPasswordInput: true
                mandatory: true
                label: qsTr("Confirm New Password")
                input.placeholderText: qsTr("********")
                errorString: qsTr("Empty or short password")
            }

            Item { height: 1; width: 1}

            DsButton {
                busy: changepasswordRequest.running
                height: Theme.lgBtnHeight
                fontSize: Theme.xlFontSize
                width: parent.width
                text: qsTr("Change Password")
                onClicked: changePassword()
            }

            // Pop this page to go back to login page
            // which is presumed to be the previous page
            DsLabel {
                fontSize: Theme.smFontSize
                text: qsTr("Sign up instead")
                height: Theme.btnHeight
                width: parent.width
                horizontalAlignment: DsLabel.AlignHCenter
                verticalAlignment: DsLabel.AlignVCenter

                MouseArea {
                    anchors.fill: parent
                    onClicked: navigationStack.push("qrc:/ui/views/auth/CreateAccount.qml")
                }
            }
        }
    }

    Requests {
        id: changepasswordRequest
        baseUrl: dsController.baseUrl
        token: dsController.token
        method: "PATCH"
    }

    function changePassword() {
        var oldpassword = oldpasswordInput.input.text.trim()
        var newpassword = newpasswordInput.input.text.trim()
        var cnewpassword = cnewpasswordInput.input.text.trim()

        if(oldpassword<=4) {
            oldpasswordInput.hasError = true;
            oldpasswordInput.errorString = qsTr("Old password is too short!")
            return;
        }

        if(newpassword.length <= 4) {
            newpasswordInput.hasError = true;
            newpasswordInput.errorString = qsTr("New password is too short!")
            return;
        }

        if(newpassword !== cnewpassword) {
            toast.warning(qsTr("New passwords do not match!"))
            return;
        }

        if(newpassword === oldpassword) {
            toast.error(qsTr("Old password cannot be set as a new password!"))
            return;
        }

        var body = {
            password:                   newpassword,
            passwordConfirm:            cnewpassword,
            oldPassword:                oldpassword,
            name:                       dsController.loggedUser.name,
            permissions:                dsController.loggedUser.permissions,
            mobile:                     dsController.loggedUser.mobile,
            reset_password_on_login:    false,
        }

        changepasswordRequest.clear()
        changepasswordRequest.body = body;
        changepasswordRequest.path = `/api/v1/entities/tellers/${dsController.loggedUser.id}`
        var res = changepasswordRequest.send();

        if(res.status >= 200 && res.status < 300) {
            // Prefer returned user record; fall back to local user with flag cleared.
            var user = res.data || dsController.loggedUser
            if (user)
                user.reset_password_on_login = false

            dsController.loggedUser = user;
            // Organization onboarding disabled in combined mode.
            if (!dsController.organization)
                dsController.organization = {};

            clearInputs()

            if(user.reset_password_on_login) {
                toast.warning(qsTr("Before you go, you are required to set a new password!"))
                mandatoryResetPassword()
            } else {
                dsController.isLoggedIn = Djs.checkIfLoggedIn()
                toast.success(qsTr("Password updated!"))
            }
        } else {
            // console.log(JSON.stringify(res))
            // User creation failed
            messageBox.showMessage(
                        qsTr("Change Password Failed"), Utils.error(res))
        }
    }

    function clearInputs() {
        oldpasswordInput.input.clear()
        newpasswordInput.input.clear()
        cnewpasswordInput.input.clear()
    }

    function mandatoryResetPassword() {
        stack.pop()
        stack.push("qrc:/ui/views/auth/ChangePassword.qml",
                   { stack: navigationStack }, StackView.Immediate)
    }

}
