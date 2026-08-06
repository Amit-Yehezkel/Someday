import UIKit
import FirebaseAuth

class GroupsViewController: UIViewController {

    // MARK: - Outlets

    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var profileMenuButtonItem: UIBarButtonItem!
    @IBOutlet weak var addButtonItem: UIBarButtonItem!

    // MARK: - Properties

    private let groupService =
        GroupService.shared

    private var groups: [Group] = []

    private var hasLoadedGroups = false

    // MARK: - Life Cycle

    override func viewDidLoad() {
        super.viewDidLoad()

        configureScreen()
        configureTableView()
        configureProfileMenu()
    }

    override func viewWillAppear(
        _ animated: Bool
    ) {
        super.viewWillAppear(animated)

        startObservingGroups()
    }

    override func viewDidDisappear(
        _ animated: Bool
    ) {
        super.viewDidDisappear(animated)

        groupService.stopObservingGroups()
    }

    // MARK: - Navigation

    override func prepare(
        for segue: UIStoryboardSegue,
        sender: Any?
    ) {
        guard
            segue.identifier == "showExperiences",
            let destination =
                segue.destination
                    as? ExperiencesViewController,
            let selectedGroup =
                sender as? Group
        else {
            return
        }

        destination.selectedGroup =
            selectedGroup
    }

    // MARK: - Actions

    @IBAction func addButtonTapped(
        _ sender: UIBarButtonItem
    ) {
        showGroupOptions()
    }

    // MARK: - Configuration

    private func configureScreen() {
        title =
            localizedString(
                key: "groups_screen_title",
                fallback: "My Groups"
            )

        addButtonItem.title =
            localizedString(
                key: "common_add",
                fallback: "Add"
            )
    }

    private func configureTableView() {
        tableView.dataSource = self
        tableView.delegate = self

        tableView.rowHeight =
            UITableView.automaticDimension

        tableView.estimatedRowHeight = 68

        tableView.keyboardDismissMode =
            .onDrag
    }

    private func configureProfileMenu() {
        let trimmedDisplayName =
            Auth.auth()
                .currentUser?
                .displayName?
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                ) ?? ""

        let displayName =
            trimmedDisplayName.isEmpty
            ? localizedString(
                key: "default_user_name",
                fallback: "User"
            )
            : trimmedDisplayName

        let userInformationAction = UIAction(
            title: displayName,
            image: UIImage(
                systemName: "person.crop.circle"
            ),
            attributes: .disabled
        ) { _ in
        }

        let signOutAction = UIAction(
            title: localizedString(
                key: "sign_out_action",
                fallback: "Sign Out"
            ),
            image: UIImage(
                systemName:
                    "rectangle.portrait.and.arrow.right"
            ),
            attributes: .destructive
        ) { [weak self] _ in
            self?.confirmSignOut()
        }

        let signOutSection = UIMenu(
            title: "",
            options: .displayInline,
            children: [
                signOutAction
            ]
        )

        profileMenuButtonItem.menu = UIMenu(
            title: "",
            children: [
                userInformationAction,
                signOutSection
            ]
        )

