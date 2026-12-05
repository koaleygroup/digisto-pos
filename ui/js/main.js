// -------------------------------------------------------- //

// Logic to check if the user is actually logged in or not.
// Combined-mode: token + logged user only (organization onboarding disabled).
function checkIfLoggedIn() {
    // Check if JWT is valid
    var tokenIsValid = dsController.validateToken();

    // Check if logged in user is structurally valid
    var loggedUserIsValid = dsController.loggedUser &&
            dsController.loggedUser.id && dsController.loggedUser.id!=="" &&
            dsController.loggedUser.name && dsController.loggedUser.name!==""

    return tokenIsValid===true && loggedUserIsValid===true
}

function logout() {
    var user = dsController.loggedUser || {}
    if (user.email) {
        dsController.setValueJSON("lastSignedIn", "json", {
            name: user.name || "",
            email: user.email,
            role: user.role || ""
        })
    }
    // Clear token
    dsController.token = ''
    dsController.loggedUser = {}
    dsController.organization = {}
    dsController.isLoggedIn = checkIfLoggedIn()
    toast.info(qsTr("Logout Success!"))
}
