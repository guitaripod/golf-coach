import UIKit

@MainActor
final class RootTabBarController: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.tintColor = DesignSystem.Colors.accent
        viewControllers = [
            wrap(RecordViewController(), title: "Record", systemImage: "figure.golf"),
            wrap(LibraryViewController(), title: "Library", systemImage: "tray.full"),
            wrap(ProgressViewController(), title: "Progress", systemImage: "chart.line.uptrend.xyaxis"),
            wrap(MeViewController(), title: "Me", systemImage: "person.circle"),
        ]
    }

    private func wrap(_ vc: UIViewController, title: String, systemImage: String) -> UINavigationController {
        let nav = MorphNavigationController(rootViewController: vc)
        vc.title = title
        vc.tabBarItem = UITabBarItem(title: title, image: UIImage(systemName: systemImage), selectedImage: nil)
        return nav
    }
}
