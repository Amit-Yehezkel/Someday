import UIKit
import FirebaseAuth

class AddEditExperienceViewController: UIViewController {

    // MARK: - Outlets

    @IBOutlet weak var experienceTitleLabel: UILabel!
    @IBOutlet weak var experienceTitleTextField: UITextField!

    @IBOutlet weak var categoryTitleLabel: UILabel!
    @IBOutlet weak var categoryButton: UIButton!

    @IBOutlet weak var planningReminderLabel: UILabel!
    @IBOutlet weak var planningReminderSwitch: UISwitch!
    @IBOutlet weak var planningReminderDatePicker: UIDatePicker!

    @IBOutlet weak var experienceDateLabel: UILabel!
    @IBOutlet weak var experienceDateSwitch: UISwitch!
    @IBOutlet weak var experienceDatePicker: UIDatePicker!

    @IBOutlet weak var eventReminderLabel: UILabel!
    @IBOutlet weak var eventReminderSwitch: UISwitch!
    @IBOutlet weak var eventReminderDatePicker: UIDatePicker!

    @IBOutlet weak var saveButtonItem: UIBarButtonItem!

    @IBOutlet weak var existingExperienceContentStackView: UIStackView!
    @IBOutlet weak var completionLabel: UILabel!
    @IBOutlet weak var completionButton: UIButton!

    @IBOutlet weak var notesTitleLabel: UILabel!
    @IBOutlet weak var notesStackView: UIStackView!
    @IBOutlet weak var addNoteButton: UIButton!
    @IBOutlet weak var deleteExperienceButton: UIButton!

    // MARK: - Properties

    var selectedGroup: Group?
    var experienceToEdit: Experience?

    var onExperienceSaved: ((Experience) -> Void)?
    var onExperienceDeleted: ((String) -> Void)?

    private let experienceService =
        ExperienceService.shared

    private let noteService =
        NoteService.shared

    private let notificationService =
        NotificationService.shared

    private var selectedCategory: ExperienceCategory?
    private var isCompleted = false
    private var workingNotes: [ExperienceNote] = []

    private var isRequestInProgress = false
    private var isNoteRequestInProgress = false
    private var isLoadingNotes = false

    private lazy var noteDateFormatter: DateFormatter = {
        let formatter = DateFormatter()

        formatter.locale =
            Locale.current

        formatter.dateStyle = .short
        formatter.timeStyle = .short

        return formatter
    }()

    private struct CategoryOption {

        let category: ExperienceCategory
        let localizationKey: String
        let fallbackTitle: String

        var localizedTitle: String {
            NSLocalizedString(
                localizationKey,
                tableName: nil,
                bundle: .main,
                value: fallbackTitle,
                comment: ""
            )
        }
    }

    private let categories: [CategoryOption] = [
        CategoryOption(
            category: .food,
            localizationKey: "category_food",
            fallbackTitle: "Food & Dining"
        ),
        CategoryOption(
            category: .tripNature,
            localizationKey: "category_trip_nature",
            fallbackTitle: "Trips & Nature"
        ),
        CategoryOption(
            category: .show,
            localizationKey: "category_show",
            fallbackTitle: "Show"
        ),
        CategoryOption(
            category: .activity,
            localizationKey: "category_activity",
            fallbackTitle: "Activity"
        ),
        CategoryOption(
            category: .culture,
            localizationKey: "category_culture",
            fallbackTitle: "Culture"
        ),
        CategoryOption(
            category: .workshop,
            localizationKey: "category_workshop",
            fallbackTitle: "Workshop"
        ),
        CategoryOption(
            category: .vacation,
            localizationKey: "category_vacation",
            fallbackTitle: "Vacation"
        ),
        CategoryOption(
            category: .sport,
            localizationKey: "category_sport",
            fallbackTitle: "Sport"
        ),
        CategoryOption(
            category: .homeEvening,
            localizationKey: "category_home_evening",
            fallbackTitle: "Home Evening"
        ),
        CategoryOption(
            category: .other,
            localizationKey: "category_other",
            fallbackTitle: "Other"
        )
    ]

    // MARK: - Life Cycle

    override func viewDidLoad() {
        super.viewDidLoad()

        configureScreen()
        configureLocalizedContent()
        configureDatePickers()
        populateFormIfNeeded()
        configureCategoryMenu()
        configureInitialState()
        configureExistingExperienceContent()
        renderNotes()
    }

    override func viewWillAppear(
        _ animated: Bool
    ) {
        super.viewWillAppear(animated)

        startObservingNotesIfNeeded()
    }

