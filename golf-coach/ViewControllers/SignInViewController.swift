import AuthenticationServices
import Combine
import UIKit

@MainActor
final class SignInViewController: UIViewController {
    var onSignIn: ((AuthUser) -> Void)?

    private let auth: any AuthProviding
    private let impact = UIImpactFeedbackGenerator(style: .light)
    private let success = UINotificationFeedbackGenerator()

    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Golf Coach"
        label.font = DesignSystem.Typography.title
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private lazy var taglineLabel: UILabel = {
        let label = UILabel()
        label.text = "Brutally honest swing grades, one clip at a time."
        label.font = .preferredFont(forTextStyle: .body)
        label.textColor = DesignSystem.Colors.secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private lazy var siwaButton: ASAuthorizationAppleIDButton = {
        let button = ASAuthorizationAppleIDButton(type: .signIn, style: .black)
        button.cornerRadius = DesignSystem.Layout.pillCornerRadius
        button.addAction(UIAction { [weak self] _ in self?.startSignIn() }, for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()

    private lazy var spinner: UIActivityIndicatorView = {
        let v = UIActivityIndicatorView(style: .medium)
        v.translatesAutoresizingMaskIntoConstraints = false
        v.hidesWhenStopped = true
        return v
    }()

    private lazy var errorLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = DesignSystem.Colors.danger
        label.textAlignment = .center
        label.numberOfLines = 0
        label.alpha = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    init(auth: any AuthProviding = AuthService.shared) {
        self.auth = auth
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background

        let headerStack = UIStackView(arrangedSubviews: [titleLabel, taglineLabel])
        headerStack.axis = .vertical
        headerStack.spacing = 12
        headerStack.alignment = .fill
        headerStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(headerStack)
        view.addSubview(siwaButton)
        view.addSubview(spinner)
        view.addSubview(errorLabel)

        NSLayoutConstraint.activate([
            headerStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 32),
            headerStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -32),
            headerStack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -120),

            siwaButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 32),
            siwaButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -32),
            siwaButton.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 40),
            siwaButton.heightAnchor.constraint(equalToConstant: 52),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.topAnchor.constraint(equalTo: siwaButton.bottomAnchor, constant: 24),

            errorLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 32),
            errorLabel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -32),
            errorLabel.topAnchor.constraint(equalTo: spinner.bottomAnchor, constant: 16),
        ])
    }

    private func startSignIn() {
        impact.impactOccurred()
        siwaButton.isEnabled = false
        siwaButton.alpha = 0.6
        spinner.startAnimating()
        UIView.animate(withDuration: 0.2) { self.errorLabel.alpha = 0 }
        AppLogger.info("siwa: starting", category: .auth)
        Task { [weak self] in
            guard let self else { return }
            do {
                let user = try await self.auth.signIn(presenter: self)
                AppLogger.info("siwa: success for \(user.id)", category: .auth)
                self.success.notificationOccurred(.success)
                self.onSignIn?(user)
            } catch AuthError.canceled {
                AppLogger.info("siwa: user canceled", category: .auth)
                self.resetButton()
            } catch {
                AppLogger.error("siwa: \(error)", category: .auth)
                self.errorLabel.text = "Sign-in failed. \(error.localizedDescription)"
                UIView.animate(withDuration: 0.25) { self.errorLabel.alpha = 1 }
                self.resetButton()
                self.success.notificationOccurred(.error)
            }
        }
    }

    private func resetButton() {
        siwaButton.isEnabled = true
        spinner.stopAnimating()
        UIView.animate(withDuration: 0.2) { self.siwaButton.alpha = 1 }
    }
}

extension SignInViewController: ASAuthorizationControllerPresentationContextProviding {
    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            view.window ?? ASPresentationAnchor()
        }
    }
}
