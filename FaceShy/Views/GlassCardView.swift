//
//  GlassCardView.swift
//  FaceShy
//
//  iOS 26/27 风格玻璃卡片：系统材质模糊 + 极细描边 + 顶部高光。
//  纯装饰用途，默认关闭交互，避免首页「看起来都能点」。
//

import UIKit

final class GlassCardView: UIView {

    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
    private let highlight = CAGradientLayer()

    var corner: CGFloat = 22 {
        didSet {
            layer.cornerRadius = corner
            blurView.layer.cornerRadius = corner
            highlight.cornerRadius = corner
        }
    }

    var cardTint: UIColor = .clear {
        didSet { backgroundColor = cardTint }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        isUserInteractionEnabled = false
        backgroundColor = UIColor.adaptive(light: 0xFFFFFF, dark: 0x1B1D27).withAlphaComponent(0.55)
        layer.cornerRadius = corner
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.5
        layer.borderColor = UIColor.adaptive(light: 0xFFFFFF, dark: 0x3A3D4C).withAlphaComponent(0.55).cgColor
        clipsToBounds = true

        blurView.frame = bounds
        blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        blurView.layer.cornerRadius = corner
        blurView.layer.cornerCurve = .continuous
        blurView.clipsToBounds = true
        blurView.isUserInteractionEnabled = false
        insertSubview(blurView, at: 0)

        highlight.startPoint = CGPoint(x: 0, y: 0)
        highlight.endPoint = CGPoint(x: 0, y: 1)
        highlight.colors = [
            UIColor.white.withAlphaComponent(0.22).cgColor,
            UIColor.white.withAlphaComponent(0.0).cgColor
        ]
        highlight.cornerRadius = corner
        highlight.cornerCurve = .continuous
        layer.insertSublayer(highlight, above: blurView.layer)

        // 整棵子树都不可交互
        subviews.forEach { $0.isUserInteractionEnabled = false }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        blurView.frame = bounds
        highlight.frame = bounds
        CATransaction.commit()
    }

    override func addSubview(_ view: UIView) {
        super.addSubview(view)
        view.isUserInteractionEnabled = false
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) else { return }
        layer.borderColor = UIColor.adaptive(light: 0xFFFFFF, dark: 0x3A3D4C)
            .withAlphaComponent(0.55).resolvedColor(with: traitCollection).cgColor
    }
}