    override func viewDidDisappear(
        _ animated: Bool
    ) {
        super.viewDidDisappear(animated)

        noteService.stopObservingNotes()
    }

    // MARK: - Actions

    @IBAction func planningReminderSwitchChanged(
        _ sender: UISwitch
    ) {
        guard sender.isOn else {
            planningReminderDatePicker.isHidden =
                true

            return
        }

        planningReminderDatePicker.isHidden =
            true

        requestNotificationAuthorization(
            for: sender,
            datePicker:
                planningReminderDatePicker
        )
    }

    @IBAction func experienceDateSwitchChanged(
        _ sender: UISwitch
    ) {
        experienceDatePicker.isHidden =
            !sender.isOn

        if !sender.isOn {
            eventReminderSwitch.setOn(
                false,
                animated: true
            )

            eventReminderDatePicker.isHidden =
                true
        }
    }

    @IBAction func eventReminderSwitchChanged(
        _ sender: UISwitch
    ) {
        guard experienceDateSwitch.isOn else {
            sender.setOn(
                false,
                animated: true
            )

            eventReminderDatePicker.isHidden =
                true

            showSimpleAlert(
                title: localizedString(
                    key:
                        "event_date_required_title",
                    fallback:
                        "No Date Selected"
                ),
                message: localizedString(
                    key:
                        "event_date_required_message",
                    fallback:
                        "To add an experience reminder, first enable the experience date."
                )
            )

            return
        }

        guard sender.isOn else {
            eventReminderDatePicker.isHidden =
                true

            return
        }

        eventReminderDatePicker.isHidden =
            true

        requestNotificationAuthorization(
            for: sender,
            datePicker:
                eventReminderDatePicker
        )
    }

    @IBAction func saveButtonTapped(
        _ sender: UIBarButtonItem
    ) {
        guard
            !isRequestInProgress,
            !isNoteRequestInProgress
        else {
            return
        }

        saveExperience()
    }

    @IBAction func completionButtonTapped(
        _ sender: UIButton
    ) {
        guard
            !isRequestInProgress,
            !isNoteRequestInProgress
        else {
            return
        }

        isCompleted.toggle()
        updateCompletionButtonAppearance()
    }

    @IBAction func addNoteButtonTapped(
        _ sender: UIButton
    ) {
        guard
            !isRequestInProgress,
            !isNoteRequestInProgress
        else {
            return
        }

        showAddNoteAlert()
    }

    @IBAction func deleteExperienceButtonTapped(
        _ sender: UIButton
    ) {
        guard
            !isRequestInProgress,
            !isNoteRequestInProgress
        else {
            return
        }

        confirmDeleteExperience()
    }

    // MARK: - Configuration

    private func configureScreen() {
        navigationItem.largeTitleDisplayMode =
            .never

        updateNavigationContent()
    }

    private func configureLocalizedContent() {
        experienceTitleLabel.text =
            localizedString(
                key: "experience_title_label",
                fallback: "Experience Name"
            )

        experienceTitleTextField.placeholder =
            localizedString(
                key: "experience_title_placeholder",
                fallback: "For example: Pottery Workshop"
            )

        categoryTitleLabel.text =
            localizedString(
                key: "category_title_label",
                fallback: "Category"
            )

        planningReminderLabel.text =
            localizedString(
                key: "planning_reminder_label",
                fallback: "Planning Reminder"
            )

        experienceDateLabel.text =
            localizedString(
                key: "experience_date_label",
                fallback: "Experience Date and Time"
            )

        eventReminderLabel.text =
            localizedString(
                key: "event_reminder_label",
                fallback: "Reminder Before the Experience"
            )

        completionLabel.text =
            localizedString(
                key: "completion_label",
                fallback: "Completed"
            )

        notesTitleLabel.text =
            localizedString(
                key: "notes_title_label",
                fallback: "Notes"
            )

        updateButtonTitle(
            addNoteButton,
            title: localizedString(
                key: "add_note_button",
                fallback: "Add Note"
            )
        )

        updateButtonTitle(
            deleteExperienceButton,
            title: localizedString(
                key: "delete_experience_button",
                fallback: "Delete Experience"
            )
        )

        if selectedCategory == nil {
            updateCategoryButtonTitle(
                localizedString(
                    key: "choose_category_button",
                    fallback: "Choose a Category"
                )
            )
        }
    }

