import UIKit

@MainActor
final class PhaseDetailPageViewController: UIPageViewController {
    private let detailVCs: [PhaseDetailViewController]

    init(models: [PhaseDetailViewController.Model], startingIndex: Int) {
        self.detailVCs = models.map(PhaseDetailViewController.init)
        super.init(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            options: [.interPageSpacing: NSNumber(value: 16)]
        )
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 24
            sheet.prefersEdgeAttachedInCompactHeight = true
            sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = true
        }
        let initialIndex = min(max(0, startingIndex), max(0, detailVCs.count - 1))
        if detailVCs.indices.contains(initialIndex) {
            setViewControllers([detailVCs[initialIndex]], direction: .forward, animated: false)
        }
        dataSource = self
        delegate = self
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
    }
}

extension PhaseDetailPageViewController: UIPageViewControllerDataSource, UIPageViewControllerDelegate {
    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerBefore viewController: UIViewController
    ) -> UIViewController? {
        guard let current = viewController as? PhaseDetailViewController,
              let idx = detailVCs.firstIndex(where: { $0 === current }),
              idx > 0 else { return nil }
        return detailVCs[idx - 1]
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerAfter viewController: UIViewController
    ) -> UIViewController? {
        guard let current = viewController as? PhaseDetailViewController,
              let idx = detailVCs.firstIndex(where: { $0 === current }),
              idx < detailVCs.count - 1 else { return nil }
        return detailVCs[idx + 1]
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        guard completed else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
