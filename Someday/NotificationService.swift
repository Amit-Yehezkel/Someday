import Foundation
import UserNotifications

enum NotificationServiceError: LocalizedError {

    case authorizationNotGranted
    case invalidGroupID

    var errorDescription: String? {
        switch self {
        case .authorizationNotGranted:
            return NSLocalizedString(
                "notification_error_authorization_not_granted",
                tableName: nil,
                bundle: .main,
                value:
                    "Notification permission was not granted.",
                comment:
                    "Error message when notification authorization is not granted."
            )

        case .invalidGroupID:
            return NSLocalizedString(
                "notification_error_invalid_group_id",
                tableName: nil,
                bundle: .main,
                value:
                    "A valid group identifier was not found.",
                comment:
                    "Error message when an invalid group ID is provided."
            )
        }
    }
}

final class NotificationService {

    // MARK: - Singleton

    static let shared = NotificationService()

    // MARK: - Properties

    private let notificationCenter:
        UNUserNotificationCenter

    // MARK: - Initialization

    private init() {
        notificationCenter =
            UNUserNotificationCenter.current()
    }

    // MARK: - Authorization

    func requestAuthorization(
        completion: @escaping (
            Result<Bool, Error>
        ) -> Void
    ) {
        notificationCenter
            .getNotificationSettings {
                [weak self] settings in

                guard let self else {
                    return
                }

                switch settings.authorizationStatus {
                case .authorized,
                     .provisional,
                     .ephemeral:

                    self.completeOnMain(
                        .success(true),
                        completion: completion
                    )

                case .denied:
                    self.completeOnMain(
                        .success(false),
                        completion: completion
                    )

                case .notDetermined:
                    self.notificationCenter
                        .requestAuthorization(
                            options: [
                                .alert,
                                .sound
                            ]
                        ) {
                            [weak self]
                            granted,
                            error in

                            guard let self else {
                                return
                            }

                            if let error {
                                self.completeOnMain(
                                    .failure(error),
                                    completion:
                                        completion
                                )

                                return
                            }

                            self.completeOnMain(
                                .success(granted),
                                completion:
                                    completion
                            )
                        }

                @unknown default:
                    self.completeOnMain(
                        .success(false),
                        completion: completion
                    )
                }
            }
    }

    // MARK: - Synchronization

    func synchronizeNotifications(
        for experiences: [Experience],
        groupID: String,
        completion: @escaping (
            Result<Void, Error>
        ) -> Void
    ) {
        guard !groupID.isEmpty else {
            completeOnMain(
                .failure(
                    NotificationServiceError
                        .invalidGroupID
                ),
                completion: completion
            )

            return
        }

        notificationCenter
            .getNotificationSettings {
                [weak self] settings in

                guard let self else {
                    return
                }

                guard
                    self.isAuthorized(
                        status:
                            settings
                                .authorizationStatus
                    )
                else {
                    self.removeNotifications(
                        forGroupID: groupID
                    )

                    self.completeOnMain(
                        .failure(
                            NotificationServiceError
                                .authorizationNotGranted
                        ),
                        completion: completion
                    )

                    return
                }

                self.replaceNotifications(
                    for: experiences,
                    groupID: groupID,
                    completion: completion
                )
            }
    }

    // MARK: - Cancel Experience Notifications

    func cancelNotifications(
        for experience: Experience
    ) {
        let identifiers = [
            planningIdentifier(
                groupID: experience.groupID,
                experienceID: experience.id
            ),
            eventIdentifier(
                groupID: experience.groupID,
                experienceID: experience.id
            )
        ]

        notificationCenter
            .removePendingNotificationRequests(
                withIdentifiers: identifiers
            )

        notificationCenter
            .removeDeliveredNotifications(
                withIdentifiers: identifiers
            )
    }

    // MARK: - Cancel Group Notifications

    func cancelNotifications(
        forGroupID groupID: String
    ) {
        guard !groupID.isEmpty else {
            return
        }

        removeNotifications(
            forGroupID: groupID
        )
    }

    // MARK: - Replace Notifications