    private func updateNavigationContent() {
        if let experienceToEdit {
            navigationItem.title =
                experienceToEdit.title

            saveButtonItem.title =
                localizedString(
                    key: "save_changes",
                    fallback: "Save Changes"
                )
        } else {
            navigationItem.title =
                localizedString(
                    key: "add_experience_title",
                    fallback: "Add Experience"
                )

            saveButtonItem.title =
                localizedString(
                    key: "save",
                    fallback: "Save"
                )
        }
    }

    private func configureDatePickers() {
        let currentLocale =
            Locale.current

        planningReminderDatePicker.locale =
            currentLocale

        experienceDatePicker.locale =
            currentLocale

        eventReminderDatePicker.locale =
            currentLocale
    }

    private func configureInitialState() {
        planningReminderDatePicker.isHidden =
            !planningReminderSwitch.isOn

        experienceDatePicker.isHidden =
            !experienceDateSwitch.isOn

        eventReminderDatePicker.isHidden =
            !eventReminderSwitch.isOn
    }

    private func configureExistingExperienceContent() {
        let isExistingExperience =
            experienceToEdit != nil

        existingExperienceContentStackView.isHidden =
            !isExistingExperience

        updateCompletionButtonAppearance()
    }

    private func setRequestInProgress(
        _ isInProgress: Bool
    ) {
        isRequestInProgress =
            isInProgress

        updateControlsAvailability()

        if isInProgress {
            saveButtonItem.title =
                localizedString(
                    key: "saving",
                    fallback: "Saving..."
                )
        } else {
            updateNavigationContent()
        }
    }

    private func setNoteRequestInProgress(
        _ isInProgress: Bool
    ) {
        isNoteRequestInProgress =
            isInProgress

        updateControlsAvailability()
        renderNotes()
    }

    private func updateControlsAvailability() {
        let controlsAreEnabled =
            !isRequestInProgress
            && !isNoteRequestInProgress

        saveButtonItem.isEnabled =
            controlsAreEnabled

        experienceTitleTextField.isEnabled =
            controlsAreEnabled

        categoryButton.isEnabled =
            controlsAreEnabled

        planningReminderSwitch.isEnabled =
            controlsAreEnabled

        planningReminderDatePicker.isEnabled =
            controlsAreEnabled

        experienceDateSwitch.isEnabled =
            controlsAreEnabled

        experienceDatePicker.isEnabled =
            controlsAreEnabled

        eventReminderSwitch.isEnabled =
            controlsAreEnabled

        eventReminderDatePicker.isEnabled =
            controlsAreEnabled

        completionButton.isEnabled =
            controlsAreEnabled

        addNoteButton.isEnabled =
            controlsAreEnabled

        deleteExperienceButton.isEnabled =
            controlsAreEnabled
    }

    // MARK: - Existing Experience

    private func populateFormIfNeeded() {
        guard let experienceToEdit else {
            return
        }

        experienceTitleTextField.text =
            experienceToEdit.title

        selectedCategory =
            experienceToEdit.category

        if let categoryOption =
            categories.first(
                where: {
                    $0.category ==
                        experienceToEdit.category
                }
            ) {

            updateCategoryButtonTitle(
                categoryOption.localizedTitle
            )
        }

        if let planningReminderDate =
            experienceToEdit
                .planningReminderDate {

            planningReminderSwitch.isOn =
                true

            planningReminderDatePicker.date =
                planningReminderDate
        } else {
            planningReminderSwitch.isOn =
                false
        }

        if let experienceDate =
            experienceToEdit.experienceDate {

            experienceDateSwitch.isOn =
                true

            experienceDatePicker.date =
                experienceDate
        } else {
            experienceDateSwitch.isOn =
                false
        }

        if let reminderDate =
            experienceToEdit.reminderDate {

            eventReminderSwitch.isOn =
                true

            eventReminderDatePicker.date =
                reminderDate
        } else {
            eventReminderSwitch.isOn =
                false
        }

        isCompleted =
            experienceToEdit.status ==
            .completed

        workingNotes =
            experienceToEdit.notes
    }

    // MARK: - Category

    private func configureCategoryMenu() {
        let actions = categories.map { option in
            UIAction(
                title: option.localizedTitle,
                state:
                    option.category ==
                    selectedCategory
                    ? .on
                    : .off
            ) { [weak self] _ in
                self?.selectCategory(option)
            }
        }

        categoryButton.menu = UIMenu(
            title: localizedString(
                key: "category_menu_title",
                fallback: "Choose a Category"
            ),
            children: actions
        )

        categoryButton.showsMenuAsPrimaryAction =
            true
    }

