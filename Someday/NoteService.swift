import Foundation
import FirebaseAuth
import FirebaseDatabase

enum NoteServiceError: LocalizedError {

    case userNotSignedIn
    case missingDisplayName
    case missingGroup
    case missingExperience
    case invalidText
    case couldNotGenerateNoteID
    case notNoteOwner
    case invalidNoteData
    case unknown

    var errorDescription: String? {
        switch self {
        case .userNotSignedIn:
            return NSLocalizedString(
                "note_error_user_not_signed_in",
                tableName: nil,
                bundle: .main,
                value: "No signed-in user was found.",
                comment:
                    "Error message when the user is not signed in."
            )

        case .missingDisplayName:
            return NSLocalizedString(
                "note_error_missing_display_name",
                tableName: nil,
                bundle: .main,
                value:
                    "No display name was found for the user.",
                comment:
                    "Error message when the user's display name is missing."
            )

        case .missingGroup:
            return NSLocalizedString(
                "note_error_missing_group",
                tableName: nil,
                bundle: .main,
                value:
                    "The group associated with the note was not found.",
                comment:
                    "Error message when the note's group ID is missing."
            )

        case .missingExperience:
            return NSLocalizedString(
                "note_error_missing_experience",
                tableName: nil,
                bundle: .main,
                value:
                    "The experience associated with the note was not found.",
                comment:
                    "Error message when the experience is missing."
            )

        case .invalidText:
            return NSLocalizedString(
                "note_error_invalid_text",
                tableName: nil,
                bundle: .main,
                value:
                    "The note must contain between 1 and 1,000 characters.",
                comment:
                    "Error message when the note text is invalid."
            )

        case .couldNotGenerateNoteID:
            return NSLocalizedString(
                "note_error_generate_id",
                tableName: nil,
                bundle: .main,
                value:
                    "Could not create a note identifier.",
                comment:
                    "Error message when a note ID could not be generated."
            )

        case .notNoteOwner:
            return NSLocalizedString(
                "note_error_not_owner",
                tableName: nil,
                bundle: .main,
                value:
                    "You can only edit or delete notes you created.",
                comment:
                    "Error message displayed when the user tries to edit or delete a note that is not theirs."
            )

        case .invalidNoteData:
            return NSLocalizedString(
                "note_error_invalid_data",
                tableName: nil,
                bundle: .main,
                value:
                    "The received note data is invalid.",
                comment:
                    "Error message when the note data is invalid."
            )

        case .unknown:
            return NSLocalizedString(
                "common_unexpected_error",
                tableName: nil,
                bundle: .main,
                value:
                    "An unexpected error occurred. Please try again.",
                comment:
                    "A generic error message."
            )
        }
    }
}

final class NoteService {

    // MARK: - Singleton

    static let shared = NoteService()

    // MARK: - Firebase

    private let auth: Auth
    private let databaseReference: DatabaseReference

    // MARK: - Observation

    private var notesReference: DatabaseReference?
    private var notesHandle: DatabaseHandle?

    // MARK: - Initialization

    private init() {
        auth = Auth.auth()
        databaseReference = Database.database().reference()
    }

    // MARK: - Observe Notes

