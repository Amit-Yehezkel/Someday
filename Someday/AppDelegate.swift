import UIKit
import FirebaseCore
import FirebaseDatabase
import UserNotifications

@main
class AppDelegate:
    UIResponder,
    UIApplicationDelegate,
    UNUserNotificationCenterDelegate {

    // MARK: - Application Launch

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
            [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // חיבור Firebase
        FirebaseApp.configure()

        // שמירת מידע מקומית לצורך עבודה גם בחיבור חלש
        Database.database().isPersistenceEnabled =
            true

        UNUserNotificationCenter
            .current()
            .delegate = self

        return true
    }

    // MARK: - Foreground Notifications

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler:
            @escaping (
                UNNotificationPresentationOptions
            ) -> Void
    ) {
        completionHandler([
            .banner,
            .list,
            .sound
        ])
    }

    // MARK: - Scene Configuration

    func application(
        _ application: UIApplication,
        configurationForConnecting
            connectingSceneSession:
                UISceneSession,
        options:
            UIScene.ConnectionOptions
    ) -> UISceneConfiguration {

        return UISceneConfiguration(
            name: "Default Configuration",
            sessionRole:
                connectingSceneSession.role
        )
    }

    func application(
        _ application: UIApplication,
        didDiscardSceneSessions
            sceneSessions: Set<UISceneSession>
    ) {
    }
}
