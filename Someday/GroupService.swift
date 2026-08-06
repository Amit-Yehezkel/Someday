import Foundation
import FirebaseAuth
import FirebaseDatabase

enum GroupServiceError: LocalizedError {

    case userNotSignedIn
    case missingDisplayName
    case invalidGroupName
    case couldNotGenerateGroupID
    case couldNotGenerateJoinCode
    case invalidJoinCode
    case joinCodeNotFound
    case alreadyMember
    case invalidGroupData
    case groupNotFound
    case notGroupMember
    case cannotLeaveOnlyMember
    case unknown

    var errorDescription: String? {
        switch self {
        case .userNotSignedIn:
            return "לא נמצא משתמש מחובר."

        case .missingDisplayName:
            return "לא נמצא שם תצוגה עבור המשתמש."

        case .invalidGroupName:
            return "שם הקבוצה חייב להכיל בין 1 ל־60 תווים."

        case .couldNotGenerateGroupID:
            return "לא ניתן ליצור מזהה לקבוצה."

        case .couldNotGenerateJoinCode:
            return "לא ניתן ליצור קוד הצטרפות לקבוצה."

        case .invalidJoinCode:
            return "קוד ההצטרפות חייב להכיל 6 תווים תקינים."

        case .joinCodeNotFound:
            return "לא נמצאה קבוצה עם קוד ההצטרפות הזה."

        case .alreadyMember:
            return "כבר הצטרפת לקבוצה הזאת."

        case .invalidGroupData:
            return "נתוני הקבוצה שהתקבלו אינם תקינים."

        case .groupNotFound:
            return "הקבוצה אינה קיימת יותר."

        case .notGroupMember:
            return "המשתמש אינו חבר בקבוצה הזאת."

        case .cannotLeaveOnlyMember:
            return "לא ניתן לעזוב משום שאת החברה היחידה בקבוצה. כדי להסיר אותה, יש לבחור במחיקת הקבוצה."

        case .unknown:
            return "אירעה שגיאה לא צפויה. נסו שוב."
        }
    }
}

final class GroupService {

    // MARK: - Singleton

    static let shared = GroupService()

    // MARK: - Firebase

    private let auth: Auth
    private let databaseReference: DatabaseReference

    // MARK: - Join Code

    private let joinCodeLength = 6

    private let joinCodeCharacters =
        Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    // MARK: - Groups Observation

    private var userGroupsReference:
        DatabaseReference?

    private var userGroupsHandle:
        DatabaseHandle?

    private var groupObserverHandles:
        [String: DatabaseHandle] = [:]

    private var observedGroups:
        [String: Group] = [:]

    private var groupsUpdateHandler:
        ((Result<[Group], Error>) -> Void)?

    // MARK: - Initialization

    private init() {
        auth = Auth.auth()

        databaseReference =
            Database.database().reference()
    }

    // MARK: - Observe Groups

    func observeCurrentUserGroups(
        completion:
            @escaping (Result<[Group], Error>) -> Void
    ) {
        stopObservingGroups()

        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(
                    GroupServiceError.userNotSignedIn
                ),
                completion: completion
            )

