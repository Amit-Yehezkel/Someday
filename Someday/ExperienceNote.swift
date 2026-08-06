import Foundation

struct ExperienceNote {

    let id: String
    let userID: String
    let userName: String

    var text: String

    let createdAt: Date
    var updatedAt: Date

    init(
        id: String,
        userID: String,
        userName: String,
        text: String,
        createdAt: Date,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.userID = userID
        self.userName = userName
        self.text = text
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}
