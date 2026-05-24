import UIKit

@MainActor
final class ScorecardNotesCardView: UIControl {
    private let headerLabel = UILabel()
    private let iconView = UIImageView()
    private let bodyLabel = UILabel()
    private let chevron = UIImageView()
    private let stripe = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DesignSystem.Colors.surface
        layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        layer.cornerCurve = .continuous

        stripe.translatesAutoresizingMaskIntoConstraints = false
        stripe.backgroundColor = DesignSystem.Colors.accent
        stripe.layer.cornerRadius = 2

        iconView.image = UIImage(
            systemName: "square.and.pencil",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        )
        iconView.tintColor = DesignSystem.Colors.accent
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.isUserInteractionEnabled = false

        headerLabel.text = "Your notes"
        headerLabel.font = DesignSystem.Typography.cardTitle
        headerLabel.textColor = DesignSystem.Colors.label
        headerLabel.translatesAutoresizingMaskIntoConstraints = false
        headerLabel.isUserInteractionEnabled = false

        bodyLabel.font = .preferredFont(forTextStyle: .subheadline)
        bodyLabel.textColor = DesignSystem.Colors.secondaryLabel
        bodyLabel.numberOfLines = 0
        bodyLabel.translatesAutoresizingMaskIntoConstraints = false
        bodyLabel.isUserInteractionEnabled = false

        chevron.image = UIImage(
            systemName: "chevron.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        )
        chevron.tintColor = DesignSystem.Colors.tertiaryLabel
        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.isUserInteractionEnabled = false

        let header = UIStackView(arrangedSubviews: [iconView, headerLabel, UIView(), chevron])
        header.axis = .horizontal
        header.spacing = 8
        header.alignment = .center
        header.translatesAutoresizingMaskIntoConstraints = false
        header.isUserInteractionEnabled = false

        let column = UIStackView(arrangedSubviews: [header, bodyLabel])
        column.axis = .vertical
        column.spacing = 6
        column.alignment = .fill
        column.translatesAutoresizingMaskIntoConstraints = false
        column.isUserInteractionEnabled = false

        addSubview(stripe)
        addSubview(column)

        NSLayoutConstraint.activate([
            stripe.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            stripe.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            stripe.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stripe.widthAnchor.constraint(equalToConstant: 4),

            column.leadingAnchor.constraint(equalTo: stripe.trailingAnchor, constant: 12),
            column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            column.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            column.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
        ])

        addAction(UIAction { _ in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }, for: .touchUpInside)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.1) {
                self.alpha = self.isHighlighted ? 0.7 : 1
            }
        }
    }

    func configure(note: String?) {
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty {
            bodyLabel.text = trimmed
            bodyLabel.textColor = DesignSystem.Colors.label
            stripe.backgroundColor = DesignSystem.Colors.success
            iconView.tintColor = DesignSystem.Colors.success
            headerLabel.text = "Your notes"
        } else {
            bodyLabel.text = "Tap to add a note about this swing — what felt right, what to remember next time."
            bodyLabel.textColor = DesignSystem.Colors.tertiaryLabel
            stripe.backgroundColor = DesignSystem.Colors.accent
            iconView.tintColor = DesignSystem.Colors.accent
            headerLabel.text = "Add a note"
        }
    }
}

@MainActor
final class ScorecardNoteEditorViewController: UIViewController {
    var onSave: ((String?) -> Void)?

    private let initialNote: String?
    private let textView = UITextView()
    private let placeholderLabel = UILabel()
    private let counterLabel = UILabel()

    init(initialNote: String?) {
        self.initialNote = initialNote
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        title = "Note"
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            systemItem: .cancel,
            primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) }
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            systemItem: .done,
            primaryAction: UIAction { [weak self] _ in self?.handleSave() }
        )

        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.font = .preferredFont(forTextStyle: .body)
        textView.text = initialNote ?? ""
        textView.backgroundColor = DesignSystem.Colors.surface
        textView.layer.cornerRadius = DesignSystem.Layout.cardCornerRadius
        textView.layer.cornerCurve = .continuous
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        textView.delegate = self
        textView.keyboardDismissMode = .interactive

        placeholderLabel.text = "What felt right? What needs work next time?"
        placeholderLabel.font = .preferredFont(forTextStyle: .body)
        placeholderLabel.textColor = DesignSystem.Colors.tertiaryLabel
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        placeholderLabel.isUserInteractionEnabled = false
        placeholderLabel.numberOfLines = 0
        placeholderLabel.isHidden = !textView.text.isEmpty

        counterLabel.font = .preferredFont(forTextStyle: .caption2)
        counterLabel.textColor = DesignSystem.Colors.tertiaryLabel
        counterLabel.translatesAutoresizingMaskIntoConstraints = false
        updateCounter()

        view.addSubview(textView)
        textView.addSubview(placeholderLabel)
        view.addSubview(counterLabel)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            textView.bottomAnchor.constraint(equalTo: counterLabel.topAnchor, constant: -8),

            placeholderLabel.topAnchor.constraint(equalTo: textView.topAnchor, constant: 20),
            placeholderLabel.leadingAnchor.constraint(equalTo: textView.leadingAnchor, constant: 16),
            placeholderLabel.trailingAnchor.constraint(equalTo: textView.trailingAnchor, constant: -16),

            counterLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            counterLabel.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -12),
        ])

        DispatchQueue.main.async { [weak self] in
            self?.textView.becomeFirstResponder()
        }
    }

    private func handleSave() {
        let trimmed = textView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onSave?(trimmed.isEmpty ? nil : trimmed)
        dismiss(animated: true)
    }

    private func updateCounter() {
        let count = textView.text.count
        counterLabel.text = "\(count) char\(count == 1 ? "" : "s")"
    }
}

extension ScorecardNoteEditorViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        placeholderLabel.isHidden = !textView.text.isEmpty
        updateCounter()
    }
}
