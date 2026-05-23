import UIKit

@MainActor
final class TrimSliderView: UIView {
    enum DragSource { case leftEdge, rightEdge, center }

    struct WindowChange {
        let startFraction: CGFloat
        let endFraction: CGFloat
        let source: DragSource
        let isCommit: Bool
    }

    var onChange: ((WindowChange) -> Void)?

    private(set) var windowStartFraction: CGFloat = 0
    private(set) var windowEndFraction: CGFloat = 1
    private(set) var minWindowFraction: CGFloat = 0.05
    private(set) var maxWindowFraction: CGFloat = 1.0
    private(set) var playheadFraction: CGFloat = 0

    var thumbnails: [UIImage] = [] {
        didSet { layoutThumbnails() }
    }

    private let thumbnailStrip = UIStackView()
    private let dimLayer = CAShapeLayer()
    private let windowOutline = UIView()
    private let leftHandle = HandleView()
    private let rightHandle = HandleView()
    private let playhead = UIView()
    private let outerCornerRadius: CGFloat = 14
    private let innerCornerRadius: CGFloat = 10
    private let dragHotArea = UIView()

    private var dragStartLeftFraction: CGFloat = 0
    private var dragStartRightFraction: CGFloat = 1
    private let bounceHaptic = UIImpactFeedbackGenerator(style: .light)
    private let selectionHaptic = UISelectionFeedbackGenerator()
    private var hitBoundaryThisDrag = false
    private var isUserDragging = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        layer.cornerRadius = outerCornerRadius
        layer.cornerCurve = .continuous
        clipsToBounds = true
        backgroundColor = DesignSystem.Colors.surface

        thumbnailStrip.axis = .horizontal
        thumbnailStrip.distribution = .fillEqually
        thumbnailStrip.spacing = 0
        thumbnailStrip.translatesAutoresizingMaskIntoConstraints = false
        thumbnailStrip.isUserInteractionEnabled = false
        addSubview(thumbnailStrip)

        dimLayer.fillColor = UIColor.black.withAlphaComponent(0.55).cgColor
        dimLayer.fillRule = .evenOdd
        dimLayer.isGeometryFlipped = false
        layer.addSublayer(dimLayer)

        windowOutline.layer.borderColor = DesignSystem.Colors.accent.cgColor
        windowOutline.layer.borderWidth = 2.5
        windowOutline.layer.cornerRadius = innerCornerRadius
        windowOutline.layer.cornerCurve = .continuous
        windowOutline.isUserInteractionEnabled = true
        addSubview(windowOutline)

        leftHandle.edge = .leading
        rightHandle.edge = .trailing
        addSubview(leftHandle)
        addSubview(rightHandle)

        playhead.backgroundColor = .white
        playhead.layer.cornerRadius = 1.5
        playhead.layer.shadowColor = UIColor.black.cgColor
        playhead.layer.shadowRadius = 3
        playhead.layer.shadowOpacity = 0.7
        playhead.layer.shadowOffset = .zero
        playhead.isUserInteractionEnabled = false
        playhead.alpha = 0
        addSubview(playhead)

