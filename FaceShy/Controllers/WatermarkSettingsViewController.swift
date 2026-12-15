//
//  WatermarkSettingsViewController.swift
//  FaceShy
//
//  水印设置：开关 / 文字或图片 / 颜色 / 字号 / 透明度 / 旋转 / 位置 / 平铺，
//  顶部提供实时预览。所有参数立即保存到本地。
//

import UIKit

final class WatermarkSettingsViewController: UIViewController {

    private var config: WatermarkConfig = .current

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let previewView = UIImageView()
    private let typeControl = UISegmentedControl(items: ["文字", "图片"])
    private let textField = UITextField()
    private let colorWell = UIButton(type: .custom)
    private let sizeSlider = UISlider()
    private let opacitySlider = UISlider()
    private let rotationSlider = UISlider()
    private let tiledSwitch = UISwitch()
    private let enableSwitch = UISwitch()
    private let imageButton = UIButton(type: .system)
    private var positionButtons: [UIButton] = []

    private let colorPresets: [(String, String)] = [
        ("白", "#FFFFFF"), ("黑", "#111111"), ("紫", "#6C5CF0"),
        ("红", "#F0453C"), ("金", "#FFC83D"), ("青", "#34C7C7")
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "水印设置"
        view.backgroundColor = Theme.background
        navigationItem.largeTitleDisplayMode = .never
        setupUI()
        syncFromConfig()
        updatePreview()
    }

    // MARK: - UI

