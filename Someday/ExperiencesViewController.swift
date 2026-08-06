import UIKit

class ExperiencesViewController: UIViewController {

    // MARK: - Outlets

    @IBOutlet weak var statusSegmentedControl: UISegmentedControl!
    @IBOutlet weak var categoryButton: UIButton!
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var groupMenuButtonItem: UIBarButtonItem!

    // MARK: - Properties

    var selectedGroup: Group?

    private let groupService =
        GroupService.shared

    private let experienceService =
        ExperienceService.shared

    private let notificationService =
        NotificationService.shared

    private var isGroupActionInProgress = false
    private var hasLoadedExperiences = false

    private struct CategoryOption {
        let id: String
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
            id: "all",
            localizationKey: "category_all",
            fallbackTitle: "הכול"
        ),
        CategoryOption(
            id: "food",
            localizationKey: "category_food",
            fallbackTitle: "מסעדה ואוכל"
        ),
        CategoryOption(
            id: "trip_nature",
            localizationKey: "category_trip_nature",
            fallbackTitle: "טיול וטבע"
        ),
        CategoryOption(
            id: "show",
            localizationKey: "category_show",
            fallbackTitle: "הופעה"
        ),
        CategoryOption(
            id: "activity",
            localizationKey: "category_activity",
            fallbackTitle: "פעילות"
        ),
        CategoryOption(
            id: "culture",
            localizationKey: "category_culture",
            fallbackTitle: "תרבות"
        ),
        CategoryOption(
            id: "workshop",
            localizationKey: "category_workshop",
            fallbackTitle: "סדנה"
        ),
        CategoryOption(
            id: "vacation",
            localizationKey: "category_vacation",
            fallbackTitle: "חופשה"
        ),
        CategoryOption(
            id: "sport",
            localizationKey: "category_sport",
            fallbackTitle: "ספורט"
        ),
        CategoryOption(
            id: "home_evening",
            localizationKey: "category_home_evening",
            fallbackTitle: "ערב ביתי"
        ),
        CategoryOption(
            id: "other",
            localizationKey: "category_other",
            fallbackTitle: "אחר"
        )
    ]

    private var selectedCategoryID = "all"

    private var experiences: [Experience] = []
    private var filteredExperiences: [Experience] = []

    private lazy var dateFormatter: DateFormatter = {
        let formatter = DateFormatter()

        formatter.locale = Locale.current
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        return formatter
    }()

    // MARK: - Life Cycle

    override func viewDidLoad() {
        super.viewDidLoad()

        configureScreen()
        configureSegmentedControlTitles()
        styleSegmentedControl()
        configureTableView()
        configureCategoryMenu()
        configureGroupMenu()
        updateCategoryButtonTitle()
        applyFilters()
    }

    override func viewWillAppear(
        _ animated: Bool
    ) {
        super.viewWillAppear(animated)

        startObservingExperiences()
    }

    override func viewDidDisappear(
        _ animated: Bool
    ) {
        super.viewDidDisappear(animated)

        experienceService
            .stopObservingExperiences()
    }

    // MARK: - Navigation

    override func prepare(
        for segue: UIStoryboardSegue,
        sender: Any?
    ) {
        guard
            segue.identifier ==
                "showAddEditExperience",
            let destination =
                segue.destination
                    as? AddEditExperienceViewController
        else {
            return
        }

        destination.selectedGroup =
            selectedGroup

        destination.experienceToEdit =
            sender as? Experience

        destination.onExperienceSaved = {
            [weak self] savedExperience in

            guard let self else {
                return
            }

            if let existingIndex =
                self.experiences.firstIndex(
                    where: {
                        $0.id == savedExperience.id
                    }
                ) {

                self.experiences[existingIndex] =
                    savedExperience
            } else {
                self.experiences.append(
                    savedExperience
                )
            }

            self.selectedCategoryID = "all"

            switch savedExperience.status {
            case .unscheduled:
                self.statusSegmentedControl
                    .selectedSegmentIndex = 0

            case .scheduled:
                self.statusSegmentedControl
                    .selectedSegmentIndex = 1

            case .completed:
                self.statusSegmentedControl
                    .selectedSegmentIndex = 2
            }

            self.updateCategoryButtonTitle()
            self.configureCategoryMenu()
            self.applyFilters()
        }

        destination.onExperienceDeleted = {
            [weak self] experienceID in

            guard let self else {
                return
            }

            self.experiences.removeAll {
                $0.id == experienceID
            }

            self.applyFilters()
        }
    }

    // MARK: - Actions

    @IBAction func statusSegmentedControlChanged(
        _ sender: UISegmentedControl
    ) {
        applyFilters()
    }

    // MARK: - Configuration

    private func configureScreen() {
        let titleLabel = UILabel()

        titleLabel.text =
            selectedGroup?.name

        let baseFont = UIFont.systemFont(
            ofSize: 24,
            weight: .bold
        )

        titleLabel.font = UIFontMetrics(
            forTextStyle: .title2
        ).scaledFont(
            for: baseFont
        )

        titleLabel.textColor =
            UIColor(named: "AppTextPrimary")
            ?? .label

        titleLabel.textAlignment = .center

        titleLabel
            .adjustsFontForContentSizeCategory =
            true

        titleLabel.numberOfLines = 1

        titleLabel.lineBreakMode =
            .byTruncatingTail

        navigationItem.titleView =
            titleLabel

        navigationItem.largeTitleDisplayMode =
            .never

        groupMenuButtonItem.accessibilityLabel =
            localizedString(
                key: "group_menu_accessibility",
                fallback: "תפריט קבוצה"
            )
    }

    private func configureSegmentedControlTitles() {
        statusSegmentedControl.setTitle(
            localizedString(
                key: "status_unscheduled",
                fallback: "לא מתוכנן"
            ),
            forSegmentAt: 0
        )

        statusSegmentedControl.setTitle(
            localizedString(
                key: "status_scheduled",
                fallback: "נקבע"
            ),
            forSegmentAt: 1
        )

        statusSegmentedControl.setTitle(
            localizedString(
                key: "status_completed",
                fallback: "הושלם"
            ),
            forSegmentAt: 2
        )
    }

    private func styleSegmentedControl() {
        let normalBaseFont = UIFont.systemFont(
            ofSize: 17,
            weight: .semibold
        )

        let selectedBaseFont = UIFont.systemFont(
            ofSize: 17,
            weight: .bold
        )

        let normalFont = UIFontMetrics(
            forTextStyle: .body
        ).scaledFont(
            for: normalBaseFont
        )

        let selectedFont = UIFontMetrics(
            forTextStyle: .body
        ).scaledFont(
            for: selectedBaseFont
        )

        statusSegmentedControl
            .setTitleTextAttributes(
                [
                    .foregroundColor:
                        UIColor(
                            named: "AppTextPrimary"
                        ) ?? .label,

                    .font: normalFont
                ],
                for: .normal
            )

        statusSegmentedControl
            .setTitleTextAttributes(
                [
                    .foregroundColor:
                        UIColor(
                            named: "AppPrimary"
                        ) ?? .systemOrange,

                    .font: selectedFont
                ],
                for: .selected
            )
    }

    private func configureTableView() {
        tableView.dataSource = self
        tableView.delegate = self

        tableView.rowHeight =
            UITableView.automaticDimension

        tableView.estimatedRowHeight = 68
    }

    private func configureCategoryMenu() {
        let actions = categories.map {
            category in

            UIAction(
                title:
                    category.localizedTitle,
                state:
                    category.id ==
                        selectedCategoryID
                    ? .on
                    : .off
            ) { [weak self] _ in
                self?.selectCategory(
                    withID: category.id
                )
            }
        }

        categoryButton.menu = UIMenu(
            title: localizedString(
                key: "category_menu_title",
                fallback: "בחירת קטגוריה"
            ),
            children: actions
        )

        categoryButton
            .showsMenuAsPrimaryAction =
            true
    }

    private func configureGroupMenu() {
        let addExperienceAction = UIAction(
            title: localizedString(
                key:
                    "group_action_add_experience",
                fallback: "הוספת חוויה"
            )
        ) { [weak self] _ in
            self?.showAddExperienceScreen()
        }

        let showJoinCodeAction = UIAction(
            title: localizedString(
                key:
                    "group_action_show_join_code",
                fallback:
                    "הצגת קוד הצטרפות"
            )
        ) { [weak self] _ in
            self?.showJoinCode()
        }

        let leaveGroupAction = UIAction(
            title: localizedString(
                key: "group_action_leave",
                fallback: "עזיבת הקבוצה"
            ),
            attributes: .destructive
        ) { [weak self] _ in
            self?.confirmLeaveGroup()
        }

        let deleteGroupAction = UIAction(
            title: localizedString(
                key: "group_action_delete",
                fallback: "מחיקת הקבוצה"
            ),
            attributes: .destructive
        ) { [weak self] _ in
            self?.confirmDeleteGroup()
        }

        let destructiveActionsMenu = UIMenu(
            title: "",
            options: .displayInline,
            children: [
                leaveGroupAction,
                deleteGroupAction
            ]
        )

        groupMenuButtonItem.menu = UIMenu(
            title: "",
            children: [
                addExperienceAction,
                showJoinCodeAction,
                destructiveActionsMenu
            ]
        )
    }

    // MARK: - Firebase Experiences

    private func startObservingExperiences() {
        guard let selectedGroup else {
            experiences = []
            filteredExperiences = []
            hasLoadedExperiences = true

            tableView.reloadData()
            updateEmptyState()

            return
        }

        hasLoadedExperiences = false
        updateEmptyState()

        experienceService.observeExperiences(
            groupID: selectedGroup.id
        ) { [weak self] result in

            guard let self else {
                return
            }

            switch result {
            case .success(let loadedExperiences):
                self.experiences =
                    loadedExperiences

                self.hasLoadedExperiences =
                    true

                self.applyFilters()

                self.synchronizeNotifications(
                    with: loadedExperiences
                )

            case .failure(let error):
                self.experiences = []
                self.filteredExperiences = []
                self.hasLoadedExperiences = true

                self.tableView.reloadData()
                self.updateEmptyState()

                self.showSimpleAlert(
                    title: self.localizedString(
                        key:
                            "experiences_load_error_title",
                        fallback:
                            "לא ניתן לטעון את החוויות"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    private func synchronizeNotifications(
        with loadedExperiences: [Experience]
    ) {
        guard
            let groupID = selectedGroup?.id,
            !groupID.isEmpty
        else {
            return
        }

        notificationService
            .synchronizeNotifications(
                for: loadedExperiences,
                groupID: groupID
            ) { result in
                switch result {
                case .success:
                    break

                case .failure(let error):
                    if let notificationError =
                        error as? NotificationServiceError {

                        switch notificationError {
                        case .authorizationNotGranted:
                            return

                        case .invalidGroupID:
                            break
                        }
                    }

                    print(
                        "Notification synchronization error: \(error.localizedDescription)"
                    )
                }
            }
    }

    private func updateEmptyState() {
        guard
            hasLoadedExperiences,
            filteredExperiences.isEmpty
        else {
            tableView.backgroundView = nil
            return
        }

        let emptyStateLabel = UILabel()

        emptyStateLabel.text =
            emptyStateText()

        emptyStateLabel.textAlignment =
            .center

        emptyStateLabel.numberOfLines = 0

        emptyStateLabel.font =
            .preferredFont(
                forTextStyle: .body
            )

        emptyStateLabel.textColor =
            UIColor(
                named: "AppTextSecondary"
            ) ?? .secondaryLabel

        emptyStateLabel
            .adjustsFontForContentSizeCategory =
            true

        tableView.backgroundView =
            emptyStateLabel
    }

    private func emptyStateText() -> String {
        if selectedCategoryID != "all" {
            return localizedString(
                key:
                    "no_experiences_for_category",
                fallback:
                    "לא נמצאו חוויות בקטגוריה שנבחרה."
            )
        }

        switch statusForSelectedSegment() {
        case .unscheduled:
            return localizedString(
                key:
                    "no_unscheduled_experiences",
                fallback:
                    "עדיין אין חוויות לא מתוכננות.\nאפשר להוסיף חוויה חדשה דרך תפריט הקבוצה."
            )

        case .scheduled:
            return localizedString(
                key:
                    "no_scheduled_experiences",
                fallback:
                    "עדיין אין חוויות שנקבע להן מועד."
            )

        case .completed:
            return localizedString(
                key:
                    "no_completed_experiences",
                fallback:
                    "עדיין אין חוויות שהושלמו."
            )
        }
    }

    // MARK: - Group Actions

    private func showAddExperienceScreen() {
        performSegue(
            withIdentifier:
                "showAddEditExperience",
            sender: nil
        )
    }

    private func showJoinCode() {
        guard
            let selectedGroup,
            !selectedGroup.joinCode.isEmpty
        else {
            showSimpleAlert(
                title: localizedString(
                    key: "join_code_title",
                    fallback: "קוד הצטרפות"
                ),
                message: localizedString(
                    key:
                        "join_code_not_found_message",
                    fallback:
                        "לא נמצא קוד הצטרפות עבור הקבוצה."
                )
            )

            return
        }

        let message = String(
            format: localizedString(
                key: "join_code_format",
                fallback:
                    "קוד ההצטרפות לקבוצה:\n%@"
            ),
            selectedGroup.joinCode
        )

        showSimpleAlert(
            title: localizedString(
                key: "join_code_title",
                fallback: "קוד הצטרפות"
            ),
            message: message
        )
    }

    private func confirmLeaveGroup() {
        guard !isGroupActionInProgress else {
            return
        }

        let alert = UIAlertController(
            title: localizedString(
                key: "leave_group_title",
                fallback: "עזיבת הקבוצה"
            ),
            message: localizedString(
                key: "leave_group_message",
                fallback:
                    "האם לצאת מהקבוצה? לאחר מכן היא לא תופיע ברשימת הקבוצות שלך."
            ),
            preferredStyle: .alert
        )

        let leaveAction = UIAlertAction(
            title: localizedString(
                key: "leave_group_confirm",
                fallback: "עזיבה"
            ),
            style: .destructive
        ) { [weak self] _ in
            self?.leaveSelectedGroup()
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "ביטול"
            ),
            style: .cancel
        )

        alert.addAction(leaveAction)
        alert.addAction(cancelAction)

        present(
            alert,
            animated: true
        )
    }

    private func leaveSelectedGroup() {
        guard
            !isGroupActionInProgress,
            let selectedGroup
        else {
            return
        }

        setGroupActionInProgress(true)

        groupService.leaveGroup(
            selectedGroup
        ) { [weak self] result in

            guard let self else {
                return
            }

            self.setGroupActionInProgress(
                false
            )

            switch result {
            case .success:
                self.notificationService
                    .cancelNotifications(
                        forGroupID:
                            selectedGroup.id
                    )

                self.returnToGroupsScreen()

            case .failure(let error):
                self.showSimpleAlert(
                    title: self.localizedString(
                        key:
                            "leave_group_error_title",
                        fallback:
                            "לא ניתן לעזוב את הקבוצה"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    private func confirmDeleteGroup() {
        guard !isGroupActionInProgress else {
            return
        }

        let alert = UIAlertController(
            title: localizedString(
                key: "delete_group_title",
                fallback: "מחיקת הקבוצה"
            ),
            message: localizedString(
                key: "delete_group_message",
                fallback:
                    "האם למחוק את הקבוצה עבור כל חברי הקבוצה? לא ניתן לבטל פעולה זו."
            ),
            preferredStyle: .alert
        )

        let deleteAction = UIAlertAction(
            title: localizedString(
                key: "delete_group_confirm",
                fallback: "מחיקה"
            ),
            style: .destructive
        ) { [weak self] _ in
            self?.deleteSelectedGroup()
        }

        let cancelAction = UIAlertAction(
            title: localizedString(
                key: "common_cancel",
                fallback: "ביטול"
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

    private func deleteSelectedGroup() {
        guard
            !isGroupActionInProgress,
            let selectedGroup
        else {
            return
        }

        setGroupActionInProgress(true)

        groupService.deleteGroup(
            selectedGroup
        ) { [weak self] result in

            guard let self else {
                return
            }

            self.setGroupActionInProgress(
                false
            )

            switch result {
            case .success:
                self.notificationService
                    .cancelNotifications(
                        forGroupID:
                            selectedGroup.id
                    )

                self.returnToGroupsScreen()

            case .failure(let error):
                self.showSimpleAlert(
                    title: self.localizedString(
                        key:
                            "delete_group_error_title",
                        fallback:
                            "לא ניתן למחוק את הקבוצה"
                    ),
                    message:
                        error.localizedDescription
                )
            }
        }
    }

    private func setGroupActionInProgress(
        _ isInProgress: Bool
    ) {
        isGroupActionInProgress =
            isInProgress

        groupMenuButtonItem.isEnabled =
            !isInProgress
    }

    private func returnToGroupsScreen() {
        navigationController?
            .popViewController(
                animated: true
            )
    }

    // MARK: - Filtering

    private func selectCategory(
        withID categoryID: String
    ) {
        selectedCategoryID = categoryID

        updateCategoryButtonTitle()
        configureCategoryMenu()
        applyFilters()
    }

    private func applyFilters() {
        guard let selectedGroup else {
            filteredExperiences = []

            tableView.reloadData()
            updateEmptyState()

            return
        }

        let selectedStatus =
            statusForSelectedSegment()

        filteredExperiences =
            experiences.filter { experience in

                let belongsToSelectedGroup =
                    experience.groupID ==
                        selectedGroup.id

                let matchesSelectedStatus =
                    experience.status ==
                        selectedStatus

                let matchesSelectedCategory =
                    selectedCategoryID == "all"
                    || categoryID(
                        for: experience.category
                    ) == selectedCategoryID

                return belongsToSelectedGroup
                    && matchesSelectedStatus
                    && matchesSelectedCategory
            }

        sortFilteredExperiences(
            for: selectedStatus
        )

        tableView.reloadData()
        updateEmptyState()
    }

    private func sortFilteredExperiences(
        for status: ExperienceStatus
    ) {
        switch status {
        case .unscheduled:
            filteredExperiences.sort {
                firstExperience,
                secondExperience in

                firstExperience.createdAt >
                    secondExperience.createdAt
            }

        case .scheduled:
            filteredExperiences.sort {
                guard
                    let firstDate =
                        $0.experienceDate,
                    let secondDate =
                        $1.experienceDate
                else {
                    return $0.experienceDate != nil
                }

                return firstDate < secondDate
            }

        case .completed:
            filteredExperiences.sort {
                guard
                    let firstDate =
                        $0.completedAt,
                    let secondDate =
                        $1.completedAt
                else {
                    return $0.completedAt != nil
                }

                return firstDate > secondDate
            }
        }
    }

    private func statusForSelectedSegment()
        -> ExperienceStatus {

        switch statusSegmentedControl
            .selectedSegmentIndex {

        case 0:
            return .unscheduled

        case 1:
            return .scheduled

        default:
            return .completed
        }
    }

    private func categoryID(
        for category: ExperienceCategory
    ) -> String {
        switch category {
        case .food:
            return "food"

        case .tripNature:
            return "trip_nature"

        case .show:
            return "show"

        case .activity:
            return "activity"

        case .culture:
            return "culture"

        case .workshop:
            return "workshop"

        case .vacation:
            return "vacation"

        case .sport:
            return "sport"

        case .homeEvening:
            return "home_evening"

        case .other:
            return "other"
        }
    }

    // MARK: - Display Text

    private func detailsText(
        for experience: Experience
    ) -> String {
        let categoryTitle =
            localizedCategoryTitle(
                for: experience.category
            )

        switch experience.status {
        case .unscheduled:
            if let planningReminderDate =
                experience.planningReminderDate {

                let dateText =
                    dateFormatter.string(
                        from:
                            planningReminderDate
                    )

                let format = localizedString(
                    key:
                        "experience_planning_reminder_details_format",
                    fallback:
                        "%@ · תזכורת לתכנון: %@"
                )

                return String(
                    format: format,
                    categoryTitle,
                    dateText
                )
            }

            return categoryTitle

        case .scheduled:
            guard
                let experienceDate =
                    experience.experienceDate
            else {
                return categoryTitle
            }

            let dateText =
                dateFormatter.string(
                    from: experienceDate
                )

            let format = localizedString(
                key:
                    "experience_scheduled_details_format",
                fallback: "%@ · %@"
            )

            return String(
                format: format,
                categoryTitle,
                dateText
            )

        case .completed:
            let completedDate =
                experience.completedAt
                ?? experience.experienceDate

            guard let completedDate else {
                return categoryTitle
            }

            let dateText =
                dateFormatter.string(
                    from: completedDate
                )

            let format = localizedString(
                key:
                    "experience_completed_details_format",
                fallback: "%@ · הושלם ב־%@"
            )

            return String(
                format: format,
                categoryTitle,
                dateText
            )
        }
    }

    private func localizedCategoryTitle(
        for category: ExperienceCategory
    ) -> String {
        let id = categoryID(
            for: category
        )

        return categories.first(
            where: {
                $0.id == id
            }
        )?.localizedTitle ?? ""
    }

    private func updateCategoryButtonTitle() {
        guard
            let selectedCategory =
                categories.first(
                    where: {
                        $0.id ==
                            selectedCategoryID
                    }
                )
        else {
            return
        }

        let format = localizedString(
            key: "category_filter_format",
            fallback: "קטגוריה: %@"
        )

        let buttonTitle = String(
            format: format,
            selectedCategory.localizedTitle
        )

        if var configuration =
            categoryButton.configuration {

            configuration.title =
                buttonTitle

            categoryButton.configuration =
                configuration
        } else {
            categoryButton.setTitle(
                buttonTitle,
                for: .normal
            )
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

        let confirmAction = UIAlertAction(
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

// MARK: - UITableViewDataSource

extension ExperiencesViewController:
    UITableViewDataSource {

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        filteredExperiences.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard
            filteredExperiences.indices
                .contains(indexPath.row),
            let cell =
                tableView.dequeueReusableCell(
                    withIdentifier:
                        "ExperienceCell",
                    for: indexPath
                ) as? ExperienceTableViewCell
        else {
            return UITableViewCell()
        }

        let experience =
            filteredExperiences[indexPath.row]

        cell.configure(
            title: experience.title,
            details: detailsText(
                for: experience
            )
        )

        return cell
    }
}

// MARK: - UITableViewDelegate

extension ExperiencesViewController:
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
            filteredExperiences.indices
                .contains(indexPath.row)
        else {
            return
        }

        let selectedExperience =
            filteredExperiences[indexPath.row]

        performSegue(
            withIdentifier:
                "showAddEditExperience",
            sender: selectedExperience
        )
    }
}
