import Foundation
import FirebaseAuth
import FirebaseDatabase

enum AuthenticationServiceError: LocalizedError {

    case emailAlreadyInUse
    case invalidEmail
    case weakPassword
    case invalidCredentials
    case userDisabled
    case tooManyRequests
    case networkError
    case providerNotEnabled
    case profileSaveFailed
    case unknown

    var errorDescription: String? {
        switch self {
        case .emailAlreadyInUse:
            return "כבר קיים חשבון עם כתובת האימייל הזאת."

        case .invalidEmail:
            return "כתובת האימייל אינה תקינה."

        case .weakPassword:
            return "הסיסמה חלשה מדי. יש לבחור סיסמה חזקה יותר."

        case .invalidCredentials:
            return "כתובת האימייל או הסיסמה אינם נכונים."

        case .userDisabled:
            return "החשבון הזה הושבת."

        case .tooManyRequests:
            return "בוצעו יותר מדי ניסיונות. נסו שוב בעוד מספר דקות."

        case .networkError:
            return "לא ניתן להתחבר לשרת. בדקו את החיבור לאינטרנט ונסו שוב."

        case .providerNotEnabled:
            return "התחברות באמצעות אימייל וסיסמה אינה מופעלת בפרויקט Firebase."

        case .profileSaveFailed:
            return "החשבון נוצר, אך אירעה בעיה בשמירת פרטי המשתמש. נסו שוב."

        case .unknown:
            return "אירעה שגיאה לא צפויה. נסו שוב."
        }
    }
}

final class AuthenticationService {

    // MARK: - Shared Instance

    static let shared = AuthenticationService()

    // MARK: - Properties

    private let auth: Auth
    private let usersReference: DatabaseReference

    // MARK: - Initialization

    private init() {
        auth = Auth.auth()

        usersReference = Database
            .database()
            .reference()
            .child("users")
    }

    // MARK: - Registration

    func register(
        displayName: String,
        email: String,
        password: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        auth.createUser(
            withEmail: email,
            password: password
        ) { [weak self] authResult, error in

            guard let self else {
                completion(
                    .failure(
                        AuthenticationServiceError.unknown
                    )
                )
                return
            }

            if let error {
                completion(
                    .failure(
                        self.mapFirebaseAuthError(error)
                    )
                )
                return
            }

            guard let user = authResult?.user else {
                completion(
                    .failure(
                        AuthenticationServiceError.unknown
                    )
                )
                return
            }

            self.updateDisplayName(
                displayName,
                for: user
            ) { result in

                switch result {
                case .success:
                    self.saveUserProfile(
                        user: user,
                        displayName: displayName,
                        email: email,
                        completion: completion
                    )

                case .failure(let error):
                    self.deleteIncompleteUser(
                        user,
                        originalError: error,
                        completion: completion
                    )
                }
            }
        }
    }

    // MARK: - Sign In

    func signIn(
        email: String,
        password: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        auth.signIn(
            withEmail: email,
            password: password
        ) { [weak self] authResult, error in

            guard let self else {
                completion(
                    .failure(
                        AuthenticationServiceError.unknown
                    )
                )
                return
            }

            if let error {
                completion(
                    .failure(
                        self.mapFirebaseAuthError(error)
                    )
                )
                return
            }

            guard authResult?.user != nil else {
                completion(
                    .failure(
                        AuthenticationServiceError.unknown
                    )
                )
                return
            }

            completion(.success(()))
        }
    }

    // MARK: - User Profile

    private func updateDisplayName(
        _ displayName: String,
        for user: User,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let changeRequest =
            user.createProfileChangeRequest()

        changeRequest.displayName = displayName

        changeRequest.commitChanges { error in
            if let error {
                completion(.failure(error))
                return
            }

            completion(.success(()))
        }
    }

    private func saveUserProfile(
        user: User,
        displayName: String,
        email: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let profileData: [String: Any] = [
            "displayName": displayName,
            "email": user.email ?? email,
            "createdAt": ServerValue.timestamp()
        ]

        usersReference
            .child(user.uid)
            .setValue(profileData) { [weak self] error, _ in

                guard let self else {
                    completion(
                        .failure(
                            AuthenticationServiceError.unknown
                        )
                    )
                    return
                }

                if let error {
                    self.deleteIncompleteUser(
                        user,
                        originalError: error,
                        completion: completion
                    )
                    return
                }

                completion(.success(()))
            }
    }

    private func deleteIncompleteUser(
        _ user: User,
        originalError: Error,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        user.delete { _ in
            completion(
                .failure(
                    AuthenticationServiceError.profileSaveFailed
                )
            )
        }
    }

    // MARK: - Error Mapping

    private func mapFirebaseAuthError(
        _ error: Error
    ) -> AuthenticationServiceError {
        let nsError = error as NSError

        guard let errorCode =
            AuthErrorCode(rawValue: nsError.code)
        else {
            return .unknown
        }

        switch errorCode {
        case .emailAlreadyInUse:
            return .emailAlreadyInUse

        case .invalidEmail:
            return .invalidEmail

        case .weakPassword:
            return .weakPassword

        case .invalidCredential,
             .wrongPassword,
             .userNotFound:
            return .invalidCredentials

        case .userDisabled:
            return .userDisabled

        case .tooManyRequests:
            return .tooManyRequests

        case .networkError:
            return .networkError

        case .operationNotAllowed:
            return .providerNotEnabled

        default:
            return .unknown
        }
    }
}
