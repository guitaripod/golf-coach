import UIKit

@MainActor
final class ShutterButton: UIControl {
    private let outerRing = CAShapeLayer()
    private let innerShape = CAShapeLayer()
    private let diameter: CGFloat = 76
    private(set) var isRecording = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: diameter).isActive = true
        heightAnchor.constraint(equalToConstant: diameter).isActive = true
        layer.addSublayer(outerRing)
        layer.addSublayer(innerShape)
        outerRing.fillColor = UIColor.clear.cgColor
        outerRing.strokeColor = UIColor.white.cgColor
        outerRing.lineWidth = 4
        innerShape.fillColor = UIColor.systemRed.cgColor
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let ringInset: CGFloat = 4
        outerRing.frame = bounds
        outerRing.path = UIBezierPath(ovalIn: bounds.insetBy(dx: ringInset, dy: ringInset)).cgPath
        innerShape.frame = bounds
        updateInnerShape(animated: false)
    }

    func setRecording(_ recording: Bool, animated: Bool = true) {
        guard isRecording != recording else { return }
        isRecording = recording
        updateInnerShape(animated: animated)
    }

    private func updateInnerShape(animated: Bool) {
        let inset: CGFloat = 12
        let target: CGPath
        if isRecording {
            let rect = bounds.insetBy(dx: 22, dy: 22)
            target = UIBezierPath(roundedRect: rect, cornerRadius: 6).cgPath
        } else {
            target = UIBezierPath(ovalIn: bounds.insetBy(dx: inset, dy: inset)).cgPath
        }
        if animated {
            let animation = CABasicAnimation(keyPath: "path")
            animation.fromValue = innerShape.path
            animation.toValue = target
            animation.duration = 0.22
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            innerShape.add(animation, forKey: "path")
        }
        innerShape.path = target
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        UIView.animate(withDuration: 0.08) { self.alpha = 0.7 }
        return super.beginTracking(touch, with: event)
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        UIView.animate(withDuration: 0.12) { self.alpha = 1 }
        super.endTracking(touch, with: event)
    }

    override func cancelTracking(with event: UIEvent?) {
        UIView.animate(withDuration: 0.12) { self.alpha = 1 }
        super.cancelTracking(with: event)
    }
}
