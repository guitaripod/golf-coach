import UIKit

@MainActor
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.tintColor = DesignSystem.Colors.accent
        rootRoute(window: window)
        window.makeKeyAndVisible()
        self.window = window
    }

    private func rootRoute(window: UIWindow) {
        if AuthService.shared.token() != nil {
            AuthService.shared.ensureCurrentUserRow()
            installRoot(window: window)
            Task { await AuthService.shared.refreshMe() }
        } else {
            installSignIn(window: window)
        }
    }

    private func installSignIn(window: UIWindow) {
        let vc = SignInViewController()
        vc.onSignIn = { [weak self, weak window] _ in
            guard let window else { return }
            self?.installRoot(window: window)
        }
        window.rootViewController = vc
    }

    private func installRoot(window: UIWindow) {
        let tab = RootTabBarController()
        if let nav = tab.viewControllers?.last as? UINavigationController,
           let me = nav.viewControllers.first as? MeViewController {
            me.onSignOut = { [weak self, weak window] in
                guard let window else { return }
                self?.installSignIn(window: window)
            }
        }
        window.rootViewController = tab
    }
}
