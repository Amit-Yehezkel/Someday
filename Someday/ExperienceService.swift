import Foundation
import FirebaseAuth
import FirebaseDatabase

enum ExperienceServiceError: LocalizedError {

    case userNotSignedIn
    case missingDisplayName
    case missingGroup
    case invalidTitle
    case couldNotGenerateExperienceID
    case invalidExperienceData
    case unknown

    var errorDescription: String? {
        switch self {
        case .userNotSignedIn:
            return "לא נמצא משתמש מחובר."

        case .missingDisplayName:
            return "לא נמצא שם תצוגה עבור המשתמש."

        case .missingGroup:
            return "לא נמצאה הקבוצה שאליה שייכת החוויה."

        case .invalidTitle:
            return "שם החוויה חייב להכיל בין 1 ל־100 תווים."

        case .couldNotGenerateExperienceID:
            return "לא ניתן ליצור מזהה לחוויה."

        case .invalidExperienceData:
            return "נתוני החוויה שהתקבלו אינם תקינים."

        case .unknown:
            return "אירעה שגיאה לא צפויה. נסו שוב."
        }
    }
}

final class ExperienceService {

    // MARK: - Singleton

    static let shared = ExperienceService()

    // MARK: - Firebase

    private let auth: Auth
    private let databaseReference: DatabaseReference

    // MARK: - Observation

    private var experiencesReference:
        DatabaseReference?

    private var experiencesHandle:
        DatabaseHandle?

    // MARK: - Initialization

    private init() {
        auth = Auth.auth()

        databaseReference =
            Database.database().reference()
    }

    // MARK: - Observe Experiences

    func observeExperiences(
        groupID: String,
        completion:
            @escaping (
                Result<[Experience], Error>
            ) -> Void
    ) {
        stopObservingExperiences()

        guard !groupID.isEmpty else {
            completeOnMain(
                .failure(
                    ExperienceServiceError
                        .missingGroup
                ),
                completion: completion
            )

            return
        }

        guard auth.currentUser != nil else {
            completeOnMain(
                .failure(
                    ExperienceServiceError
                        .userNotSignedIn
                ),
                completion: completion
            )

            return
        }

        let reference =
            databaseReference
                .child("experiences")
                .child(groupID)

        experiencesReference = reference

        experiencesHandle = reference.observe(
            .value,
            with: { [weak self] snapshot in
                guard let self else {
                    return
                }

                var loadedExperiences:
                    [Experience] = []

                for child in snapshot.children {
                    guard
                        let childSnapshot =
                            child as? DataSnapshot,
                        let experience =
                            self.createExperienceModel(
                                groupID: groupID,
                                from: childSnapshot
                            )
                    else {
                        self.completeOnMain(
                            .failure(
                                ExperienceServiceError
                                    .invalidExperienceData
                            ),
                            completion: completion
                        )

                        return
                    }

                    loadedExperiences.append(
                        experience
                    )
                }

                loadedExperiences.sort {
                    firstExperience,
                    secondExperience in

                    firstExperience.createdAt >
                        secondExperience.createdAt
                }

                self.completeOnMain(
                    .success(loadedExperiences),
                    completion: completion
                )
            },
            withCancel: { [weak self] error in
                self?.completeOnMain(
                    .failure(error),
                    completion: completion
                )
            }
        )
    }

    func stopObservingExperiences() {
        guard
            let experiencesReference,
            let experiencesHandle
        else {
            return
        }

        experiencesReference.removeObserver(
            withHandle: experiencesHandle
        )

        self.experiencesReference = nil
        self.experiencesHandle = nil
    }

    // MARK: - Save Experience

    func saveExperience(
        _ experience: Experience,
        previousExperience: Experience?,
        completion:
            @escaping (
                Result<Experience, Error>
            ) -> Void
    ) {
        let trimmedTitle =
            experience.title
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                )

        guard
            !trimmedTitle.isEmpty,
            trimmedTitle.count <= 100
        else {
            completeOnMain(
                .failure(
                    ExperienceServiceError
                        .invalidTitle
                ),
                completion: completion
            )

            return
        }

