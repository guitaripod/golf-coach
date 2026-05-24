import UIKit

@MainActor
final class LibraryGlobalHeaderView: UICollectionReusableView {
    static let kind = "library-global-header"

    let trendsHeader = LibraryTrendsHeaderView()
    let filterBar = LibraryFilterBar()
    private let trendsContainer = UIView()
    private let stack = UIStackView()

    var showTrends: Bool = true {
        didSet { trendsContainer.isHidden = !showTrends }
    }
    var showFilter: Bool = true {
        didSet { filterBar.isHidden = !showFilter }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        trendsContainer.translatesAutoresizingMaskIntoConstraints = false
        trendsHeader.translatesAutoresizingMaskIntoConstraints = false
        filterBar.translatesAutoresizingMaskIntoConstraints = false

        trendsContainer.addSubview(trendsHeader)
        NSLayoutConstraint.activate([
            trendsHeader.topAnchor.constraint(equalTo: trendsContainer.topAnchor, constant: 12),
            trendsHeader.bottomAnchor.constraint(equalTo: trendsContainer.bottomAnchor),
            trendsHeader.leadingAnchor.constraint(equalTo: trendsContainer.leadingAnchor, constant: 16),
            trendsHeader.trailingAnchor.constraint(equalTo: trendsContainer.trailingAnchor, constant: -16),
        ])

        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(trendsContainer)
        stack.addArrangedSubview(filterBar)

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}
