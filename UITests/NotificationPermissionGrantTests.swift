import XCTest

/// #27: simctl bildirim iiznini desteklemediğinden, `NotificationDeviceFreeTests` öncesinde iznin
/// simülatörde bir kez verilmesini sağlar. `scripts/test-notifications.sh` tarafından çağrılır.
final class NotificationPermissionGrantTests: XCTestCase {
    func testGrantNotificationPermission() throws {
        continueAfterFailure = false
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let app = XCUIApplication()
        try app.useRemoteFixture()
        app.launchArguments += ["-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-uiTestRequestNotifications"]
        app.launch()
        // Daha önce verilmişse diyalog çıkmaz; bu durumda test geçer.
        for label in ["İzin Ver", "Allow"] {
            let button = springboard.alerts.buttons[label]
            if button.waitForExistence(timeout: 8) {
                button.tap()
                return
            }
        }
    }
}