            return
        }

        groupsUpdateHandler = completion
        observedGroups = [:]

        let reference =
            databaseReference
                .child("userGroups")
                .child(currentUser.uid)

        userGroupsReference = reference

        userGroupsHandle = reference.observe(
            .value,
            with: { [weak self] snapshot in
                guard let self else {
                    return
                }

                var groupIDs = Set<String>()

                for child in snapshot.children {
                    guard
                        let childSnapshot =
                            child as? DataSnapshot
                    else {
                        continue
                    }

                    groupIDs.insert(
                        childSnapshot.key
                    )
                }

                self.synchronizeGroupObservers(
                    with: groupIDs
                )
            },
            withCancel: { [weak self] error in
                self?.sendGroupsResult(
                    .failure(error)
                )
            }
        )
    }

    func stopObservingGroups() {
        if
            let userGroupsReference,
            let userGroupsHandle {

            userGroupsReference.removeObserver(
                withHandle: userGroupsHandle
            )
        }

        for (
            groupID,
            observerHandle
        ) in groupObserverHandles {

            databaseReference
                .child("groups")
                .child(groupID)
                .removeObserver(
                    withHandle: observerHandle
                )
        }

        userGroupsReference = nil
        userGroupsHandle = nil

        groupObserverHandles.removeAll()
        observedGroups.removeAll()

        groupsUpdateHandler = nil
    }

    private func synchronizeGroupObservers(
        with groupIDs: Set<String>
    ) {
        let currentlyObservedGroupIDs =
            Set(groupObserverHandles.keys)

        let removedGroupIDs =
            currentlyObservedGroupIDs
                .subtracting(groupIDs)

        let newGroupIDs =
            groupIDs.subtracting(
                currentlyObservedGroupIDs
            )

        for groupID in removedGroupIDs {
            removeGroupObserver(
                for: groupID
            )

            observedGroups.removeValue(
                forKey: groupID
            )
        }

        if groupIDs.isEmpty {
            sendCurrentGroups()
            return
        }

        for groupID in newGroupIDs {
            addGroupObserver(
                for: groupID
            )
        }

        if newGroupIDs.isEmpty {
            sendCurrentGroups()
        }
    }

    private func addGroupObserver(
        for groupID: String
    ) {
        let groupReference =
            databaseReference
                .child("groups")
                .child(groupID)

        let observerHandle =
            groupReference.observe(
                .value,
                with: { [weak self] snapshot in
                    guard let self else {
                        return
                    }

                    guard snapshot.exists() else {
                        self.observedGroups
                            .removeValue(
                                forKey: groupID
                            )

                        self.sendCurrentGroups()
                        return
                    }

                    guard
                        let group =
                            self.createGroupModel(
                                from: snapshot
                            )
                    else {
                        self.sendGroupsResult(
                            .failure(
                                GroupServiceError
                                    .invalidGroupData
                            )
                        )

                        return
                    }

                    self.observedGroups[groupID] =
                        group

                    self.sendCurrentGroups()
                },
                withCancel: { [weak self] error in
                    self?.sendGroupsResult(
                        .failure(error)
                    )
                }
            )

        groupObserverHandles[groupID] =
            observerHandle
    }

    private func removeGroupObserver(
        for groupID: String
    ) {
        guard
            let observerHandle =
                groupObserverHandles[groupID]
        else {
            return
        }

        databaseReference
            .child("groups")
            .child(groupID)
            .removeObserver(
                withHandle: observerHandle
            )

        groupObserverHandles.removeValue(
            forKey: groupID
        )
    }

    private func sendCurrentGroups() {
        let sortedGroups =
            observedGroups
                .values
                .sorted { firstGroup, secondGroup in
                    if firstGroup.createdAt ==
                        secondGroup.createdAt {

                        return firstGroup.name
                            .localizedCompare(
                                secondGroup.name
                            ) == .orderedAscending
                    }

                    return firstGroup.createdAt >
                        secondGroup.createdAt
                }

        sendGroupsResult(
            .success(sortedGroups)
        )
    }

    private func sendGroupsResult(
        _ result: Result<[Group], Error>
    ) {
        guard let groupsUpdateHandler else {
            return
        }

        completeOnMain(
            result,
            completion: groupsUpdateHandler
        )
    }

    // MARK: - Create Group

    func createGroup(
        name: String,
        completion:
            @escaping (Result<Group, Error>) -> Void
    ) {
        let trimmedGroupName =
            name.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        guard
            !trimmedGroupName.isEmpty,
            trimmedGroupName.count <= 60
        else {
            completeOnMain(
                .failure(
                    GroupServiceError.invalidGroupName
                ),
                completion: completion
            )

            return
        }

        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(
                    GroupServiceError.userNotSignedIn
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
                    GroupServiceError.missingDisplayName
                ),
                completion: completion
            )

            return
        }

        guard
            let groupID =
                databaseReference
                    .child("groups")
                    .childByAutoId()
                    .key
        else {
            completeOnMain(
                .failure(
                    GroupServiceError
                        .couldNotGenerateGroupID
                ),
                completion: completion
            )

            return
        }

        generateAvailableJoinCode(
            attemptsRemaining: 10
        ) { [weak self] result in
            guard let self else {
                completion(
                    .failure(
                        GroupServiceError.unknown
                    )
                )

                return
            }

            switch result {
            case .success(let joinCode):
                self.saveGroup(
                    groupID: groupID,
                    groupName: trimmedGroupName,
                    joinCode: joinCode,
                    userID: currentUser.uid,
                    displayName: displayName,
                    completion: completion
                )

            case .failure(let error):
                self.completeOnMain(
                    .failure(error),
                    completion: completion
                )
            }
        }
    }

    // MARK: - Join Group

    func joinGroup(
        withCode code: String,
        completion:
            @escaping (Result<Void, Error>) -> Void
    ) {
        let normalizedCode =
            code.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            .uppercased()

        guard isValidJoinCode(normalizedCode) else {
            completeOnMain(
                .failure(
                    GroupServiceError.invalidJoinCode
                ),
                completion: completion
            )

            return
        }

        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(
                    GroupServiceError.userNotSignedIn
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
                    GroupServiceError.missingDisplayName
                ),
                completion: completion
            )

            return
        }

        let joinCodeReference =
            databaseReference
                .child("joinCodes")
                .child(normalizedCode)

        joinCodeReference.observeSingleEvent(
            of: .value,
            with: { [weak self] snapshot in
                guard let self else {
                    completion(
                        .failure(
                            GroupServiceError.unknown
                        )
                    )

                    return
                }

                guard
                    snapshot.exists(),
                    let groupID =
                        snapshot.value as? String,
                    !groupID.isEmpty
                else {
                    self.completeOnMain(
                        .failure(
                            GroupServiceError
                                .joinCodeNotFound
                        ),
                        completion: completion
                    )

                    return
                }

                self.checkExistingMembership(
                    groupID: groupID,
                    userID: currentUser.uid
                ) { result in
                    switch result {
                    case .success(let isAlreadyMember):
                        guard !isAlreadyMember else {
                            self.completeOnMain(
                                .failure(
                                    GroupServiceError
                                        .alreadyMember
                                ),
                                completion: completion
                            )

                            return
                        }

                        self.saveGroupMembership(
                            groupID: groupID,
                            userID: currentUser.uid,
                            displayName: displayName,
                            completion: completion
                        )

                    case .failure(let error):
                        self.completeOnMain(
                            .failure(error),
                            completion: completion
                        )
                    }
                }
            },
            withCancel: { [weak self] error in
                self?.completeOnMain(
                    .failure(error),
                    completion: completion
                )
            }
        )
    }

    private func checkExistingMembership(
        groupID: String,
        userID: String,
        completion:
            @escaping (Result<Bool, Error>) -> Void
    ) {
        let membershipReference =
            databaseReference
                .child("userGroups")
                .child(userID)
                .child(groupID)

        membershipReference.observeSingleEvent(
            of: .value,
            with: { snapshot in
                completion(
                    .success(snapshot.exists())
                )
            },
            withCancel: { error in
                completion(
                    .failure(error)
                )
            }
        )
    }

    private func saveGroupMembership(
        groupID: String,
        userID: String,
        displayName: String,
        completion:
            @escaping (Result<Void, Error>) -> Void
    ) {
        let serverTimestamp =
            ServerValue.timestamp()

        let userGroupData: [String: Any] = [
            "joinedAt": serverTimestamp
        ]

        let groupMemberData: [String: Any] = [
            "displayName": displayName,
            "joinedAt": serverTimestamp
        ]

        let updates: [String: Any] = [
            "userGroups/\(userID)/\(groupID)":
                userGroupData,

            "groupMembers/\(groupID)/\(userID)":
                groupMemberData
        ]

        databaseReference.updateChildValues(
            updates
        ) { [weak self] error, _ in
            guard let self else {
                completion(
                    .failure(
                        GroupServiceError.unknown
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

    // MARK: - Leave Group

    func leaveGroup(
        _ group: Group,
        completion:
            @escaping (Result<Void, Error>) -> Void
    ) {
        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(
                    GroupServiceError.userNotSignedIn
                ),
                completion: completion
            )

            return
        }

        let membersReference =
            databaseReference
                .child("groupMembers")
                .child(group.id)

        membersReference.observeSingleEvent(
            of: .value,
            with: { [weak self] snapshot in
                guard let self else {
                    completion(
                        .failure(
                            GroupServiceError.unknown
                        )
                    )

                    return
                }

                guard snapshot.exists() else {
                    self.completeOnMain(
                        .failure(
                            GroupServiceError.groupNotFound
                        ),
                        completion: completion
                    )

                    return
                }

                guard
                    snapshot
                        .childSnapshot(
                            forPath: currentUser.uid
                        )
                        .exists()
                else {
                    self.completeOnMain(
                        .failure(
                            GroupServiceError.notGroupMember
                        ),
                        completion: completion
                    )

                    return
                }

                guard snapshot.childrenCount > 1 else {
                    self.completeOnMain(
                        .failure(
                            GroupServiceError
                                .cannotLeaveOnlyMember
                        ),
                        completion: completion
                    )

                    return
                }

                let updates: [String: Any] = [
                    "userGroups/\(currentUser.uid)/\(group.id)":
                        NSNull(),

                    "groupMembers/\(group.id)/\(currentUser.uid)":
                        NSNull()
                ]

                self.databaseReference
                    .updateChildValues(
                        updates
                    ) { error, _ in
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
            },
            withCancel: { [weak self] error in
                self?.completeOnMain(
                    .failure(error),
                    completion: completion
                )
            }
        )
    }

    // MARK: - Delete Group

    func deleteGroup(
        _ group: Group,
        completion:
            @escaping (Result<Void, Error>) -> Void
    ) {
        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(
                    GroupServiceError.userNotSignedIn
                ),
                completion: completion
            )

            return
        }

        let membersReference =
            databaseReference
                .child("groupMembers")
                .child(group.id)

        membersReference.observeSingleEvent(
            of: .value,
            with: { [weak self] snapshot in
                guard let self else {
                    completion(
                        .failure(
                            GroupServiceError.unknown
                        )
                    )

                    return
                }

                guard snapshot.exists() else {
                    self.completeOnMain(
                        .failure(
                            GroupServiceError.groupNotFound
                        ),
                        completion: completion
                    )

                    return
                }

                guard
                    snapshot
                        .childSnapshot(
                            forPath: currentUser.uid
                        )
                        .exists()
                else {
                    self.completeOnMain(
                        .failure(
                            GroupServiceError.notGroupMember
                        ),
                        completion: completion
                    )

                    return
                }

                let memberIDs =
                    self.childKeys(
                        from: snapshot
                    )

                self.loadGroupContentIDs(
                    groupID: group.id
                ) { result in
                    switch result {
                    case .success(
                        let contentIDs
                    ):
                        self.deleteGroupExperiences(
                            groupID: group.id,
                            experienceIDs:
                                contentIDs
                                    .experienceIDs
                        ) { result in
                            switch result {
                            case .success:
                                self.deleteGroupNotes(
                                    groupID:
                                        group.id,
                                    noteExperienceIDs:
                                        contentIDs
                                            .noteExperienceIDs
                                ) { result in
                                    switch result {
                                    case .success:
                                        self.deleteGroupMetadata(
                                            group:
                                                group,
                                            memberIDs:
                                                memberIDs,
                                            completion:
                                                completion
                                        )

                                    case .failure(
                                        let error
                                    ):
                                        self.completeOnMain(
                                            .failure(
                                                error
                                            ),
                                            completion:
                                                completion
                                        )
                                    }
                                }

                            case .failure(let error):
                                self.completeOnMain(
                                    .failure(error),
                                    completion:
                                        completion
                                )
                            }
                        }

                    case .failure(let error):
                        self.completeOnMain(
                            .failure(error),
                            completion: completion
                        )
                    }
                }
            },
            withCancel: { [weak self] error in
                self?.completeOnMain(
                    .failure(error),
                    completion: completion
                )
            }
        )
    }

    private func loadGroupContentIDs(
        groupID: String,
        completion:
            @escaping (
                Result<
                    (
                        experienceIDs: [String],
                        noteExperienceIDs: [String]
                    ),
                    Error
                >
            ) -> Void
    ) {
        databaseReference
            .child("experiences")
            .child(groupID)
            .observeSingleEvent(
                of: .value,
                with: { [weak self] experiencesSnapshot in
                    guard let self else {
                        completion(
                            .failure(
                                GroupServiceError.unknown
                            )
                        )

                        return
                    }

                    let experienceIDs =
                        self.childKeys(
                            from:
                                experiencesSnapshot
                        )

                    self.databaseReference
                        .child("notes")
                        .child(groupID)
                        .observeSingleEvent(
                            of: .value,
                            with: { [weak self] notesSnapshot in
                                guard let self else {
                                    completion(
                                        .failure(
                                            GroupServiceError
                                                .unknown
                                        )
                                    )

                                    return
                                }

                                let noteExperienceIDs =
                                    self.childKeys(
                                        from:
                                            notesSnapshot
                                    )

                                completion(
                                    .success(
                                        (
                                            experienceIDs:
                                                experienceIDs,
                                            noteExperienceIDs:
                                                noteExperienceIDs
                                        )
                                    )
                                )
                            },
                            withCancel: { error in
                                completion(
                                    .failure(error)
                                )
                            }
                        )
                },
                withCancel: { error in
                    completion(
                        .failure(error)
                    )
                }
            )
    }

    private func deleteGroupExperiences(
        groupID: String,
        experienceIDs: [String],
        completion:
            @escaping (Result<Void, Error>) -> Void
    ) {
        let uniqueExperienceIDs =
            Set(experienceIDs)

        guard !uniqueExperienceIDs.isEmpty else {
            completion(
                .success(())
            )

            return
        }

        var updates: [String: Any] = [:]

        for experienceID
            in uniqueExperienceIDs {

            updates[
                "experiences/\(groupID)/\(experienceID)"
            ] = NSNull()
        }

        databaseReference.updateChildValues(
            updates
        ) { error, _ in
            if let error {
                completion(
                    .failure(error)
                )

                return
            }

            completion(
                .success(())
            )
        }
    }

    private func deleteGroupNotes(
        groupID: String,
        noteExperienceIDs: [String],
        completion:
            @escaping (Result<Void, Error>) -> Void
    ) {
        let uniqueNoteExperienceIDs =
            Set(noteExperienceIDs)

        guard
            !uniqueNoteExperienceIDs.isEmpty
        else {
            completion(
                .success(())
            )

            return
        }

        var updates: [String: Any] = [:]

        for experienceID
            in uniqueNoteExperienceIDs {

            updates[
                "notes/\(groupID)/\(experienceID)"
            ] = NSNull()
        }

        databaseReference.updateChildValues(
            updates
        ) { error, _ in
            if let error {
                completion(
                    .failure(error)
                )

                return
            }

            completion(
                .success(())
            )
        }
    }

    private func deleteGroupMetadata(
        group: Group,
        memberIDs: [String],
        completion:
            @escaping (Result<Void, Error>) -> Void
    ) {
        var updates: [String: Any] = [
            "groups/\(group.id)":
                NSNull()
        ]

        if !group.joinCode.isEmpty {
            updates[
                "joinCodes/\(group.joinCode)"
            ] = NSNull()
        }

        for memberID in Set(memberIDs) {
            updates[
                "userGroups/\(memberID)/\(group.id)"
            ] = NSNull()

            updates[
                "groupMembers/\(group.id)/\(memberID)"
            ] = NSNull()
        }

        databaseReference.updateChildValues(
            updates
        ) { [weak self] error, _ in
            guard let self else {
                completion(
                    .failure(
                        GroupServiceError.unknown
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

    private func childKeys(
        from snapshot: DataSnapshot
    ) -> [String] {
        var keys: [String] = []

        for child in snapshot.children {
            guard
                let childSnapshot =
                    child as? DataSnapshot
            else {
                continue
            }

            keys.append(
                childSnapshot.key
            )
        }

        return keys
    }

    // MARK: - Join Code Helpers

    private func generateAvailableJoinCode(
        attemptsRemaining: Int,
        completion:
            @escaping (Result<String, Error>) -> Void
    ) {
        guard attemptsRemaining > 0 else {
            completion(
                .failure(
                    GroupServiceError
                        .couldNotGenerateJoinCode
                )
            )

            return
        }

        let joinCode =
            generateRandomJoinCode()

        let joinCodeReference =
            databaseReference
                .child("joinCodes")
                .child(joinCode)

        joinCodeReference.observeSingleEvent(
            of: .value,
            with: { [weak self] snapshot in
                guard let self else {
                    completion(
                        .failure(
                            GroupServiceError.unknown
                        )
                    )

                    return
                }

                if snapshot.exists() {
                    self.generateAvailableJoinCode(
                        attemptsRemaining:
                            attemptsRemaining - 1,
                        completion: completion
                    )
                } else {
                    completion(
                        .success(joinCode)
                    )
                }
            },
            withCancel: { error in
                completion(
                    .failure(error)
                )
            }
        )
    }

    private func generateRandomJoinCode() -> String {
        String(
            (0..<joinCodeLength).compactMap { _ in
                joinCodeCharacters.randomElement()
            }
        )
    }

    private func isValidJoinCode(
        _ joinCode: String
    ) -> Bool {
        guard joinCode.count == joinCodeLength else {
            return false
        }

        return joinCode.allSatisfy {
            joinCodeCharacters.contains($0)
        }
    }

    // MARK: - Save Group

    private func saveGroup(
        groupID: String,
        groupName: String,
        joinCode: String,
        userID: String,
        displayName: String,
        completion:
            @escaping (Result<Group, Error>) -> Void
    ) {
        let serverTimestamp =
            ServerValue.timestamp()

        let groupData: [String: Any] = [
            "name": groupName,
            "joinCode": joinCode,
            "createdBy": userID,
            "createdAt": serverTimestamp,
            "counts": [
                "unscheduled": 0,
                "scheduled": 0,
                "completed": 0
            ]
        ]

        let userGroupData: [String: Any] = [
            "joinedAt": serverTimestamp
        ]

        let groupMemberData: [String: Any] = [
            "displayName": displayName,
            "joinedAt": serverTimestamp
        ]

        let updates: [String: Any] = [
            "groups/\(groupID)":
                groupData,

            "userGroups/\(userID)/\(groupID)":
                userGroupData,

            "groupMembers/\(groupID)/\(userID)":
                groupMemberData,

            "joinCodes/\(joinCode)":
                groupID
        ]

        databaseReference.updateChildValues(
            updates
        ) { [weak self] error, _ in
            guard let self else {
                completion(
                    .failure(
                        GroupServiceError.unknown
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

            let createdGroup = Group(
                id: groupID,
                name: groupName,
                joinCode: joinCode,
                createdBy: userID,
                createdAt: Date(),
                unscheduledCount: 0,
                scheduledCount: 0,
                completedCount: 0
            )

            self.completeOnMain(
                .success(createdGroup),
                completion: completion
            )
        }
    }

    // MARK: - Mapping

    private func createGroupModel(
        from snapshot: DataSnapshot
    ) -> Group? {
        guard
            let groupData =
                snapshot.value as? [String: Any],

            let name =
                groupData["name"] as? String,

            let joinCode =
                groupData["joinCode"] as? String,

            let createdBy =
                groupData["createdBy"] as? String,

            let createdAtMilliseconds =
                numberValue(
                    from: groupData["createdAt"]
                ),

            let countsData =
                groupData["counts"]
                    as? [String: Any],

            let unscheduledCount =
                integerValue(
                    from:
                        countsData["unscheduled"]
                ),

            let scheduledCount =
                integerValue(
                    from:
                        countsData["scheduled"]
                ),

            let completedCount =
                integerValue(
                    from:
                        countsData["completed"]
                )
        else {
            return nil
        }

        let createdAt =
            Date(
                timeIntervalSince1970:
                    createdAtMilliseconds / 1000
            )

        return Group(
            id: snapshot.key,
            name: name,
            joinCode: joinCode,
            createdBy: createdBy,
            createdAt: createdAt,
            unscheduledCount: unscheduledCount,
            scheduledCount: scheduledCount,
            completedCount: completedCount
        )
    }

    // MARK: - User Helpers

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

    // MARK: - Value Helpers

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

        return nil
    }

    private func integerValue(
        from value: Any?
    ) -> Int? {
        if let number = value as? NSNumber {
            return number.intValue
        }

        if let integerValue = value as? Int {
            return integerValue
        }

        if let doubleValue = value as? Double {
            return Int(doubleValue)
        }

        return nil
    }

    // MARK: - Completion

    private func completeOnMain<Value>(
        _ result: Result<Value, Error>,
        completion:
            @escaping (Result<Value, Error>) -> Void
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