    private func replaceNotifications(
        for experiences: [Experience],
        groupID: String,
        completion: @escaping (
            Result<Void, Error>
        ) -> Void
    ) {
        notificationCenter
            .getPendingNotificationRequests {
                [weak self] pendingRequests in

                guard let self else {
                    return
                }

                let groupPrefix =
                    self.notificationPrefix(
                        groupID: groupID
                    )

                let existingIdentifiers =
                    pendingRequests
                        .map(\.identifier)
                        .filter {
                            $0.hasPrefix(groupPrefix)
                        }

                self.notificationCenter
                    .removePendingNotificationRequests(
                        withIdentifiers:
                            existingIdentifiers
                    )

                let newRequests =
                    self.createNotificationRequests(
                        for: experiences,
                        groupID: groupID
                    )

                self.addRequestsSequentially(
                    newRequests,
                    currentIndex: 0,
                    completion: completion
                )
            }
    }

    // MARK: - Create Requests

    private func createNotificationRequests(
        for experiences: [Experience],
        groupID: String
    ) -> [UNNotificationRequest] {
        var requests:
            [UNNotificationRequest] = []

        let currentDate = Date()

        for experience in experiences {
            guard
                experience.groupID == groupID,
                experience.status != .completed
            else {
                continue
            }

            if
                experience.status == .unscheduled,
                let planningDate =
                    experience
                        .planningReminderDate,
                planningDate > currentDate {

                let request =
                    createPlanningRequest(
                        for: experience,
                        date: planningDate
                    )

                requests.append(request)
            }

            if
                experience.status == .scheduled,
                let eventDate =
                    experience.experienceDate,
                let reminderDate =
                    experience.reminderDate,
                reminderDate > currentDate,
                reminderDate <= eventDate {

                let request =
                    createEventRequest(
                        for: experience,
                        eventDate: eventDate,
                        reminderDate:
                            reminderDate
                    )

                requests.append(request)
            }
        }

        return requests
    }

    private func createPlanningRequest(
        for experience: Experience,
        date: Date
    ) -> UNNotificationRequest {
        let content =
            UNMutableNotificationContent()

        content.title = localizedString(
            key:
                "planning_notification_title",
            fallback:
                "תזכורת לתכנון"
        )

        content.body = String(
            format: localizedString(
                key:
                    "planning_notification_body",
                fallback:
                    "הגיע הזמן להתחיל לתכנן את ״%@״"
            ),
            experience.title
        )

        content.sound = .default

        content.threadIdentifier =
            notificationPrefix(
                groupID: experience.groupID
            )

        content.userInfo = [
            "notificationType": "planning",
            "groupID": experience.groupID,
            "experienceID": experience.id
        ]

        let trigger =
            createCalendarTrigger(
                for: date
            )

        return UNNotificationRequest(
            identifier:
                planningIdentifier(
                    groupID:
                        experience.groupID,
                    experienceID:
                        experience.id
                ),
            content: content,
            trigger: trigger
        )
    }

    private func createEventRequest(
        for experience: Experience,
        eventDate: Date,
        reminderDate: Date
    ) -> UNNotificationRequest {
        let content =
            UNMutableNotificationContent()

        content.title = localizedString(
            key:
                "event_notification_title",
            fallback:
                "תזכורת לחוויה"
        )

        let formattedEventDate =
            formattedDate(
                eventDate
            )

        content.body = String(
            format: localizedString(
                key:
                    "event_notification_body",
                fallback:
                    "״%@״ מתקיימת ב־%@"
            ),
            experience.title,
            formattedEventDate
        )

        content.sound = .default

        content.threadIdentifier =
            notificationPrefix(
                groupID: experience.groupID
            )

        content.userInfo = [
            "notificationType": "event",
            "groupID": experience.groupID,
            "experienceID": experience.id
        ]

        let trigger =
            createCalendarTrigger(
                for: reminderDate
            )

        return UNNotificationRequest(
            identifier:
                eventIdentifier(
                    groupID:
                        experience.groupID,
                    experienceID:
                        experience.id
                ),
            content: content,
            trigger: trigger
        )
    }