    private func selectCategory(
        _ option: CategoryOption
    ) {
        selectedCategory =
            option.category

        updateCategoryButtonTitle(
            option.localizedTitle
        )

        configureCategoryMenu()
    }

    private func updateCategoryButtonTitle(
        _ title: String
    ) {
        if var configuration =
            categoryButton.configuration {

            configuration.title =
                title

            categoryButton.configuration =
                configuration
        } else {
            categoryButton.setTitle(
                title,
                for: .normal
            )
        }
    }

    private func updateButtonTitle(
        _ button: UIButton,
        title: String
    ) {
        if var configuration =
            button.configuration {

            configuration.title =
                title

            button.configuration =
                configuration
        } else {
            button.setTitle(
                title,
                for: .normal
            )
        }
    }

    // MARK: - Completion

    private func updateCompletionButtonAppearance() {
        let imageName =
            isCompleted
            ? "checkmark.square.fill"
            : "square"

        let image = UIImage(
            systemName: imageName
        )

        if var configuration =
            completionButton.configuration {

            configuration.image =
                image

            completionButton.configuration =
                configuration
        } else {
            completionButton.setImage(
                image,
                for: .normal
            )
        }

        completionButton.tintColor =
            UIColor(named: "AppPrimary")
            ?? .systemBlue

        completionButton.accessibilityLabel =
            isCompleted
            ? localizedString(
                key:
                    "experience_completed_accessibility",
                fallback:
                    "Experience completed"
            )
            : localizedString(
                key:
                    "experience_not_completed_accessibility",
                fallback:
                    "Experience not completed"
            )
    }

    // MARK: - Notification Authorization

