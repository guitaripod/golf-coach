import UIKit

@MainActor
final class GradeBadgeView: UIView {
    private let gradient = CAGradientLayer()
    private let label = UILabel()
    private var size: CGFloat = 88

    init(size: CGFloat = 88) {
        self.size = size
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: size).isActive = true
        heightAnchor.constraint(equalToConstant: size).isActive = true

        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.cornerRadius = size / 2
        gradient.borderWidth = 0
        layer.addSublayer(gradient)

        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.font = DesignSystem.Typography.gradeGlyph(size * 0.42)
        label.adjustsFontSizeToFitWidth = true
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -6),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
        gradient.cornerRadius = bounds.width / 2
    }

    func configure(grade: Grade) {
        label.text = grade.rawValue
        label.textColor = .white
        let tint = grade.tier.tint
        gradient.colors = [tint.withAlphaComponent(0.9).cgColor, tint.withAlphaComponent(0.65).cgColor]
    }
}