        let centerPan = UIPanGestureRecognizer(target: self, action: #selector(handleCenterPan(_:)))
        centerPan.maximumNumberOfTouches = 1
        windowOutline.addGestureRecognizer(centerPan)

        let leftPan = UIPanGestureRecognizer(target: self, action: #selector(handleLeftPan(_:)))
        leftPan.maximumNumberOfTouches = 1
        leftHandle.addGestureRecognizer(leftPan)

        let rightPan = UIPanGestureRecognizer(target: self, action: #selector(handleRightPan(_:)))
        rightPan.maximumNumberOfTouches = 1
        rightHandle.addGestureRecognizer(rightPan)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        addGestureRecognizer(tap)

        NSLayoutConstraint.activate([
            thumbnailStrip.topAnchor.constraint(equalTo: topAnchor),
            thumbnailStrip.leadingAnchor.constraint(equalTo: leadingAnchor),
            thumbnailStrip.trailingAnchor.constraint(equalTo: trailingAnchor),
            thumbnailStrip.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    private func layoutThumbnails() {
        thumbnailStrip.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for image in thumbnails {
            let iv = UIImageView(image: image)
            iv.contentMode = .scaleAspectFill
            iv.clipsToBounds = true
            iv.isUserInteractionEnabled = false
            thumbnailStrip.addArrangedSubview(iv)
        }
    }

    func configure(
        startFraction: CGFloat,
        endFraction: CGFloat,
        minWindowFraction: CGFloat,
        maxWindowFraction: CGFloat
    ) {
        self.minWindowFraction = max(0.01, minWindowFraction)
        self.maxWindowFraction = max(self.minWindowFraction, min(1, maxWindowFraction))
        let clampedStart = max(0, min(startFraction, 1 - self.minWindowFraction))
        let clampedEnd = max(clampedStart + self.minWindowFraction, min(1, endFraction))
        windowStartFraction = clampedStart
        windowEndFraction = min(clampedEnd, clampedStart + self.maxWindowFraction)
        setNeedsLayout()
        layoutIfNeeded()
    }

    func setPlayhead(fraction: CGFloat) {
        playheadFraction = max(0, min(1, fraction))
        let w = bounds.width
        playhead.frame = CGRect(
            x: playheadFraction * w - 1.5,
            y: 6,
            width: 3,
            height: bounds.height - 12
        )
        if !isUserDragging && playhead.alpha == 0 {
            UIView.animate(withDuration: 0.2) { self.playhead.alpha = 0.9 }
        }
    }

    private func setPlayheadVisible(_ visible: Bool) {
        UIView.animate(withDuration: 0.18) {
            self.playhead.alpha = visible ? 0.9 : 0
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        let h = bounds.height
        let startX = windowStartFraction * w
        let endX = windowEndFraction * w
        let windowRect = CGRect(x: startX, y: 0, width: max(0, endX - startX), height: h)

        windowOutline.frame = windowRect

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dimLayer.frame = bounds
        let outer = UIBezierPath(roundedRect: bounds, cornerRadius: outerCornerRadius)
        let inner = UIBezierPath(roundedRect: windowRect, cornerRadius: innerCornerRadius)
        outer.append(inner)
        outer.usesEvenOddFillRule = true
        dimLayer.path = outer.cgPath
        CATransaction.commit()

        let handleVisualWidth: CGFloat = 14
        let handleHitWidth: CGFloat = 30
        leftHandle.frame = CGRect(
            x: startX - handleHitWidth / 2,
            y: 0,
            width: handleHitWidth,
            height: h
        )
        rightHandle.frame = CGRect(
            x: endX - handleHitWidth / 2,
            y: 0,
            width: handleHitWidth,
            height: h
        )
        leftHandle.visualWidth = handleVisualWidth
        rightHandle.visualWidth = handleVisualWidth
        playhead.frame = CGRect(x: playheadFraction * w - 1.5, y: 6, width: 3, height: h - 12)
    }

    private func report(_ source: DragSource, isCommit: Bool) {
        onChange?(WindowChange(
            startFraction: windowStartFraction,
            endFraction: windowEndFraction,
            source: source,
            isCommit: isCommit
        ))
    }

    private func beginDrag() {
        isUserDragging = true
        hitBoundaryThisDrag = false
        selectionHaptic.selectionChanged()
        setPlayheadVisible(false)
    }

    private func endDrag(source: DragSource) {
        isUserDragging = false
        report(source, isCommit: true)
    }

    @objc private func handleCenterPan(_ gr: UIPanGestureRecognizer) {
        let translation = gr.translation(in: self).x
        let w = bounds.width
        guard w > 0 else { return }
        switch gr.state {
        case .began:
            dragStartLeftFraction = windowStartFraction
            dragStartRightFraction = windowEndFraction
            beginDrag()
            report(.center, isCommit: false)
        case .changed:
            let delta = translation / w
            let width = dragStartRightFraction - dragStartLeftFraction
            var newStart = dragStartLeftFraction + delta
            var newEnd = dragStartRightFraction + delta
            if newStart < 0 {
                if !hitBoundaryThisDrag { bounceHaptic.impactOccurred(intensity: 0.6); hitBoundaryThisDrag = true }
                newStart = 0
                newEnd = width
            } else if newEnd > 1 {
                if !hitBoundaryThisDrag { bounceHaptic.impactOccurred(intensity: 0.6); hitBoundaryThisDrag = true }
                newEnd = 1
                newStart = 1 - width
            } else {
                hitBoundaryThisDrag = false
            }
            if abs(newStart - windowStartFraction) > 0.0005 || abs(newEnd - windowEndFraction) > 0.0005 {
                windowStartFraction = newStart
                windowEndFraction = newEnd
                setNeedsLayout()
                report(.center, isCommit: false)
            }
        case .ended, .cancelled:
            endDrag(source: .center)
        default: break
        }
    }

    @objc private func handleLeftPan(_ gr: UIPanGestureRecognizer) {
        let translation = gr.translation(in: self).x
        let w = bounds.width
        guard w > 0 else { return }
        switch gr.state {
        case .began:
            dragStartLeftFraction = windowStartFraction
            beginDrag()
            report(.leftEdge, isCommit: false)
        case .changed:
            let delta = translation / w
            var newStart = dragStartLeftFraction + delta
            let minStart = max(0, windowEndFraction - maxWindowFraction)
            let maxStart = windowEndFraction - minWindowFraction
            if newStart < minStart {
                if !hitBoundaryThisDrag { bounceHaptic.impactOccurred(intensity: 0.6); hitBoundaryThisDrag = true }
                newStart = minStart
            } else if newStart > maxStart {
                if !hitBoundaryThisDrag { bounceHaptic.impactOccurred(intensity: 0.6); hitBoundaryThisDrag = true }
                newStart = maxStart
            } else {
                hitBoundaryThisDrag = false
            }
            if abs(newStart - windowStartFraction) > 0.0005 {
                windowStartFraction = newStart
                setNeedsLayout()
                report(.leftEdge, isCommit: false)
            }
        case .ended, .cancelled:
            endDrag(source: .leftEdge)
        default: break
        }
    }

    @objc private func handleRightPan(_ gr: UIPanGestureRecognizer) {
        let translation = gr.translation(in: self).x
        let w = bounds.width
        guard w > 0 else { return }
        switch gr.state {
        case .began:
            dragStartRightFraction = windowEndFraction
            beginDrag()
            report(.rightEdge, isCommit: false)
        case .changed:
            let delta = translation / w
            var newEnd = dragStartRightFraction + delta
            let minEnd = windowStartFraction + minWindowFraction
            let maxEnd = min(1, windowStartFraction + maxWindowFraction)
            if newEnd > maxEnd {
                if !hitBoundaryThisDrag { bounceHaptic.impactOccurred(intensity: 0.6); hitBoundaryThisDrag = true }
                newEnd = maxEnd
            } else if newEnd < minEnd {
                if !hitBoundaryThisDrag { bounceHaptic.impactOccurred(intensity: 0.6); hitBoundaryThisDrag = true }
                newEnd = minEnd
            } else {
                hitBoundaryThisDrag = false
            }
            if abs(newEnd - windowEndFraction) > 0.0005 {
                windowEndFraction = newEnd
                setNeedsLayout()
                report(.rightEdge, isCommit: false)
            }
        case .ended, .cancelled:
            endDrag(source: .rightEdge)
        default: break
        }
    }

    @objc private func handleTap(_ gr: UITapGestureRecognizer) {
        let x = gr.location(in: self).x
        let w = bounds.width
        guard w > 0 else { return }
        let width = windowEndFraction - windowStartFraction
        var newStart = x / w - width / 2
        newStart = max(0, min(newStart, 1 - width))
        if abs(newStart - windowStartFraction) > 0.001 {
            selectionHaptic.selectionChanged()
            windowStartFraction = newStart
            windowEndFraction = newStart + width
            UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.3) {
                self.layoutSubviews()
            }
            report(.center, isCommit: true)
        }
    }
}

@MainActor
private final class HandleView: UIView {
    enum Edge { case leading, trailing }
    var edge: Edge = .leading {
        didSet { updateArrow(); setNeedsLayout() }
    }
    var visualWidth: CGFloat = 14 {
        didSet { setNeedsLayout() }
    }

    private let pillLayer = CALayer()
    private let arrow = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = false

        pillLayer.backgroundColor = DesignSystem.Colors.accent.cgColor
        pillLayer.cornerRadius = 5
        pillLayer.cornerCurve = .continuous
        layer.addSublayer(pillLayer)

        arrow.tintColor = .white
        arrow.contentMode = .center
        arrow.isUserInteractionEnabled = false
        addSubview(arrow)
        updateArrow()
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let pillHeight = bounds.height - 8
        let pillRect = CGRect(
            x: (bounds.width - visualWidth) / 2,
            y: 4,
            width: visualWidth,
            height: pillHeight
        )
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pillLayer.frame = pillRect
        CATransaction.commit()
        let arrowSize: CGFloat = 18
        arrow.frame = CGRect(
            x: (bounds.width - arrowSize) / 2,
            y: (bounds.height - arrowSize) / 2,
            width: arrowSize,
            height: arrowSize
        )
    }

    private func updateArrow() {
        let symbolName = (edge == .leading) ? "chevron.left" : "chevron.right"
        arrow.image = UIImage(
            systemName: symbolName,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .heavy)
        )
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let expanded = bounds.insetBy(dx: -8, dy: -12)
        return expanded.contains(point)
    }
}
