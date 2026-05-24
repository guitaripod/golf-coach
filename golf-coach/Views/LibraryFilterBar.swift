import UIKit

@MainActor
final class LibraryFilterBar: UIView {
    enum ChipKind: Hashable {
        case all
        case favorites
        case club(String)

        var title: String {
            switch self {
            case .all: "All"
            case .favorites: "Favorites"
            case .club(let name): name
            }
        }

        var systemImage: String? {
            switch self {
            case .all: nil
            case .favorites: "star.fill"
            case .club: nil
            }
        }
    }

    var onSelect: ((ChipKind) -> Void)?

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private var chipViews: [ChipKind: FilterChipButton] = [:]
    private var orderedKinds: [ChipKind] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear

        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.contentInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        addSubview(scrollView)

        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),

            heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(clubs: [String], filter: LibraryViewModel.Filter) {
        var kinds: [ChipKind] = [.all, .favorites]
        kinds.append(contentsOf: clubs.map { .club($0) })
        if kinds != orderedKinds {
            stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            chipViews.removeAll()
            for kind in kinds {
                let chip = FilterChipButton()
                chip.configure(kind: kind, selected: false)
                chip.tapHandler = { [weak self] in
                    self?.handleTap(kind: kind)
                }
                stack.addArrangedSubview(chip)
                chipViews[kind] = chip
            }
            orderedKinds = kinds
        }
        let activeKind = currentKind(for: filter)
        for (kind, chip) in chipViews {
            chip.setSelectedState(kind == activeKind, animated: true)
        }
    }

    private func currentKind(for filter: LibraryViewModel.Filter) -> ChipKind {
        if filter.favoritesOnly { return .favorites }
        if let club = filter.club { return .club(club) }
        return .all
    }

    private func handleTap(kind: ChipKind) {
        UISelectionFeedbackGenerator().selectionChanged()
        for (k, chip) in chipViews {
            chip.setSelectedState(k == kind, animated: true)
        }
        if let chip = chipViews[kind] {
            scrollView.scrollRectToVisible(chip.convert(chip.bounds, to: scrollView).insetBy(dx: -32, dy: 0), animated: true)
        }
        onSelect?(kind)
    }
}

@MainActor
final class FilterChipButton: UIControl {
    var tapHandler: (() -> Void)?

    private let titleLabel = UILabel()
    private let iconView = UIImageView()
    private var stack: UIStackView!
    private var kind: LibraryFilterBar.ChipKind = .all
    private var isSelectedState = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        backgroundColor = DesignSystem.Colors.surface

        titleLabel.font = .preferredFont(forTextStyle: .footnote).bolded()
        titleLabel.textColor = DesignSystem.Colors.label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.isUserInteractionEnabled = false

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.isUserInteractionEnabled = false
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)

        stack = UIStackView(arrangedSubviews: [iconView, titleLabel])
        stack.axis = .horizontal
        stack.spacing = 4
        stack.alignment = .center
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isUserInteractionEnabled = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            heightAnchor.constraint(equalToConstant: 32),
        ])

        addTarget(self, action: #selector(handleTouch), for: .touchUpInside)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func configure(kind: LibraryFilterBar.ChipKind, selected: Bool) {
        self.kind = kind
        titleLabel.text = kind.title
        if let symbol = kind.systemImage {
            iconView.image = UIImage(systemName: symbol)
            iconView.isHidden = false
        } else {
            iconView.isHidden = true
        }
        setSelectedState(selected, animated: false)
        accessibilityLabel = "Filter: \(kind.title)"
    }

    func setSelectedState(_ selected: Bool, animated: Bool) {
        guard isSelectedState != selected else { return }
        isSelectedState = selected
        let apply = {
            self.backgroundColor = selected ? DesignSystem.Colors.accent : DesignSystem.Colors.surface
            self.titleLabel.textColor = selected ? .white : DesignSystem.Colors.label
            self.iconView.tintColor = selected ? .white : DesignSystem.Colors.warning
        }
        if animated {
            UIView.animate(withDuration: 0.18, delay: 0, options: [.allowUserInteraction]) {
                apply()
            }
        } else {
            apply()
        }
    }

    @objc private func handleTouch() {
        tapHandler?()
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.08) {
                self.alpha = self.isHighlighted ? 0.6 : 1
            }
        }
    }
}