    // MARK: - Calendar Trigger

    private func createCalendarTrigger(
        for date: Date
    ) -> UNCalendarNotificationTrigger {
        let calendar = Calendar.current

        var dateComponents =
            calendar.dateComponents(
                [
                    .year,
                    .month,
                    .day,
                    .hour,
                    .minute,
                    .second
                ],
                from: date
            )

        dateComponents.calendar =
            calendar

        dateComponents.timeZone =
            TimeZone.current

        return UNCalendarNotificationTrigger(
            dateMatching: dateComponents,
            repeats: false
        )
    }

    // MARK: - Add Requests

    private func addRequestsSequentially(
        _ requests: [UNNotificationRequest],
        currentIndex: Int,
        completion: @escaping (
            Result<Void, Error>
        ) -> Void
    ) {
        guard currentIndex < requests.count else {
            completeOnMain(
                .success(()),
                completion: completion
            )

            return
        }

        let currentRequest =
            requests[currentIndex]

        notificationCenter.add(
            currentRequest
        ) {
            [weak self] error in

            guard let self else {
                return
            }

            if let error {
                self.completeOnMain(
                    .failure(error),
                    completion: completion
                )

                return
            }

            self.addRequestsSequentially(
                requests,
                currentIndex:
                    currentIndex + 1,
                completion: completion
            )
        }
    }

    // MARK: - Remove Notifications

    private func removeNotifications(
        forGroupID groupID: String
    ) {
        let groupPrefix =
            notificationPrefix(
                groupID: groupID
            )

        notificationCenter
            .getPendingNotificationRequests {
                [weak self] pendingRequests in

                guard let self else {
                    return
                }

                let identifiers =
                    pendingRequests
                        .map(\.identifier)
                        .filter {
                            $0.hasPrefix(
                                groupPrefix
                            )
                        }

                self.notificationCenter
                    .removePendingNotificationRequests(
                        withIdentifiers:
                            identifiers
                    )
            }

        notificationCenter
            .getDeliveredNotifications {
                [weak self] notifications in

                guard let self else {
                    return
                }

                let identifiers =
                    notifications
                        .map {
                            $0.request.identifier
                        }
                        .filter {
                            $0.hasPrefix(
                                groupPrefix
                            )
                        }

                self.notificationCenter
                    .removeDeliveredNotifications(
                        withIdentifiers:
                            identifiers
                    )
            }
    }

    // MARK: - Identifiers

    private func notificationPrefix(
        groupID: String
    ) -> String {
        "someday|\(groupID)|"
    }

    private func planningIdentifier(
        groupID: String,
        experienceID: String
    ) -> String {
        "\(notificationPrefix(groupID: groupID))\(experienceID)|planning"
    }

    private func eventIdentifier(
        groupID: String,
        experienceID: String
    ) -> String {
        "\(notificationPrefix(groupID: groupID))\(experienceID)|event"
    }

    // MARK: - Authorization Helpers

    private func isAuthorized(
        status: UNAuthorizationStatus
    ) -> Bool {
        switch status {
        case .authorized,
             .provisional,
             .ephemeral:

            return true

        case .notDetermined,
             .denied:

            return false

        @unknown default:
            return false
        }
    }

    // MARK: - Formatting

    private func formattedDate(
        _ date: Date
    ) -> String {
        let formatter =
            DateFormatter()

        formatter.locale =
            Locale.current

        formatter.dateStyle =
            .medium

        formatter.timeStyle =
            .short

        return formatter.string(
            from: date
        )
    }

    // MARK: - Localization

    private func localizedString(
        key: String,
        fallback: String
    ) -> String {
        NSLocalizedString(
            key,
            tableName: nil,
            bundle: .main,
            value: fallback,
            comment: ""
        )
    }

    // MARK: - Completion

    private func completeOnMain<Value>(
        _ result: Result<Value, Error>,
        completion: @escaping (
            Result<Value, Error>
        ) -> Void
    ) {
        DispatchQueue.main.async {
            completion(result)
        }
    }
}
