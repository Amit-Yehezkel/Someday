import UIKit
import FirebaseAuth

class LoginViewController: UIViewController {

    // MARK: - Outlets

    @IBOutlet weak var displayNameTextField: UITextField!
    @IBOutlet weak var emailTextField: UITextField!
    @IBOutlet weak var passwordTextField: UITextField!
    @IBOutlet weak var primaryButton: UIButton!
    @IBOutlet weak var switchModeButton: UIButton!

    // MARK: - Properties

    private var isRegisterMode = false
    private var isRequestInProgress = false
    private var didAutomaticallyOpenGroups = false

    private let authenticationService =
        AuthenticationService.shared

    // MARK: - Life Cycle

    override func viewDidLoad() {
        super.viewDidLoad()

        configureScreen()
        updateScreenForCurrentMode()
    }

    override func viewWillAppear(
        _ animated: Bool
    ) {
        super.viewWillAppear(animated)

        if Auth.auth().currentUser == nil {
            didAutomaticallyOpenGroups = false
        }
    }

    override func viewDidAppear(
        _ animated: Bool
    ) {
        super.viewDidAppear(animated)

        openGroupsIfUserIsAlreadySignedIn()
    }

    // MARK: - Actions

    @IBAction func primaryButtonTapped(
        _ sender: UIButton
    ) {
        guard !isRequestInProgress else {
            return
        }

        view.endEditing(true)

        let email = emailTextField.text?
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            ) ?? ""

        let password =
            passwordTextField.text ?? ""

