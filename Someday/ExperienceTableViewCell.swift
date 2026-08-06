import UIKit

class ExperienceTableViewCell: UITableViewCell {

    // MARK: - Outlets

    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var detailsLabel: UILabel!

    // MARK: - Configuration

    func configure(
        title: String,
        details: String
    ) {
        titleLabel.text = title
        detailsLabel.text = details
    }
}
