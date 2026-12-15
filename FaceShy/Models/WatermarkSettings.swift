//
//  WatermarkSettings.swift
//  FaceShy
//
//  水印配置：全部保存在本地 UserDefaults，不上传任何数据。
//  图片水印原图保存在沙盒 Documents/Watermark/ 下。
//

import UIKit

enum WatermarkType: String {
    case text
    case image
}

enum WatermarkPosition: String, CaseIterable {
    case topLeft, topCenter, topRight
    case middleLeft, center, middleRight
    case bottomLeft, bottomCenter, bottomRight

    var title: String {
        switch self {
        case .topLeft: return "左上"
        case .topCenter: return "上中"
        case .topRight: return "右上"
        case .middleLeft: return "左中"
        case .center: return "居中"
        case .middleRight: return "右中"
        case .bottomLeft: return "左下"
        case .bottomCenter: return "下中"
        case .bottomRight: return "右下"
        }
    }

    /// 归一化锚点：(0,0) 左上，(1,1) 右下
    var anchor: CGPoint {
        switch self {
        case .topLeft: return CGPoint(x: 0, y: 0)
        case .topCenter: return CGPoint(x: 0.5, y: 0)
        case .topRight: return CGPoint(x: 1, y: 0)
        case .middleLeft: return CGPoint(x: 0, y: 0.5)
        case .center: return CGPoint(x: 0.5, y: 0.5)
        case .middleRight: return CGPoint(x: 1, y: 0.5)
        case .bottomLeft: return CGPoint(x: 0, y: 1)
        case .bottomCenter: return CGPoint(x: 0.5, y: 1)
        case .bottomRight: return CGPoint(x: 1, y: 1)
        }
    }
}

struct WatermarkConfig {

    var enabled: Bool = false
    var type: WatermarkType = .text
    var text: String = "@隐颜 FaceShy"
    var colorHex: String = "#FFFFFF"
    /// 文字字号 / 图片宽度 占输出图短边的比例
    var sizeRatio: CGFloat = 0.045
    var opacity: CGFloat = 0.65
    /// 旋转角度（度）
    var rotation: CGFloat = -18
    var position: WatermarkPosition = .bottomRight
    var tiled: Bool = false

    // MARK: - 持久化

    private enum Key {
        static let enabled = "faceshy.wm.enabled"
        static let type = "faceshy.wm.type"
        static let text = "faceshy.wm.text"
        static let color = "faceshy.wm.color"
        static let size = "faceshy.wm.size"
        static let opacity = "faceshy.wm.opacity"
        static let rotation = "faceshy.wm.rotation"
        static let position = "faceshy.wm.position"
        static let tiled = "faceshy.wm.tiled"
    }

    private static func number(_ key: String, fallback: Double) -> CGFloat {
        guard let n = UserDefaults.standard.object(forKey: key) as? NSNumber else { return CGFloat(fallback) }
        return CGFloat(n.doubleValue)
    }

    static var current: WatermarkConfig {
        let d = UserDefaults.standard
        return WatermarkConfig(
            enabled: d.bool(forKey: Key.enabled),
            type: WatermarkType(rawValue: d.string(forKey: Key.type) ?? "") ?? .text,
            text: d.string(forKey: Key.text) ?? "@隐颜 FaceShy",
            colorHex: d.string(forKey: Key.color) ?? "#FFFFFF",
            sizeRatio: number(Key.size, fallback: 0.045),
            opacity: number(Key.opacity, fallback: 0.65),
            rotation: number(Key.rotation, fallback: -18),
            position: WatermarkPosition(rawValue: d.string(forKey: Key.position) ?? "") ?? .bottomRight,
            tiled: d.bool(forKey: Key.tiled)
        )
    }

    func save() {
        let d = UserDefaults.standard
        d.set(enabled, forKey: Key.enabled)
        d.set(type.rawValue, forKey: Key.type)
        d.set(text, forKey: Key.text)
        d.set(colorHex, forKey: Key.color)
        d.set(sizeRatio, forKey: Key.size)
        d.set(opacity, forKey: Key.opacity)
        d.set(rotation, forKey: Key.rotation)
        d.set(position.rawValue, forKey: Key.position)
        d.set(tiled, forKey: Key.tiled)
    }

    // MARK: - 颜色

    var color: UIColor {
        UIColor(hex: colorHex) ?? .white
    }

    // MARK: - 图片水印存储

    static var imageURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Watermark", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("watermark.png")
    }

    static func saveImage(_ image: UIImage) {
        guard let data = image.pngData() else { return }
        try? data.write(to: imageURL, options: .atomic)
    }

    static func loadImage() -> UIImage? {
        guard let data = try? Data(contentsOf: imageURL) else { return nil }
        return UIImage(data: data)
    }

    static func removeImage() {
        try? FileManager.default.removeItem(at: imageURL)
    }
}

// MARK: - UIColor Hex

extension UIColor {
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6 || s.count == 8 else { return nil }
        var value: UInt64 = 0
        guard Scanner(string: s).scanHexInt64(&value) else { return nil }
        let r = CGFloat((value >> 16) & 0xFF) / 255
        let g = CGFloat((value >> 8) & 0xFF) / 255
        let b = CGFloat(value & 0xFF) / 255
        let a = s.count == 8 ? CGFloat((value >> 24) & 0xFF) / 255 : 1
        self.init(red: r, green: g, blue: b, alpha: a)
    }
}