        let displayName =
            displayNameTextField.text?
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                ) ?? ""

        guard validateInput(
            displayName: displayName,
            email: email,
            password: password
        ) else {
            return
        }

        setLoading(true)

        if isRegisterMode {
            register(
                displayName: displayName,
                email: email,
                password: password
            )
        } else {
            signIn(
                email: email,
                password: password
            )
        }
    }

    @IBAction func switchModeButtonTapped(
        _ sender: UIButton
    ) {
        guard !isRequestInProgress else {
            return
        }

        isRegisterMode.toggle()

        passwordTextField.text = nil

        updateScreenForCurrentMode()
    }

    // MARK: - Authentication

    private func register(
        displayName: String,
        email: String,
        password: String
    ) {
        authenticationService.register(
            displayName: displayName,
            email: email,
            password: password
        ) { [weak self] result in

            guard let self else {
                return
            }

            self.handleAuthenticationResult(
                result
            )
        }
    }

    private func signIn(
        email: String,
        password: String
    ) {
        authenticationService.signIn(
            email: email,
            password: password
        ) { [weak self] result in

            guard let self else {
                return
            }

            self.handleAuthenticationResult(
                result
            )
        }
    }

    private func handleAuthenticationResult(
        _ result: Result<Void, Error>
    ) {
        setLoading(false)

        switch result {
        case .success:
            clearSensitiveFields()

            didAutomaticallyOpenGroups = true

            performSegue(
                withIdentifier: "showGroups",
                sender: nil
            )

        case .failure(let error):
            showAlert(
                title: localizedString(
                    key: "authentication_error_title",
                    fallback: "לא ניתן להמשיך"
                ),
                message: error.localizedDescription
            )
        }
    }

    private func openGroupsIfUserIsAlreadySignedIn() {
        guard
            Auth.auth().currentUser != nil,
            !didAutomaticallyOpenGroups,
            presentedViewController == nil
        else {
            return
        }

        didAutomaticallyOpenGroups = true

        performSegue(
            withIdentifier: "showGroups",
            sender: nil
        )
    }

    // MARK: - Validation

    private func validateInput(
        displayName: String,
        email: String,
        password: String
    ) -> Bool {
        if isRegisterMode {
            guard !displayName.isEmpty else {
                showAlert(
                    title: localizedString(
                        key: "validation_error_title",
                        fallback: "שגיאה"
                    ),
                    message: localizedString(
                        key: "missing_display_name_message",
                        fallback: "יש להזין שם תצוגה."
                    )
                )

                return false
            }

            guard displayName.count <= 50 else {
                showAlert(
                    title: localizedString(
                        key: "validation_error_title",
                        fallback: "שגיאה"
                    ),
                    message: localizedString(
                        key: "display_name_too_long_message",
                        fallback:
                            "שם התצוגה יכול להכיל עד 50 תווים."
                    )
                )

                return false
            }
        }

        guard !email.isEmpty else {
            showAlert(
                title: localizedString(
                    key: "validation_error_title",
                    fallback: "שגיאה"
                ),
                message: localizedString(
                    key: "missing_email_message",
                    fallback:
                        "יש להזין כתובת אימייל."
                )
            )

            return false
        }

        guard isValidEmail(email) else {
            showAlert(
                title: localizedString(
                    key: "validation_error_title",
                    fallback: "שגיאה"
                ),
                message: localizedString(
                    key: "invalid_email_message",
                    fallback:
                        "יש להזין כתובת אימייל תקינה."
                )
            )

            return false
        }

        guard password.count >= 6 else {
            showAlert(
                title: localizedString(
                    key: "validation_error_title",
                    fallback: "שגיאה"
                ),
                message: localizedString(
                    key: "short_password_message",
                    fallback:
                        "הסיסמה חייבת להכיל לפחות 6 תווים."
                )
            )

            return false
        }

        return true
    }

    private func isValidEmail(
        _ email: String
    ) -> Bool {
        let emailPattern =
            #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#

        return email.range(
            of: emailPattern,
            options: [
                .regularExpression,
                .caseInsensitive
            ]
        ) != nil
    }

    // MARK: - Configuration

    private func configureScreen() {
        view.backgroundColor =
            UIColor(named: "AppBackground")

        configureDisplayNameTextField()
        configureEmailTextField()
        configurePasswordTextField()
        configureTapGesture()
    }

    private func configureDisplayNameTextField() {
        displayNameTextField.placeholder =
            localizedString(
                key: "display_name_placeholder",
                fallback: "שם תצוגה"
            )

        displayNameTextField.textContentType =
            .name

        displayNameTextField.textAlignment =
            .natural

        displayNameTextField.returnKeyType =
            .next
    }

    private func configureEmailTextField() {
        emailTextField.placeholder =
            localizedString(
                key: "email_placeholder",
                fallback: "אימייל"
            )

        emailTextField.keyboardType =
            .emailAddress

        emailTextField.textContentType =
            .emailAddress

        emailTextField.autocapitalizationType =
            .none

        emailTextField.autocorrectionType =
            .no

        emailTextField.textAlignment =
            .natural

        emailTextField.returnKeyType =
            .next
    }

    private func configurePasswordTextField() {
        passwordTextField.placeholder =
            localizedString(
                key: "password_placeholder",
                fallback: "סיסמה"
            )

        passwordTextField.isSecureTextEntry =
            true

        passwordTextField.autocapitalizationType =
            .none

        passwordTextField.autocorrectionType =
            .no

        passwordTextField.textAlignment =
            .natural

        passwordTextField.returnKeyType =
            .done
    }

    private func configureTapGesture() {
        let tapGesture =
            UITapGestureRecognizer(
                target: self,
                action: #selector(
                    dismissKeyboard
                )
            )

        tapGesture.cancelsTouchesInView =
            false

        view.addGestureRecognizer(
            tapGesture
        )
    }

    private func updateScreenForCurrentMode() {
        displayNameTextField.isHidden =
            !isRegisterMode

        if isRegisterMode {
            updateButtonTitle(
                primaryButton,
                title: localizedString(
                    key: "register_button",
                    fallback: "הרשמה"
                )
            )

            updateButtonTitle(
                switchModeButton,
                title: localizedString(
                    key: "existing_account_button",
                    fallback:
                        "כבר יש לי חשבון"
                )
            )

            passwordTextField.textContentType =
                .newPassword
        } else {
            updateButtonTitle(
                primaryButton,
                title: localizedString(
                    key: "login_button",
                    fallback: "התחברות"
                )
            )

            updateButtonTitle(
                switchModeButton,
                title: localizedString(
                    key: "create_account_button",
                    fallback:
                        "יצירת חשבון חדש"
                )
            )

            passwordTextField.textContentType =
                .password
        }
    }

    private func setLoading(
        _ isLoading: Bool
    ) {
        isRequestInProgress = isLoading

        displayNameTextField.isEnabled =
            !isLoading

        emailTextField.isEnabled =
            !isLoading

        passwordTextField.isEnabled =
            !isLoading

        primaryButton.isEnabled =
            !isLoading

        switchModeButton.isEnabled =
            !isLoading

        if var configuration =
            primaryButton.configuration {

            configuration.showsActivityIndicator =
                isLoading

            primaryButton.configuration =
                configuration
        }
    }

    private func updateButtonTitle(
        _ button: UIButton,
        title: String
    ) {
        if var configuration =
            button.configuration {

            configuration.title = title
            button.configuration =
                configuration
        } else {
            button.setTitle(
                title,
                for: .normal
            )
        }
    }

    // MARK: - Helpers

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    private func clearSensitiveFields() {
        passwordTextField.text = nil
    }

    private func showAlert(
        title: String,
        message: String
    ) {
        let alert = UIAlertController(
            title: title,
            message: message,
            preferredStyle: .alert
        )

        let confirmAction =
            UIAlertAction(
                title: localizedString(
                    key: "common_confirm",
                    fallback: "אישור"
                ),
                style: .default
            )

        alert.addAction(confirmAction)

        present(
            alert,
            animated: true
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
}
