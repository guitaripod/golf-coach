import UIKit

@MainActor
final class MorphNavigationController: UINavigationController {
    override func viewDidLoad() {
        super.viewDidLoad()
        navigationBar.prefersLargeTitles = false
        view.backgroundColor = DesignSystem.Colors.background
    }
}