        guard !experience.groupID.isEmpty else {
            completeOnMain(
                .failure(
                    ExperienceServiceError
                        .missingGroup
                ),
                completion: completion
            )

            return
        }

        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(
                    ExperienceServiceError
                        .userNotSignedIn
                ),
                completion: completion
            )

            return
        }

        guard
            let displayName =
                validatedDisplayName(
                    from: currentUser
                )
        else {
            completeOnMain(
                .failure(
                    ExperienceServiceError
                        .missingDisplayName
                ),
                completion: completion
            )

            return
        }

        let experienceID: String

        if let previousExperience {
            experienceID =
                previousExperience.id
        } else {
            guard
                let generatedID =
                    databaseReference
                        .child("experiences")
                        .child(experience.groupID)
                        .childByAutoId()
                        .key
            else {
                completeOnMain(
                    .failure(
                        ExperienceServiceError
                            .couldNotGenerateExperienceID
                    ),
                    completion: completion
                )

                return
            }

            experienceID = generatedID
        }

        let finalStatus =
            status(
                isCompleted:
                    experience.status == .completed,
                experienceDate:
                    experience.experienceDate
            )

        let wasAlreadyCompleted =
            previousExperience?.status == .completed

        let completedAt: Date?
        let completedBy: String?
        let completedByName: String?

        if finalStatus == .completed {
            completedAt =
                wasAlreadyCompleted
                ? previousExperience?.completedAt
                    ?? Date()
                : Date()

            completedBy =
                wasAlreadyCompleted
                ? previousExperience?.completedBy
                    ?? currentUser.uid
                : currentUser.uid

            completedByName =
                wasAlreadyCompleted
                ? previousExperience?
                    .completedByName
                    ?? displayName
                : displayName
        } else {
            completedAt = nil
            completedBy = nil
            completedByName = nil
        }

        let createdBy =
            previousExperience?.createdBy
                .nonEmptyValue
            ?? currentUser.uid

        let createdByName =
            previousExperience?.createdByName
                .nonEmptyValue
            ?? displayName

        let createdAt =
            previousExperience?.createdAt
            ?? Date()

        var experienceData:
            [String: Any] = [
                "title": trimmedTitle,
                "category":
                    experience.category.rawValue,
                "createdBy": createdBy,
                "createdByName":
                    createdByName,
                "createdAt":
                    previousExperience == nil
                    ? ServerValue.timestamp()
                    : milliseconds(
                        from: createdAt
                    ),
                "updatedAt":
                    ServerValue.timestamp()
            ]

        if let experienceDate =
            experience.experienceDate {

            experienceData[
                "experienceDate"
            ] = milliseconds(
                from: experienceDate
            )
        }

        if let planningReminderDate =
            experience.planningReminderDate {

            experienceData[
                "planningReminderDate"
            ] = milliseconds(
                from: planningReminderDate
            )
        }

        if let reminderDate =
            experience.reminderDate {

            experienceData[
                "eventReminderDate"
            ] = milliseconds(
                from: reminderDate
            )
        }

        if
            let link = experience.link?
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                ),
            !link.isEmpty {

            experienceData["link"] = link
        }

        if
            let completedAt,
            let completedBy,
            let completedByName {

            experienceData[
                "completedAt"
            ] = milliseconds(
                from: completedAt
            )

            experienceData[
                "completedBy"
            ] = completedBy

            experienceData[
                "completedByName"
            ] = completedByName
        }

        var updates: [String: Any] = [
            "experiences/\(experience.groupID)/\(experienceID)":
                experienceData
        ]

        addCountUpdates(
            to: &updates,
            groupID: experience.groupID,
            previousStatus:
                previousExperience?.status,
            newStatus: finalStatus
        )

        databaseReference.updateChildValues(
            updates
        ) { [weak self] error, _ in
            guard let self else {
                completion(
                    .failure(
                        ExperienceServiceError
                            .unknown
                    )
                )

                return
            }

            if let error {
                self.completeOnMain(
                    .failure(error),
                    completion: completion
                )

                return
            }

            let savedExperience =
                Experience(
                    id: experienceID,
                    groupID:
                        experience.groupID,
                    title: trimmedTitle,
                    category:
                        experience.category,
                    status: finalStatus,
                    experienceDate:
                        experience.experienceDate,
                    planningReminderDate:
                        experience
                            .planningReminderDate,
                    reminderDate:
                        experience.reminderDate,
                    link: experience.link,
                    notes: experience.notes,
                    completedAt: completedAt,
                    completedBy: completedBy,
                    completedByName:
                        completedByName,
                    createdBy: createdBy,
                    createdByName:
                        createdByName,
                    createdAt: createdAt,
                    updatedAt: Date()
                )

            self.completeOnMain(
                .success(savedExperience),
                completion: completion
            )
        }
    }

    // MARK: - Delete Experience

    func deleteExperience(
        _ experience: Experience,
        completion:
            @escaping (
                Result<Void, Error>
            ) -> Void
    ) {
        guard auth.currentUser != nil else {
            completeOnMain(
                .failure(
                    ExperienceServiceError
                        .userNotSignedIn
                ),
                completion: completion
            )

            return
        }

        guard
            !experience.groupID.isEmpty,
            !experience.id.isEmpty
        else {
            completeOnMain(
                .failure(
                    ExperienceServiceError
                        .invalidExperienceData
                ),
                completion: completion
            )

            return
        }

        var updates: [String: Any] = [
            "experiences/\(experience.groupID)/\(experience.id)":
                NSNull()
        ]

        addCountUpdates(
            to: &updates,
            groupID: experience.groupID,
            previousStatus:
                experience.status,
            newStatus: nil
        )

        databaseReference.updateChildValues(
            updates
        ) { [weak self] error, _ in
            guard let self else {
                completion(
                    .failure(
                        ExperienceServiceError
                            .unknown
                    )
                )

                return
            }

            if let error {
                self.completeOnMain(
                    .failure(error),
                    completion: completion
                )

                return
            }

            self.deleteNotesAfterExperienceDeletion(
                groupID: experience.groupID,
                experienceID: experience.id,
                completion: completion
            )
        }
    }

    private func deleteNotesAfterExperienceDeletion(
        groupID: String,
        experienceID: String,
        completion:
            @escaping (
                Result<Void, Error>
            ) -> Void
    ) {
        databaseReference
            .child("notes")
            .child(groupID)
            .child(experienceID)
            .removeValue { [weak self] error, _ in
                guard let self else {
                    completion(
                        .failure(
                            ExperienceServiceError
                                .unknown
                        )
                    )

                    return
                }

                if let error {
                    self.completeOnMain(
                        .failure(error),
                        completion: completion
                    )

                    return
                }

                self.completeOnMain(
                    .success(()),
                    completion: completion
                )
            }
    }

    // MARK: - Count Updates

    private func addCountUpdates(
        to updates: inout [String: Any],
        groupID: String,
        previousStatus: ExperienceStatus?,
        newStatus: ExperienceStatus?
    ) {
        var changes:
            [ExperienceStatus: Int] = [:]

        if let previousStatus {
            changes[previousStatus, default: 0] -= 1
        }

        if let newStatus {
            changes[newStatus, default: 0] += 1
        }

        for (status, change) in changes
            where change != 0 {

            let countPath =
                "groups/\(groupID)/counts/\(countKey(for: status))"

            updates[countPath] =
                ServerValue.increment(
                    NSNumber(value: change)
                )
        }
    }

    private func countKey(
        for status: ExperienceStatus
    ) -> String {
        switch status {
        case .unscheduled:
            return "unscheduled"

        case .scheduled:
            return "scheduled"

        case .completed:
            return "completed"
        }
    }

    // MARK: - Mapping

    private func createExperienceModel(
        groupID: String,
        from snapshot: DataSnapshot
    ) -> Experience? {
        guard
            let data =
                snapshot.value
                    as? [String: Any],

            let title =
                data["title"] as? String,

            let categoryRawValue =
                data["category"] as? String,

            let category =
                ExperienceCategory(
                    rawValue:
                        categoryRawValue
                ),

            let createdBy =
                data["createdBy"] as? String,

            let createdByName =
                data["createdByName"]
                    as? String,

            let createdAt =
                dateValue(
                    from: data["createdAt"]
                ),

            let updatedAt =
                dateValue(
                    from: data["updatedAt"]
                )
        else {
            return nil
        }

        let experienceDate =
            dateValue(
                from: data["experienceDate"]
            )

        let planningReminderDate =
            dateValue(
                from:
                    data["planningReminderDate"]
            )

        let reminderDate =
            dateValue(
                from:
                    data["eventReminderDate"]
            )

        let completedAt =
            dateValue(
                from: data["completedAt"]
            )

        let currentStatus:
            ExperienceStatus

        if completedAt != nil {
            currentStatus = .completed
        } else if experienceDate != nil {
            currentStatus = .scheduled
        } else {
            currentStatus = .unscheduled
        }

        return Experience(
            id: snapshot.key,
            groupID: groupID,
            title: title,
            category: category,
            status: currentStatus,
            experienceDate:
                experienceDate,
            planningReminderDate:
                planningReminderDate,
            reminderDate: reminderDate,
            link: data["link"] as? String,
            notes: [],
            completedAt: completedAt,
            completedBy:
                data["completedBy"]
                    as? String,
            completedByName:
                data["completedByName"]
                    as? String,
            createdBy: createdBy,
            createdByName:
                createdByName,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    // MARK: - Helpers

    private func status(
        isCompleted: Bool,
        experienceDate: Date?
    ) -> ExperienceStatus {
        if isCompleted {
            return .completed
        }

        if experienceDate != nil {
            return .scheduled
        }

        return .unscheduled
    }

    private func validatedDisplayName(
        from user: User
    ) -> String? {
        let displayName =
            user.displayName?
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                ) ?? ""

        return displayName.isEmpty
            ? nil
            : displayName
    }

    private func milliseconds(
        from date: Date
    ) -> Int64 {
        Int64(
            (
                date.timeIntervalSince1970
                * 1000
            ).rounded()
        )
    }

    private func dateValue(
        from value: Any?
    ) -> Date? {
        guard
            let numberValue =
                numberValue(from: value)
        else {
            return nil
        }

        return Date(
            timeIntervalSince1970:
                numberValue / 1000
        )
    }

    private func numberValue(
        from value: Any?
    ) -> Double? {
        if let number = value as? NSNumber {
            return number.doubleValue
        }

        if let doubleValue = value as? Double {
            return doubleValue
        }

        if let integerValue = value as? Int {
            return Double(integerValue)
        }

        if let integer64Value =
            value as? Int64 {

            return Double(integer64Value)
        }

        return nil
    }

    private func completeOnMain<Value>(
        _ result: Result<Value, Error>,
        completion:
            @escaping (
                Result<Value, Error>
            ) -> Void
    ) {
        if Thread.isMainThread {
            completion(result)
        } else {
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }
}

// MARK: - String Helpers

private extension String {

    var nonEmptyValue: String? {
        let trimmedValue =
            trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        return trimmedValue.isEmpty
            ? nil
            : trimmedValue
    }
}
