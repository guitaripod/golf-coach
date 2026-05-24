import UIKit

enum ScorecardShareRenderer {
    static func image(for session: Session) -> UIImage {
        let size = CGSize(width: 1080, height: 1350)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            drawBackground(ctx: ctx.cgContext, size: size, tier: session.analysis.overallGrade.tier)
            drawHeader(in: size)
            drawHero(session: session, in: size)
            drawPhases(session: session, in: size)
            drawTopPriority(session: session, in: size)
            drawFooter(in: size)
        }
    }

    private static func drawBackground(ctx: CGContext, size: CGSize, tier: Grade.Tier) {
        let base = UIColor(red: 12 / 255, green: 12 / 255, blue: 16 / 255, alpha: 1)
        ctx.setFillColor(base.cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))
        let tint = tier.tint.withAlphaComponent(0.35)
        let colors = [tint.cgColor, UIColor.clear.cgColor] as CFArray
        let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0.0, 1.0]
        )!
        ctx.drawRadialGradient(
            gradient,
            startCenter: CGPoint(x: size.width * 0.85, y: -80),
            startRadius: 60,
            endCenter: CGPoint(x: size.width * 0.6, y: 200),
            endRadius: size.width * 0.9,
            options: []
        )
    }

    private static func drawHeader(in size: CGSize) {
        let text = "GOLF COACH"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 28, weight: .heavy, width: .standard).rounded(),
            .foregroundColor: UIColor.white.withAlphaComponent(0.55),
            .kern: 4.0,
        ]
        let s = NSAttributedString(string: text, attributes: attrs)
        s.draw(at: CGPoint(x: 60, y: 60))
    }

    private static func drawHero(session: Session, in size: CGSize) {
        let badgeRect = CGRect(x: 60, y: 130, width: 220, height: 220)
        let path = UIBezierPath(ovalIn: badgeRect)
        let tint = session.analysis.overallGrade.tier.tint
        let colors = [
            tint.withAlphaComponent(0.95).cgColor,
            tint.withAlphaComponent(0.65).cgColor,
        ] as CFArray
        let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0.0, 1.0]
        )!
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.saveGState()
        path.addClip()
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: badgeRect.minX, y: badgeRect.minY),
            end: CGPoint(x: badgeRect.maxX, y: badgeRect.maxY),
            options: []
        )
        ctx.restoreGState()

        let gradeAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 130, weight: .black, width: .standard).rounded(),
            .foregroundColor: UIColor.white,
        ]
        let grade = NSAttributedString(string: session.analysis.overallGrade.rawValue, attributes: gradeAttrs)
        let textSize = grade.size()
        grade.draw(at: CGPoint(
            x: badgeRect.midX - textSize.width / 2,
            y: badgeRect.midY - textSize.height / 2
        ))

        let club = NSAttributedString(
            string: session.club.capitalized,
            attributes: [
                .font: UIFont.systemFont(ofSize: 64, weight: .bold).rounded(),
                .foregroundColor: UIColor.white,
            ]
        )
        club.draw(at: CGPoint(x: 320, y: 165))

        let fmt = DateFormatter()
        fmt.dateStyle = .long
        let date = NSAttributedString(
            string: fmt.string(from: session.createdAt),
            attributes: [
                .font: UIFont.systemFont(ofSize: 28, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.6),
            ]
        )
        date.draw(at: CGPoint(x: 320, y: 245))

        let summaryBox = CGRect(x: 320, y: 295, width: size.width - 320 - 60, height: 80)
        let summary = NSAttributedString(
            string: session.analysis.summary,
            attributes: [
                .font: UIFont.systemFont(ofSize: 24, weight: .regular),
                .foregroundColor: UIColor.white.withAlphaComponent(0.78),
            ]
        )
        summary.draw(with: summaryBox, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
    }

    private static func drawPhases(session: Session, in size: CGSize) {
        let topY: CGFloat = 440
        let header = NSAttributedString(
            string: "PHASE BY PHASE",
            attributes: [
                .font: UIFont.systemFont(ofSize: 22, weight: .heavy).rounded(),
                .foregroundColor: UIColor.white.withAlphaComponent(0.4),
                .kern: 3.0,
            ]
        )
        header.draw(at: CGPoint(x: 60, y: topY))

        let sorted = session.analysis.phases.sorted { $0.phase.canonicalOrder < $1.phase.canonicalOrder }
        let cardWidth = (size.width - 60 - 60 - 5 * 12) / 6.0
        let cardHeight: CGFloat = 180

        for (idx, phase) in sorted.enumerated() {
            let x = 60 + CGFloat(idx) * (cardWidth + 12)
            let rect = CGRect(x: x, y: topY + 50, width: cardWidth, height: cardHeight)
            let card = UIBezierPath(roundedRect: rect, cornerRadius: 18)
            UIColor.white.withAlphaComponent(0.06).setFill()
            card.fill()

            let phaseLabel = NSAttributedString(
                string: phase.phase.displayName.uppercased(),
                attributes: [
                    .font: UIFont.systemFont(ofSize: 16, weight: .heavy).rounded(),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.55),
                    .kern: 1.5,
                ]
            )
            let phaseLabelSize = phaseLabel.size()
            phaseLabel.draw(at: CGPoint(
                x: rect.midX - phaseLabelSize.width / 2,
                y: rect.minY + 16
            ))

            let gradeText = NSAttributedString(
                string: phase.grade.rawValue,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 64, weight: .heavy).rounded(),
                    .foregroundColor: phase.grade.tier.tint,
                ]
            )
            let gradeSize = gradeText.size()
            gradeText.draw(at: CGPoint(
                x: rect.midX - gradeSize.width / 2,
                y: rect.midY - gradeSize.height / 2 + 8
            ))
        }
    }

    private static func drawTopPriority(session: Session, in size: CGSize) {
        let rect = CGRect(x: 60, y: 760, width: size.width - 120, height: 240)
        let card = UIBezierPath(roundedRect: rect, cornerRadius: 24)
        UIColor.white.withAlphaComponent(0.08).setFill()
        card.fill()

        let stripeRect = CGRect(x: rect.minX + 24, y: rect.minY + 28, width: 6, height: rect.height - 56)
        let stripe = UIBezierPath(roundedRect: stripeRect, cornerRadius: 3)
        DesignSystem.Colors.accent.setFill()
        stripe.fill()

        let header = NSAttributedString(
            string: "TOP PRIORITY",
            attributes: [
                .font: UIFont.systemFont(ofSize: 18, weight: .heavy).rounded(),
                .foregroundColor: DesignSystem.Colors.accent,
                .kern: 2.0,
            ]
        )
        header.draw(at: CGPoint(x: stripeRect.maxX + 16, y: rect.minY + 28))

        let faultBox = CGRect(
            x: stripeRect.maxX + 16,
            y: rect.minY + 62,
            width: rect.maxX - stripeRect.maxX - 32,
            height: 80
        )
        let fault = NSAttributedString(
            string: "\(session.analysis.topPriority.phase.displayName): \(session.analysis.topPriority.fault)",
            attributes: [
                .font: UIFont.systemFont(ofSize: 28, weight: .semibold),
                .foregroundColor: UIColor.white,
            ]
        )
        fault.draw(with: faultBox, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)

        let drillBox = CGRect(
            x: stripeRect.maxX + 16,
            y: rect.minY + 152,
            width: rect.maxX - stripeRect.maxX - 32,
            height: 70
        )
        let drill = NSAttributedString(
            string: "Drill — \(session.analysis.topPriority.drill)",
            attributes: [
                .font: UIFont.systemFont(ofSize: 22, weight: .regular),
                .foregroundColor: UIColor.white.withAlphaComponent(0.7),
            ]
        )
        drill.draw(with: drillBox, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
    }

    private static func drawFooter(in size: CGSize) {
        let footer = NSAttributedString(
            string: "Analyzed by Gemini · Golf Coach",
            attributes: [
                .font: UIFont.systemFont(ofSize: 22, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.35),
            ]
        )
        let fSize = footer.size()
        footer.draw(at: CGPoint(x: size.width / 2 - fSize.width / 2, y: size.height - 80))
    }
}