        profileMenuButtonItem.accessibilityLabel =
            localizedString(
                key: "profile_menu_accessibility",
                fallback: "User Menu"
            )
    }

    // MARK: - Groups Loading

    private func startObservingGroups() {
        hasLoadedGroups = false

        updateEmptyState()

        groupService.observeCurrentUserGroups {
            [weak self] result in

            guard let self else {
                return
            }

            switch result {
            case .success(let loadedGroups):
                self.groups = loadedGroups
                self.hasLoadedGroups = true

                self.tableView.reloadData()
                self.updateEmptyState()

            case .failure(let error):
                self.groups = []
                self.hasLoadedGroups = true

                self.tableView.reloadData()
                self.updateEmptyState()

                self.showSimpleAlert(
                    title: self.localizedString(
                        key: "groups_load_error_title",
                        fallback:
                            "Could Not Load Groups"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    private func updateEmptyState() {
        guard
            hasLoadedGroups,
            groups.isEmpty
        else {
            tableView.backgroundView = nil
            return
        }

        let emptyStateLabel = UILabel()

        emptyStateLabel.text =
            localizedString(
                key: "empty_groups_message",
                fallback:
                    """
                    You do not have any groups yet.
                    Tap the plus button to create a group or join an existing one.
                    """
            )

        emptyStateLabel.textAlignment =
            .center

        emptyStateLabel.numberOfLines = 0

        emptyStateLabel.font =
            .preferredFont(
                forTextStyle: .body
            )

        emptyStateLabel.textColor =
            UIColor(named: "AppTextSecondary")
            ?? .secondaryLabel

        emptyStateLabel
            .adjustsFontForContentSizeCategory =
            true

        tableView.backgroundView =
            emptyStateLabel
    }

    // MARK: - Group Options

    private func showGroupOptions() {
        let alert = UIAlertController(
            title: localizedString(
                key: "group_options_title",
                fallback:
                    "What Would You Like to Do?"
            ),
            message: nil,
            preferredStyle: .alert
        )

        let createAction = UIAlertAction(
            title: localizedString(
                key: "create_group_action",
                fallback: "Create Group"
            ),
            style: .default
        ) { [weak self] _ in
            self?.showCreateGroupAlert()
        }

        let joinAction = UIAlertAction(
            title: localizedString(
                key: "join_group_action",
                fallback: "Join Group"
            ),
            style: .default
        ) { [weak self] _ in
            self?.showJoinGroupAlert()
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        alert.addAction(createAction)
        alert.addAction(joinAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    // MARK: - Create Group

    private func showCreateGroupAlert() {
        let alert = UIAlertController(
            title: localizedString(
                key: "create_group_title",
                fallback: "Create a Group"
            ),
            message: localizedString(
                key: "create_group_message",
                fallback:
                    "Enter a name for the new group."
            ),
            preferredStyle: .alert
        )

        alert.addTextField { [weak self] textField in
            guard let self else {
                return
            }

            textField.placeholder =
                self.localizedString(
                    key: "group_name_placeholder",
                    fallback: "Group Name"
                )

            textField.textAlignment =
                .natural

            textField.clearButtonMode =
                .whileEditing

            textField.autocorrectionType =
                .yes

            textField.returnKeyType =
                .done
        }

        let createAction = UIAlertAction(
            title: localizedString(
                key: "common_create",
                fallback: "Create"
            ),
            style: .default
        ) { [weak self, weak alert] _ in
            guard let self else {
                return
            }

            let groupName =
                alert?
                    .textFields?
                    .first?
                    .text?
                    .trimmingCharacters(
                        in:
                            .whitespacesAndNewlines
                    ) ?? ""

            guard !groupName.isEmpty else {
                DispatchQueue.main.async {
                    self.showSimpleAlert(
                        title: self.localizedString(
                            key:
                                "validation_error_title",
                            fallback: "Error"
                        ),
                        message: self.localizedString(
                            key:
                                "invalid_group_name_message",
                            fallback:
                                "Please enter a group name."
                        )
                    )
                }

                return
            }

            self.createGroup(
                named: groupName
            )
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        alert.addAction(createAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    private func createGroup(
        named groupName: String
    ) {
        groupService.createGroup(
            name: groupName
        ) { [weak self] result in
            guard let self else {
                return
            }

            switch result {
            case .success(let createdGroup):
                let messageFormat =
                    self.localizedString(
                        key:
                            "group_join_code_message_format",
                        fallback:
                            """
                            The group join code is:
                            %@
                            """
                    )

                let message =
                    String(
                        format: messageFormat,
                        createdGroup.joinCode
                    )

                self.showSimpleAlert(
                    title: self.localizedString(
                        key: "group_created_title",
                        fallback: "Group Created"
                    ),
                    message: message
                )

            case .failure(let error):
                self.showSimpleAlert(
                    title: self.localizedString(
                        key:
                            "group_creation_error_title",
                        fallback:
                            "Could Not Create Group"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    // MARK: - Join Group

    private func showJoinGroupAlert() {
        let alert = UIAlertController(
            title: localizedString(
                key: "join_group_title",
                fallback: "Join a Group"
            ),
            message: localizedString(
                key: "join_group_message",
                fallback:
                    "Enter the join code."
            ),
            preferredStyle: .alert
        )

        alert.addTextField { [weak self] textField in
            guard let self else {
                return
            }

            textField.placeholder =
                self.localizedString(
                    key: "join_code_placeholder",
                    fallback: "Join Code"
                )

            textField.textAlignment =
                .natural

            textField.autocapitalizationType =
                .allCharacters

            textField.autocorrectionType =
                .no

            textField.spellCheckingType =
                .no

            textField.clearButtonMode =
                .whileEditing

            textField.returnKeyType =
                .done
        }

        let joinAction = UIAlertAction(
            title: localizedString(
                key: "common_join",
                fallback: "Join"
            ),
            style: .default
        ) { [weak self, weak alert] _ in
            guard let self else {
                return
            }

            let joinCode =
                alert?
                    .textFields?
                    .first?
                    .text?
                    .trimmingCharacters(
                        in:
                            .whitespacesAndNewlines
                    )
                    .uppercased() ?? ""

            guard !joinCode.isEmpty else {
                DispatchQueue.main.async {
                    self.showSimpleAlert(
                        title: self.localizedString(
                            key:
                                "validation_error_title",
                            fallback: "Error"
                        ),
                        message: self.localizedString(
                            key:
                                "invalid_join_code_message",
                            fallback:
                                "Please enter a join code."
                        )
                    )
                }

                return
            }

            self.joinGroup(
                withCode: joinCode
            )
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        alert.addAction(joinAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    private func joinGroup(
        withCode joinCode: String
    ) {
        groupService.joinGroup(
            withCode: joinCode
        ) { [weak self] result in
            guard let self else {
                return
            }

            switch result {
            case .success:
                self.showSimpleAlert(
                    title: self.localizedString(
                        key: "group_join_success_title",
                        fallback:
                            "Joined Successfully"
                    ),
                    message: self.localizedString(
                        key:
                            "group_join_success_message",
                        fallback:
                            "You joined the group successfully."
                    )
                )

            case .failure(let error):
                self.showSimpleAlert(
                    title: self.localizedString(
                        key: "group_join_error_title",
                        fallback:
                            "Could Not Join Group"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    // MARK: - Sign Out

    private func confirmSignOut() {
        let alert = UIAlertController(
            title: localizedString(
                key: "sign_out_title",
                fallback: "Sign Out"
            ),
            message: localizedString(
                key: "sign_out_confirmation_message",
                fallback:
                    "Are you sure you want to sign out?"
            ),
            preferredStyle: .alert
        )

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        let signOutAction = UIAlertAction(
            title: localizedString(
                key: "sign_out_action",
                fallback: "Sign Out"
            ),
            style: .destructive
        ) { [weak self] _ in
            self?.signOut()
        }

        alert.addAction(cancelAction)
        alert.addAction(signOutAction)

        present(
            alert,
            animated: true
        )
    }

    private func signOut() {
        groupService.stopObservingGroups()

        do {
            try Auth.auth().signOut()

            returnToLoginScreen()
        } catch {
            showSimpleAlert(
                title: localizedString(
                    key: "sign_out_error_title",
                    fallback:
                        "Could Not Sign Out"
                ),
                message: localizedString(
                    key: "sign_out_error_message",
                    fallback:
                        """
                        An error occurred while signing out. Please try again.
                        """
                )
            )
        }
    }

    private func returnToLoginScreen() {
        guard let navigationController else {
            dismiss(
                animated: true
            )

            return
        }

        navigationController.dismiss(
            animated: true
        )
    }

    // MARK: - Alerts

    private func showSimpleAlert(
        title: String,
        message: String
    ) {
        let alert = UIAlertController(
            title: title,
            message: message,
            preferredStyle: .alert
        )

        let confirmAction = UIAlertAction(
            title: localizedString(
                key: "common_confirm",
                fallback: "OK"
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

// MARK: - UITableViewDataSource

extension GroupsViewController:
    UITableViewDataSource {

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        groups.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard
            groups.indices.contains(
                indexPath.row
            ),
            let cell =
                tableView.dequeueReusableCell(
                    withIdentifier: "GroupCell",
                    for: indexPath
                ) as? GroupTableViewCell
        else {
            return UITableViewCell()
        }

        let group =
            groups[indexPath.row]

        cell.configure(
            with: group
        )

        return cell
    }
}

// MARK: - UITableViewDelegate

extension GroupsViewController:
    UITableViewDelegate {

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(
            at: indexPath,
            animated: true
        )

        guard
            groups.indices.contains(
                indexPath.row
            )
        else {
            return
        }

        let selectedGroup =
            groups[indexPath.row]

        performSegue(
            withIdentifier: "showExperiences",
            sender: selectedGroup
        )
    }
}