    func observeNotes(
        groupID: String,
        experienceID: String,
        completion: @escaping (
            Result<[ExperienceNote], Error>
        ) -> Void
    ) {
        stopObservingNotes()

        guard !groupID.isEmpty else {
            completeOnMain(
                .failure(NoteServiceError.missingGroup),
                completion: completion
            )

            return
        }

        guard !experienceID.isEmpty else {
            completeOnMain(
                .failure(NoteServiceError.missingExperience),
                completion: completion
            )

            return
        }

        guard auth.currentUser != nil else {
            completeOnMain(
                .failure(NoteServiceError.userNotSignedIn),
                completion: completion
            )

            return
        }

        let reference = databaseReference
            .child("notes")
            .child(groupID)
            .child(experienceID)

        notesReference = reference

        notesHandle = reference.observe(
            .value,
            with: { [weak self] snapshot in
                guard let self else {
                    return
                }

                var loadedNotes: [ExperienceNote] = []

                for child in snapshot.children {
                    guard
                        let childSnapshot = child as? DataSnapshot,
                        let note = self.createNoteModel(
                            from: childSnapshot
                        )
                    else {
                        self.completeOnMain(
                            .failure(
                                NoteServiceError.invalidNoteData
                            ),
                            completion: completion
                        )

                        return
                    }

                    loadedNotes.append(note)
                }

                loadedNotes.sort {
                    firstNote,
                    secondNote in

                    firstNote.createdAt <
                        secondNote.createdAt
                }

                self.completeOnMain(
                    .success(loadedNotes),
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

    func stopObservingNotes() {
        if
            let notesReference,
            let notesHandle {

            notesReference.removeObserver(
                withHandle: notesHandle
            )
        }

        notesReference = nil
        notesHandle = nil
    }

    // MARK: - Add Note

    func addNote(
        groupID: String,
        experienceID: String,
        text: String,
        completion: @escaping (
            Result<ExperienceNote, Error>
        ) -> Void
    ) {
        let trimmedText = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard
            !trimmedText.isEmpty,
            trimmedText.count <= 1000
        else {
            completeOnMain(
                .failure(NoteServiceError.invalidText),
                completion: completion
            )

            return
        }

        guard !groupID.isEmpty else {
            completeOnMain(
                .failure(NoteServiceError.missingGroup),
                completion: completion
            )

            return
        }

        guard !experienceID.isEmpty else {
            completeOnMain(
                .failure(NoteServiceError.missingExperience),
                completion: completion
            )

            return
        }

        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(NoteServiceError.userNotSignedIn),
                completion: completion
            )

            return
        }

        guard
            let displayName = validatedDisplayName(
                from: currentUser
            )
        else {
            completeOnMain(
                .failure(NoteServiceError.missingDisplayName),
                completion: completion
            )

            return
        }

        let noteReference = databaseReference
            .child("notes")
            .child(groupID)
            .child(experienceID)
            .childByAutoId()

        guard let noteID = noteReference.key else {
            completeOnMain(
                .failure(
                    NoteServiceError.couldNotGenerateNoteID
                ),
                completion: completion
            )

            return
        }

        let noteData: [String: Any] = [
            "userId": currentUser.uid,
            "userName": displayName,
            "text": trimmedText,
            "createdAt": ServerValue.timestamp(),
            "updatedAt": ServerValue.timestamp()
        ]

        noteReference.setValue(
            noteData
        ) { [weak self] error, _ in
            guard let self else {
                completion(
                    .failure(NoteServiceError.unknown)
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

            let currentDate = Date()

            let createdNote = ExperienceNote(
                id: noteID,
                userID: currentUser.uid,
                userName: displayName,
                text: trimmedText,
                createdAt: currentDate,
                updatedAt: currentDate
            )

            self.completeOnMain(
                .success(createdNote),
                completion: completion
            )
        }
    }

    // MARK: - Update Note

    func updateNote(
        _ note: ExperienceNote,
        groupID: String,
        experienceID: String,
        newText: String,
        completion: @escaping (
            Result<ExperienceNote, Error>
        ) -> Void
    ) {
        let trimmedText = newText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard
            !trimmedText.isEmpty,
            trimmedText.count <= 1000
        else {
            completeOnMain(
                .failure(NoteServiceError.invalidText),
                completion: completion
            )

            return
        }

        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(NoteServiceError.userNotSignedIn),
                completion: completion
            )

            return
        }

        guard currentUser.uid == note.userID else {
            completeOnMain(
                .failure(NoteServiceError.notNoteOwner),
                completion: completion
            )

            return
        }

        guard
            !groupID.isEmpty,
            !experienceID.isEmpty,
            !note.id.isEmpty
        else {
            completeOnMain(
                .failure(NoteServiceError.invalidNoteData),
                completion: completion
            )

            return
        }

        let noteReference = databaseReference
            .child("notes")
            .child(groupID)
            .child(experienceID)
            .child(note.id)

        let updates: [String: Any] = [
            "text": trimmedText,
            "updatedAt": ServerValue.timestamp()
        ]

        noteReference.updateChildValues(
            updates
        ) { [weak self] error, _ in
            guard let self else {
                completion(
                    .failure(NoteServiceError.unknown)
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

            var updatedNote = note

            updatedNote.text = trimmedText
            updatedNote.updatedAt = Date()

            self.completeOnMain(
                .success(updatedNote),
                completion: completion
            )
        }
    }

    // MARK: - Delete Note

    func deleteNote(
        _ note: ExperienceNote,
        groupID: String,
        experienceID: String,
        completion: @escaping (
            Result<Void, Error>
        ) -> Void
    ) {
        guard let currentUser = auth.currentUser else {
            completeOnMain(
                .failure(NoteServiceError.userNotSignedIn),
                completion: completion
            )

            return
        }

        guard currentUser.uid == note.userID else {
            completeOnMain(
                .failure(NoteServiceError.notNoteOwner),
                completion: completion
            )

            return
        }

        guard
            !groupID.isEmpty,
            !experienceID.isEmpty,
            !note.id.isEmpty
        else {
            completeOnMain(
                .failure(NoteServiceError.invalidNoteData),
                completion: completion
            )

            return
        }

        let noteReference = databaseReference
            .child("notes")
            .child(groupID)
            .child(experienceID)
            .child(note.id)

        noteReference.removeValue {
            [weak self] error, _ in

            guard let self else {
                completion(
                    .failure(NoteServiceError.unknown)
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

    // MARK: - Mapping

    private func createNoteModel(
        from snapshot: DataSnapshot
    ) -> ExperienceNote? {
        guard
            let data = snapshot.value as? [String: Any],
            let userID = data["userId"] as? String,
            let userName = data["userName"] as? String,
            let text = data["text"] as? String,
            let createdAt = dateValue(
                from: data["createdAt"]
            )
        else {
            return nil
        }

        let updatedAt =
            dateValue(from: data["updatedAt"])
            ?? createdAt

        return ExperienceNote(
            id: snapshot.key,
            userID: userID,
            userName: userName,
            text: text,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    // MARK: - Helpers

    private func validatedDisplayName(
        from user: User
    ) -> String? {
        let displayName = user.displayName?
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            ) ?? ""

        return displayName.isEmpty
            ? nil
            : displayName
    }

    private func dateValue(
        from value: Any?
    ) -> Date? {
        guard
            let number = numberValue(
                from: value
            )
        else {
            return nil
        }

        return Date(
            timeIntervalSince1970:
                number / 1000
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

        if let integer64Value = value as? Int64 {
            return Double(integer64Value)
        }

        return nil
    }

    private func completeOnMain<Value>(
        _ result: Result<Value, Error>,
        completion: @escaping (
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
