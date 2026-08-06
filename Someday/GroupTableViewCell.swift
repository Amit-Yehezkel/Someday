import UIKit

class GroupTableViewCell: UITableViewCell {

    // MARK: - Outlets

    @IBOutlet weak var summaryLabel: UILabel!
    @IBOutlet weak var nameLabel: UILabel!

    // MARK: - Configuration

    func configure(with group: Group) {
        nameLabel.text = group.name

        var summaryParts: [String] = []

        if group.unscheduledCount > 0 {
            let unscheduledFormat =
                localizedString(
                    key: "group_unscheduled_count_format",
                    fallback: "%d לא מתוכננות"
                )

            let unscheduledText =
                String(
                    format: unscheduledFormat,
                    group.unscheduledCount
                )

            summaryParts.append(
                unscheduledText
            )
        }

        if group.scheduledCount > 0 {
            let scheduledFormat =
                localizedString(
                    key: "group_scheduled_count_format",
                    fallback: "%d נקבעו"
                )

            let scheduledText =
                String(
                    format: scheduledFormat,
                    group.scheduledCount
                )

            summaryParts.append(
                scheduledText
            )
        }

        if summaryParts.isEmpty {
            summaryLabel.text =
                localizedString(
                    key: "group_no_experiences_message",
                    fallback: "עדיין אין חוויות"
                )
        } else {
            summaryLabel.text =
                summaryParts.joined(
                    separator: " · "
                )
        }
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
