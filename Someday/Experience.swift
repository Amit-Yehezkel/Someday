import Foundation

enum ExperienceStatus: String {
    case unscheduled
    case scheduled
    case completed
}

enum ExperienceCategory: String {
    case food
    case tripNature = "trip_nature"
    case show
    case activity
    case culture
    case workshop
    case vacation
    case sport
    case homeEvening = "home_evening"
    case other
}

struct Experience {

    let id: String
    let groupID: String

    var title: String
    var category: ExperienceCategory
    var status: ExperienceStatus

    var experienceDate: Date?
    var planningReminderDate: Date?
    var reminderDate: Date?

    var link: String?
    var notes: [ExperienceNote]

    var completedAt: Date?
    var completedBy: String?
    var completedByName: String?

    let createdBy: String
    let createdByName: String
    let createdAt: Date

    var updatedAt: Date

    init(
        id: String,
        groupID: String,
        title: String,
        category: ExperienceCategory,
        status: ExperienceStatus,
        experienceDate: Date?,
        planningReminderDate: Date?,
        reminderDate: Date?,
        link: String? = nil,
        notes: [ExperienceNote]? = nil,
        completedAt: Date? = nil,
        completedBy: String? = nil,
        completedByName: String? = nil,
        createdBy: String = "",
        createdByName: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.groupID = groupID

        self.title = title
        self.category = category
        self.status = status

        self.experienceDate = experienceDate
        self.planningReminderDate =
            planningReminderDate
        self.reminderDate = reminderDate

        self.link = link
        self.notes = notes ?? []

        self.completedAt = completedAt
        self.completedBy = completedBy
        self.completedByName = completedByName

        self.createdBy = createdBy
        self.createdByName = createdByName
        self.createdAt = createdAt

        self.updatedAt = updatedAt
    }
}
