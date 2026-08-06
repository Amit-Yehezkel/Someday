import Foundation

struct Group {

    let id: String
    let name: String

    let joinCode: String
    let createdBy: String
    let createdAt: Date

    let unscheduledCount: Int
    let scheduledCount: Int
    let completedCount: Int

    init(
        id: String,
        name: String,
        joinCode: String = "",
        createdBy: String = "",
        createdAt: Date = Date(),
        unscheduledCount: Int,
        scheduledCount: Int,
        completedCount: Int = 0
    ) {
        self.id = id
        self.name = name
        self.joinCode = joinCode
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.unscheduledCount = unscheduledCount
        self.scheduledCount = scheduledCount
        self.completedCount = completedCount
    }
}