    private func requestNotificationAuthorization(
        for reminderSwitch: UISwitch,
        datePicker: UIDatePicker
    ) {
        notificationService.requestAuthorization {
            [weak self] result in

            guard let self else {
                return
            }

            switch result {
            case .success(true):
                datePicker.isHidden =
                    !reminderSwitch.isOn

            case .success(false):
                reminderSwitch.setOn(
                    false,
                    animated: true
                )

                datePicker.isHidden =
                    true

                self.showNotificationPermissionAlert()

            case .failure(let error):
                reminderSwitch.setOn(
                    false,
                    animated: true
                )

                datePicker.isHidden =
                    true

                self.showSimpleAlert(
                    title: self.localizedString(
                        key:
                            "notification_permission_error_title",
                        fallback:
                            "Could Not Enable Notifications"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    private func showNotificationPermissionAlert() {
        guard presentedViewController == nil else {
            return
        }

        let alert = UIAlertController(
            title: localizedString(
                key:
                    "notifications_disabled_title",
                fallback:
                    "Notifications Are Disabled"
            ),
            message: localizedString(
                key:
                    "notifications_disabled_message",
                fallback:
                    "To use reminders, allow notifications for the app in the device settings."
            ),
            preferredStyle: .alert
        )

        let settingsAction = UIAlertAction(
            title: localizedString(
                key:
                    "open_settings",
                fallback:
                    "Open Settings"
            ),
            style: .default
        ) { _ in
            guard
                let settingsURL = URL(
                    string:
                        UIApplication
                            .openSettingsURLString
                )
            else {
                return
            }

            UIApplication.shared.open(
                settingsURL
            )
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        alert.addAction(settingsAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    // MARK: - Saving

    private func saveExperience() {
        view.endEditing(true)

        let trimmedTitle =
            experienceTitleTextField
                .text?
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                ) ?? ""

        guard !trimmedTitle.isEmpty else {
            showSimpleAlert(
                title: localizedString(
                    key: "missing_title_title",
                    fallback: "Experience Name Required"
                ),
                message: localizedString(
                    key: "missing_title_message",
                    fallback:
                        "Enter an experience name before saving."
                )
            )

            return
        }

        guard trimmedTitle.count <= 100 else {
            showSimpleAlert(
                title: localizedString(
                    key: "invalid_title_title",
                    fallback: "Experience Name Is Too Long"
                ),
                message: localizedString(
                    key: "invalid_title_message",
                    fallback:
                        "The experience name can contain up to 100 characters."
                )
            )

            return
        }

        guard let selectedCategory else {
            showSimpleAlert(
                title: localizedString(
                    key: "missing_category_title",
                    fallback: "No Category Selected"
                ),
                message: localizedString(
                    key: "missing_category_message",
                    fallback:
                        "Select a category before saving."
                )
            )

            return
        }

        guard
            let groupID =
                selectedGroup?.id
                ?? experienceToEdit?.groupID,
            !groupID.isEmpty
        else {
            showSimpleAlert(
                title: localizedString(
                    key: "missing_group_title",
                    fallback: "Group Not Found"
                ),
                message: localizedString(
                    key: "missing_group_message",
                    fallback:
                        "The experience cannot be saved without a group."
                )
            )

            return
        }

        let experienceDate: Date? =
            experienceDateSwitch.isOn
            ? experienceDatePicker.date
            : nil

        let planningReminderDate: Date? =
            planningReminderSwitch.isOn
            ? planningReminderDatePicker.date
            : nil

        let eventReminderDate: Date? =
            experienceDateSwitch.isOn
                && eventReminderSwitch.isOn
            ? eventReminderDatePicker.date
            : nil

        if
            let experienceDate,
            let eventReminderDate,
            eventReminderDate > experienceDate {

            showSimpleAlert(
                title: localizedString(
                    key:
                        "invalid_reminder_date_title",
                    fallback:
                        "Invalid Reminder Date"
                ),
                message: localizedString(
                    key:
                        "invalid_reminder_date_message",
                    fallback:
                        "The experience reminder must be scheduled before the experience date."
                )
            )

            return
        }

        let status: ExperienceStatus

        if isCompleted {
            status = .completed
        } else if experienceDate != nil {
            status = .scheduled
        } else {
            status = .unscheduled
        }

        let completedAt: Date?

        if isCompleted {
            completedAt =
                experienceToEdit?.completedAt
                ?? Date()
        } else {
            completedAt = nil
        }

        let experienceToSave = Experience(
            id:
                experienceToEdit?.id
                ?? "",
            groupID: groupID,
            title: trimmedTitle,
            category: selectedCategory,
            status: status,
            experienceDate: experienceDate,
            planningReminderDate:
                planningReminderDate,
            reminderDate:
                eventReminderDate,
            link:
                experienceToEdit?.link,
            notes:
                workingNotes,
            completedAt:
                completedAt,
            completedBy:
                experienceToEdit?.completedBy,
            completedByName:
                experienceToEdit?
                    .completedByName,
            createdBy:
                experienceToEdit?.createdBy
                ?? "",
            createdByName:
                experienceToEdit?.createdByName
                ?? "",
            createdAt:
                experienceToEdit?.createdAt
                ?? Date(),
            updatedAt:
                Date()
        )

        setRequestInProgress(true)

        experienceService.saveExperience(
            experienceToSave,
            previousExperience:
                experienceToEdit
        ) { [weak self] result in
            guard let self else {
                return
            }

            self.setRequestInProgress(false)

            switch result {
            case .success(let savedExperience):
                self.onExperienceSaved?(
                    savedExperience
                )

                self.navigationController?
                    .popViewController(
                        animated: true
                    )

            case .failure(let error):
                self.showSimpleAlert(
                    title: localizedString(
                        key:
                            "save_experience_error_title",
                        fallback:
                            "Could Not Save Experience"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    // MARK: - Notes Observation

    private func startObservingNotesIfNeeded() {
        guard
            let experienceToEdit,
            let groupID = noteGroupID,
            !groupID.isEmpty,
            !experienceToEdit.id.isEmpty
        else {
            return
        }

        isLoadingNotes = true
        renderNotes()

        noteService.observeNotes(
            groupID: groupID,
            experienceID: experienceToEdit.id
        ) { [weak self] result in
            guard let self else {
                return
            }

            self.isLoadingNotes = false

            switch result {
            case .success(let loadedNotes):
                self.workingNotes =
                    loadedNotes

                self.renderNotes()

            case .failure(let error):
                self.workingNotes = []
                self.renderNotes()

                self.showSimpleAlert(
                    title: localizedString(
                        key:
                            "load_notes_error_title",
                        fallback:
                            "Could Not Load Notes"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    private var noteGroupID: String? {
        selectedGroup?.id
        ?? experienceToEdit?.groupID
    }

    private var noteExperienceID: String? {
        experienceToEdit?.id
    }

    private func isCurrentUserNote(
        _ note: ExperienceNote
    ) -> Bool {
        guard
            let currentUserID =
                Auth.auth().currentUser?.uid
        else {
            return false
        }

        return note.userID ==
            currentUserID
    }

    // MARK: - Add Note

    private func showAddNoteAlert() {
        guard experienceToEdit != nil else {
            return
        }

        let alert = UIAlertController(
            title: localizedString(
                key: "add_note_title",
                fallback: "Add Note"
            ),
            message: nil,
            preferredStyle: .alert
        )

        alert.addTextField { [weak self] textField in
            guard let self else {
                return
            }

            textField.placeholder =
                self.localizedString(
                    key: "note_placeholder",
                    fallback: "Write a note"
                )

            textField.textAlignment =
                .natural

            textField.clearButtonMode =
                .whileEditing

            textField.returnKeyType =
                .done
        }

        let addAction = UIAlertAction(
            title: localizedString(
                key: "common_add",
                fallback: "Add"
            ),
            style: .default
        ) { [weak self, weak alert] _ in
            guard let self else {
                return
            }

            let noteText =
                alert?
                    .textFields?
                    .first?
                    .text?
                    .trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ) ?? ""

            guard !noteText.isEmpty else {
                return
            }

            self.addNote(
                text: noteText
            )
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        alert.addAction(addAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    private func addNote(
        text: String
    ) {
        guard
            let groupID = noteGroupID,
            let experienceID =
                noteExperienceID
        else {
            showSimpleAlert(
                title: localizedString(
                    key: "add_note_error_title",
                    fallback:
                        "Could Not Add Note"
                ),
                message: localizedString(
                    key:
                        "missing_experience_message",
                    fallback:
                        "The experience associated with the note was not found."
                )
            )

            return
        }

        setNoteRequestInProgress(true)

        noteService.addNote(
            groupID: groupID,
            experienceID: experienceID,
            text: text
        ) { [weak self] result in
            guard let self else {
                return
            }

            self.setNoteRequestInProgress(
                false
            )

            switch result {
            case .success(let createdNote):
                self.upsertNote(
                    createdNote
                )

            case .failure(let error):
                self.showSimpleAlert(
                    title: localizedString(
                        key: "add_note_error_title",
                        fallback:
                            "Could Not Add Note"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    // MARK: - Edit Note

    private func showEditNoteAlert(
        for note: ExperienceNote
    ) {
        guard isCurrentUserNote(note) else {
            return
        }

        let alert = UIAlertController(
            title: localizedString(
                key: "edit_note_title",
                fallback: "Edit Note"
            ),
            message: nil,
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.text =
                note.text

            textField.placeholder =
                self.localizedString(
                    key: "note_placeholder",
                    fallback: "Write a note"
                )

            textField.textAlignment =
                .natural

            textField.clearButtonMode =
                .whileEditing

            textField.returnKeyType =
                .done
        }

        let saveAction = UIAlertAction(
            title: localizedString(
                key: "save",
                fallback: "Save"
            ),
            style: .default
        ) { [weak self, weak alert] _ in
            guard let self else {
                return
            }

            let updatedText =
                alert?
                    .textFields?
                    .first?
                    .text?
                    .trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ) ?? ""

            guard !updatedText.isEmpty else {
                return
            }

            self.updateNote(
                note,
                newText: updatedText
            )
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        alert.addAction(saveAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    private func updateNote(
        _ note: ExperienceNote,
        newText: String
    ) {
        guard
            let groupID = noteGroupID,
            let experienceID =
                noteExperienceID
        else {
            return
        }

        setNoteRequestInProgress(true)

        noteService.updateNote(
            note,
            groupID: groupID,
            experienceID: experienceID,
            newText: newText
        ) { [weak self] result in
            guard let self else {
                return
            }

            self.setNoteRequestInProgress(
                false
            )

            switch result {
            case .success(let updatedNote):
                self.upsertNote(
                    updatedNote
                )

            case .failure(let error):
                self.showSimpleAlert(
                    title: localizedString(
                        key: "edit_note_error_title",
                        fallback:
                            "Could Not Edit Note"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    // MARK: - Delete Note

    private func confirmDeleteNote(
        _ note: ExperienceNote
    ) {
        guard isCurrentUserNote(note) else {
            return
        }

        let alert = UIAlertController(
            title: localizedString(
                key: "delete_note_title",
                fallback: "Delete Note"
            ),
            message: localizedString(
                key: "delete_note_message",
                fallback:
                    "Are you sure you want to delete the note?"
            ),
            preferredStyle: .alert
        )

        let deleteAction = UIAlertAction(
            title: localizedString(
                key: "common_delete",
                fallback: "Delete"
            ),
            style: .destructive
        ) { [weak self] _ in
            self?.deleteNote(note)
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        alert.addAction(deleteAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    private func deleteNote(
        _ note: ExperienceNote
    ) {
        guard
            let groupID = noteGroupID,
            let experienceID =
                noteExperienceID
        else {
            return
        }

        setNoteRequestInProgress(true)

        noteService.deleteNote(
            note,
            groupID: groupID,
            experienceID: experienceID
        ) { [weak self] result in
            guard let self else {
                return
            }

            self.setNoteRequestInProgress(
                false
            )

            switch result {
            case .success:
                self.workingNotes.removeAll {
                    $0.id == note.id
                }

                self.renderNotes()

            case .failure(let error):
                self.showSimpleAlert(
                    title: localizedString(
                        key:
                            "delete_note_error_title",
                        fallback:
                            "Could Not Delete Note"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    private func upsertNote(
        _ note: ExperienceNote
    ) {
        if let existingIndex =
            workingNotes.firstIndex(
                where: {
                    $0.id == note.id
                }
            ) {

            workingNotes[existingIndex] =
                note
        } else {
            workingNotes.append(
                note
            )
        }

        workingNotes.sort {
            $0.createdAt <
            $1.createdAt
        }

        renderNotes()
    }

    // MARK: - Notes Display

    private func renderNotes() {
        for arrangedSubview
            in notesStackView.arrangedSubviews {

            notesStackView.removeArrangedSubview(
                arrangedSubview
            )

            arrangedSubview.removeFromSuperview()
        }

        if isLoadingNotes {
            let loadingLabel =
                createNotesMessageLabel(
                    text: localizedString(
                        key: "loading_notes",
                        fallback:
                            "Loading notes..."
                    )
                )

            notesStackView.addArrangedSubview(
                loadingLabel
            )

            return
        }

        guard !workingNotes.isEmpty else {
            let emptyLabel =
                createNotesMessageLabel(
                    text: localizedString(
                        key: "no_notes",
                        fallback:
                            "No notes yet"
                    )
                )

            notesStackView.addArrangedSubview(
                emptyLabel
            )

            return
        }

        for note in workingNotes {
            let noteView =
                createNoteView(
                    for: note
                )

            notesStackView.addArrangedSubview(
                noteView
            )
        }
    }

    private func createNotesMessageLabel(
        text: String
    ) -> UILabel {
        let label = UILabel()

        label.text = text

        label.font =
            .systemFont(
                ofSize: 15
            )

        label.textColor =
            UIColor(
                named: "AppTextSecondary"
            ) ?? .secondaryLabel

        label.textAlignment =
            .natural

        label.numberOfLines = 0

        return label
    }

    private func createNoteView(
        for note: ExperienceNote
    ) -> UIView {
        let containerView = UIView()

        containerView.backgroundColor =
            UIColor(
                named: "AppCardBackground"
            ) ?? .secondarySystemBackground

        containerView.layer.cornerRadius =
            12

        containerView.clipsToBounds =
            true

        let authorLabel = UILabel()

        authorLabel.text =
            noteHeaderText(
                for: note
            )

        authorLabel.font =
            .systemFont(
                ofSize: 13,
                weight: .semibold
            )

        authorLabel.textColor =
            UIColor(
                named: "AppTextSecondary"
            ) ?? .secondaryLabel

        authorLabel.textAlignment =
            .natural

        authorLabel.numberOfLines = 1

        authorLabel.lineBreakMode =
            .byTruncatingTail

        authorLabel.setContentCompressionResistancePriority(
            .defaultLow,
            for: .horizontal
        )

        var headerViews: [UIView] = [
            authorLabel
        ]

        if isCurrentUserNote(note) {
            let menuButton =
                createNoteMenuButton(
                    for: note
                )

            headerViews.append(
                menuButton
            )
        }

        let headerStackView =
            UIStackView(
                arrangedSubviews:
                    headerViews
            )

        headerStackView.axis =
            .horizontal

        headerStackView.alignment =
            .center

        headerStackView.distribution =
            .fill

        headerStackView.spacing = 8

        let textLabel = UILabel()

        textLabel.text =
            note.text

        textLabel.font =
            .systemFont(
                ofSize: 16
            )

        textLabel.textColor =
            UIColor(
                named: "AppTextPrimary"
            ) ?? .label

        textLabel.numberOfLines = 0

        textLabel.textAlignment =
            .natural

        let contentStackView =
            UIStackView(
                arrangedSubviews: [
                    headerStackView,
                    textLabel
                ]
            )

        contentStackView.axis =
            .vertical

        contentStackView.alignment =
            .fill

        contentStackView.distribution =
            .fill

        contentStackView.spacing = 5

        contentStackView
            .translatesAutoresizingMaskIntoConstraints =
            false

        containerView.addSubview(
            contentStackView
        )

        NSLayoutConstraint.activate([
            contentStackView.topAnchor.constraint(
                equalTo:
                    containerView.topAnchor,
                constant: 12
            ),

            contentStackView.bottomAnchor.constraint(
                equalTo:
                    containerView.bottomAnchor,
                constant: -12
            ),

            contentStackView.leadingAnchor.constraint(
                equalTo:
                    containerView.leadingAnchor,
                constant: 14
            ),

            contentStackView.trailingAnchor.constraint(
                equalTo:
                    containerView.trailingAnchor,
                constant: -14
            )
        ])

        return containerView
    }

    private func createNoteMenuButton(
        for note: ExperienceNote
    ) -> UIButton {
        let button = UIButton(
            type: .system
        )

        var configuration =
            UIButton.Configuration.plain()

        configuration.image =
            UIImage(
                systemName: "ellipsis"
            )

        configuration.baseForegroundColor =
            UIColor(
                named: "AppTextSecondary"
            ) ?? .secondaryLabel

        configuration.contentInsets =
            .zero

        button.configuration =
            configuration

        button.showsMenuAsPrimaryAction =
            true

        button.isEnabled =
            !isRequestInProgress
            && !isNoteRequestInProgress

        button.accessibilityLabel =
            localizedString(
                key: "note_options",
                fallback:
                    "Note Options"
            )

        button.setContentHuggingPriority(
            .required,
            for: .horizontal
        )

        let editAction = UIAction(
            title: localizedString(
                key: "edit_note_title",
                fallback: "Edit Note"
            )
        ) { [weak self] _ in
            self?.showEditNoteAlert(
                for: note
            )
        }

        let deleteAction = UIAction(
            title: localizedString(
                key: "delete_note_title",
                fallback: "Delete Note"
            ),
            attributes: .destructive
        ) { [weak self] _ in
            self?.confirmDeleteNote(
                note
            )
        }

        button.menu = UIMenu(
            title: "",
            children: [
                editAction,
                deleteAction
            ]
        )

        return button
    }

    private func noteHeaderText(
        for note: ExperienceNote
    ) -> String {
        let dateText =
            noteDateFormatter.string(
                from: note.createdAt
            )

        let wasEdited =
            note.updatedAt
                .timeIntervalSince(
                    note.createdAt
                ) > 1

        if wasEdited {
            let format =
                localizedString(
                    key:
                        "edited_note_header_format",
                    fallback:
                        "%@ · %@ · Edited"
                )

            return String(
                format: format,
                note.userName,
                dateText
            )
        }

        let format =
            localizedString(
                key: "note_header_format",
                fallback: "%@ · %@"
            )

        return String(
            format: format,
            note.userName,
            dateText
        )
    }

    // MARK: - Delete Experience

    private func confirmDeleteExperience() {
        guard experienceToEdit != nil else {
            return
        }

        let alert = UIAlertController(
            title: localizedString(
                key: "delete_experience_title",
                fallback: "Delete Experience"
            ),
            message: localizedString(
                key: "delete_experience_message",
                fallback:
                    "Are you sure you want to delete the experience? This action cannot be undone."
            ),
            preferredStyle: .alert
        )

        let deleteAction = UIAlertAction(
            title: localizedString(
                key: "common_delete",
                fallback: "Delete"
            ),
            style: .destructive
        ) { [weak self] _ in
            self?.deleteExperience()
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "Cancel"
            ),
            style: .cancel
        )

        alert.addAction(deleteAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    private func deleteExperience() {
        guard
            !isRequestInProgress,
            !isNoteRequestInProgress,
            let experienceToEdit
        else {
            return
        }

        setRequestInProgress(true)

        experienceService.deleteExperience(
            experienceToEdit
        ) { [weak self] result in
            guard let self else {
                return
            }

            self.setRequestInProgress(false)

            switch result {
            case .success:
                self.noteService
                    .stopObservingNotes()

                self.notificationService
                    .cancelNotifications(
                        for: experienceToEdit
                    )

                self.onExperienceDeleted?(
                    experienceToEdit.id
                )

                self.navigationController?
                    .popViewController(
                        animated: true
                    )

            case .failure(let error):
                self.showSimpleAlert(
                    title: localizedString(
                        key:
                            "delete_experience_error_title",
                        fallback:
                            "Could Not Delete Experience"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    // MARK: - Alerts

    private func showSimpleAlert(
        title: String,
        message: String
    ) {
        guard presentedViewController == nil else {
            return
        }

        let alert = UIAlertController(
            title: title,
            message: message,
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(
                title: localizedString(
                    key: "common_confirm",
                    fallback: "OK"
                ),
                style: .default
            )
        )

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