    private func setupUI() {
        scrollView.alwaysBounceVertical = true
        view.addSubviews(scrollView)
        scrollView.pinEdges(to: view)

        stack.axis = .vertical
        stack.spacing = 14
        scrollView.addSubviews(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -32)
        ])

        // 预览
        let previewCard = UIView()
        previewCard.backgroundColor = Theme.surface
        previewCard.roundCorners(radius: 22)
        previewCard.layer.borderWidth = 0.5
        previewCard.layer.borderColor = Theme.separator.cgColor
        previewView.contentMode = .scaleAspectFill
        previewView.clipsToBounds = true
        previewView.roundCorners(radius: 16)
        previewView.image = sampleBackground()
        previewView.translatesAutoresizingMaskIntoConstraints = false
        previewCard.addSubviews(previewView)
        NSLayoutConstraint.activate([
            previewView.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 10),
            previewView.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -10),
            previewView.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 10),
            previewView.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -10),
            previewView.heightAnchor.constraint(equalTo: previewView.widthAnchor, multiplier: 0.62)
        ])
        let previewTip = UILabel()
        previewTip.text = "预览效果 · 实际以导出图片为准"
        previewTip.font = Theme.font(11)
        previewTip.textColor = Theme.textTertiary
        previewTip.textAlignment = .center
        let previewStack = UIStackView(arrangedSubviews: [previewCard, previewTip])
        previewStack.axis = .vertical
        previewStack.spacing = 6
        stack.addArrangedSubview(previewStack)

        // 开关
        let enableRow = card(title: "启用水印", control: enableSwitch)
        enableSwitch.addTarget(self, action: #selector(enableChanged), for: .valueChanged)
        stack.addArrangedSubview(enableRow)

        // 类型
        typeControl.selectedSegmentIndex = 0
        typeControl.addTarget(self, action: #selector(typeChanged), for: .valueChanged)
        stack.addArrangedSubview(card(title: "水印类型", control: typeControl))

        // 文字
        textField.placeholder = "输入水印文字"
        textField.font = Theme.font(15)
        textField.textColor = Theme.textPrimary
        textField.borderStyle = .roundedRect
        textField.backgroundColor = Theme.surfaceAlt
        textField.addTarget(self, action: #selector(textChanged), for: .editingChanged)
        let textCard = card(title: "水印文字", control: textField)
        stack.addArrangedSubview(textCard)

        // 颜色
        let colorRow = UIStackView()
        colorRow.axis = .horizontal
        colorRow.spacing = 8
        for (name, hex) in colorPresets {
            let b = UIButton(type: .custom)
            b.backgroundColor = UIColor(hex: hex)
            b.layer.cornerRadius = 12
            b.layer.borderWidth = 1.5
            b.layer.borderColor = Theme.separator.cgColor
            b.tag = hex.hashValue
            b.accessibilityLabel = name
            b.translatesAutoresizingMaskIntoConstraints = false
            b.widthAnchor.constraint(equalToConstant: 24).isActive = true
            b.heightAnchor.constraint(equalToConstant: 24).isActive = true
            b.addAction(UIAction { [weak self] _ in
                self?.config.colorHex = hex
                self?.syncFromConfig()
                self?.saveAndPreview()
            }, for: .touchUpInside)
            colorRow.addArrangedSubview(b)
        }
        colorWell.setImage(UIImage(systemName: "paintpalette"), for: .normal)
        colorWell.tintColor = Theme.brand
        colorWell.backgroundColor = Theme.brandSoft
        colorWell.roundCorners(radius: 12)
        colorWell.translatesAutoresizingMaskIntoConstraints = false
        colorWell.widthAnchor.constraint(equalToConstant: 30).isActive = true
        colorWell.heightAnchor.constraint(equalToConstant: 30).isActive = true
        colorWell.addAction(UIAction { [weak self] _ in self?.openColorPicker() }, for: .touchUpInside)
        colorRow.addArrangedSubview(colorWell)
        stack.addArrangedSubview(card(title: "颜色", control: colorRow))

        // 图片水印入口
        imageButton.setTitle("选择图片水印", for: .normal)
        imageButton.titleLabel?.font = Theme.font(14, weight: .medium)
        imageButton.addAction(UIAction { [weak self] _ in self?.pickImage() }, for: .touchUpInside)
        let imageCard = card(title: "图片水印", control: imageButton)
        stack.addArrangedSubview(imageCard)

        // 滑块
        sizeSlider.addTarget(self, action: #selector(sliderChanged(_:)), for: .valueChanged)
        opacitySlider.addTarget(self, action: #selector(sliderChanged(_:)), for: .valueChanged)
        rotationSlider.addTarget(self, action: #selector(sliderChanged(_:)), for: .valueChanged)
        stack.addArrangedSubview(card(title: "大小", control: sizeSlider))
        stack.addArrangedSubview(card(title: "透明度", control: opacitySlider))
        stack.addArrangedSubview(card(title: "旋转角度", control: rotationSlider))

        // 九宫格位置
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 6
        for row in 0..<3 {
            let line = UIStackView()
            line.axis = .horizontal
            line.distribution = .fillEqually
            line.spacing = 6
            for col in 0..<3 {
                let idx = row * 3 + col
                let b = UIButton(type: .system)
                b.setTitle(WatermarkPosition.allCases[idx].title, for: .normal)
                b.titleLabel?.font = Theme.font(12)
                b.backgroundColor = Theme.surfaceAlt
                b.roundCorners(radius: 10)
                b.tag = 700 + idx
                b.addAction(UIAction { [weak self] _ in
                    self?.config.position = WatermarkPosition.allCases[idx]
                    self?.syncFromConfig()
                    self?.saveAndPreview()
                }, for: .touchUpInside)
                line.addArrangedSubview(b)
                positionButtons.append(b)
            }
            grid.addArrangedSubview(line)
        }
        stack.addArrangedSubview(card(title: "位置", control: grid))

        tiledSwitch.addTarget(self, action: #selector(tiledChanged), for: .valueChanged)
        stack.addArrangedSubview(card(title: "平铺整个画面", control: tiledSwitch))

        let tip = UILabel()
        tip.text = "水印只会在保存到相册时叠加到图片上，不会修改原图。"
        tip.font = Theme.font(11)
        tip.textColor = Theme.textTertiary
        tip.numberOfLines = 0
        stack.addArrangedSubview(tip)
    }

    private func card(title: String, control: UIView) -> UIView {
        let label = UILabel()
        label.text = title
        label.font = Theme.font(14, weight: .medium)
        label.textColor = Theme.textPrimary

        let row = UIStackView(arrangedSubviews: [label, UIView(), control])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 10

        let card = UIView()
        card.backgroundColor = Theme.surface
        card.roundCorners(radius: 18)
        card.layer.borderWidth = 0.5
        card.layer.borderColor = Theme.separator.cgColor
        card.addSubviews(row)
        row.pinEdges(to: card, insets: UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 14))
        return card
    }

    // MARK: - 状态同步

    private func syncFromConfig() {
        enableSwitch.isOn = config.enabled
        typeControl.selectedSegmentIndex = config.type == .text ? 0 : 1
        textField.text = config.text
        sizeSlider.value = Float(config.sizeRatio)
        opacitySlider.value = Float(config.opacity)
        rotationSlider.value = Float(config.rotation)
        tiledSwitch.isOn = config.tiled
        for (i, b) in positionButtons.enumerated() {
            let selected = WatermarkPosition.allCases[i] == config.position
            b.backgroundColor = selected ? Theme.brandSoft : Theme.surfaceAlt
            b.tintColor = selected ? Theme.brand : Theme.textSecondary
        }
        let hasImage = WatermarkConfig.loadImage() != nil
        imageButton.setTitle(hasImage ? "重新选择图片（当前已有）" : "选择图片水印", for: .normal)
    }

    private func saveAndPreview() {
        config.save()
        updatePreview()
    }

    private func updatePreview() {
        let base = sampleBackground()
        let previewConfig = WatermarkConfig(
            enabled: true,
            type: config.type,
            text: config.text,
            colorHex: config.colorHex,
            sizeRatio: config.sizeRatio,
            opacity: config.opacity,
            rotation: config.rotation,
            position: config.position,
            tiled: config.tiled
        )
        previewView.image = WatermarkRenderer.apply(to: base, config: previewConfig)
    }

    private func sampleBackground() -> UIImage {
        let size = CGSize(width: 600, height: 372)
        let fmt = UIGraphicsImageRendererFormat.default()
        fmt.scale = 1
        return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            let c = ctx.cgContext
            let colors = [UIColor(rgb: 0x8E7CFF).cgColor, UIColor(rgb: 0x3C8CE7).cgColor]
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: nil)!
            c.drawLinearGradient(g, start: CGPoint(x: 0, y: 0),
                                 end: CGPoint(x: size.width, y: size.height), options: [])
            c.setFillColor(UIColor.white.withAlphaComponent(0.12).cgColor)
            c.fillEllipse(in: CGRect(x: 60, y: 40, width: 240, height: 240))
        }
    }

    // MARK: - Actions

    @objc private func enableChanged() { config.enabled = enableSwitch.isOn; saveAndPreview() }
    @objc private func typeChanged() {
        config.type = typeControl.selectedSegmentIndex == 0 ? .text : .image
        syncFromConfig(); saveAndPreview()
    }
    @objc private func textChanged() { config.text = textField.text ?? ""; saveAndPreview() }
    @objc private func tiledChanged() { config.tiled = tiledSwitch.isOn; saveAndPreview() }
    @objc private func sliderChanged(_ sender: UISlider) {
        switch sender {
        case sizeSlider: config.sizeRatio = CGFloat(sender.value)
        case opacitySlider: config.opacity = CGFloat(sender.value)
        case rotationSlider: config.rotation = CGFloat(sender.value)
        default: break
        }
        saveAndPreview()
    }

    private func openColorPicker() {
        if #available(iOS 14.0, *) {
            let picker = UIColorPickerViewController()
            picker.selectedColor = config.color
            picker.delegate = self
            present(picker, animated: true)
        }
    }

    private func pickImage() {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        present(picker, animated: true)
    }
}

// MARK: - UIColorPickerViewControllerDelegate

extension WatermarkSettingsViewController: UIColorPickerViewControllerDelegate {
    @available(iOS 14.0, *)
    func colorPickerViewControllerDidSelectColor(_ viewController: UIColorPickerViewController) {
        config.colorHex = hexString(of: viewController.selectedColor)
        syncFromConfig()
        saveAndPreview()
    }

    private func hexString(of color: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

// MARK: - UIImagePickerControllerDelegate

extension WatermarkSettingsViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        guard let image = info[.originalImage] as? UIImage else { return }
        WatermarkConfig.saveImage(image)
        config.type = .image
        syncFromConfig()
        saveAndPreview()
        Toast.show("图片水印已更新", in: view)
    }
}
