//
//  WatermarkRenderer.swift
//  FaceShy
//
//  把水印合成到导出图片上：支持文字 / 图片、九宫格定位、平铺、旋转、透明度。
//  以输出图像素为基准计算尺寸，保证不同分辨率下观感一致。
//

import UIKit

enum WatermarkRenderer {

    /// 在图片上叠加水印（config.enabled == false 时原样返回）
    static func apply(to image: UIImage, config: WatermarkConfig) -> UIImage {
        guard config.enabled else { return image }

        let pixel = image.pixelSize
        guard pixel.width > 0, pixel.height > 0 else { return image }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: pixel, format: format)

        return renderer.image { context in
            let ctx = context.cgContext
            image.draw(in: CGRect(origin: .zero, size: pixel))

            guard let stamp = makeStamp(config: config, canvas: pixel) else { return }
            let stampSize = stamp.size
            ctx.saveGState()
            ctx.setAlpha(config.opacity)
            let angle = config.rotation * .pi / 180

            if config.tiled {
                // 极小图章 + 超大画布时限制绘制次数，避免极端配置下卡住
                let stepX = max(stampSize.width * 1.7, 24)
                let stepY = max(stampSize.height * 1.7, 24)
                let maxCols = min(Int(ceil(pixel.width / stepX)) + 2, 200)
                let maxRows = min(Int(ceil(pixel.height / stepY)) + 2, 200)
                for row in 0..<maxRows {
                    let y = -stampSize.height + CGFloat(row) * stepY
                    for col in 0..<maxCols {
                        let x = -stampSize.width + CGFloat(col) * stepX
                        drawCentered(stamp, at: CGPoint(x: x, y: y), angle: angle, in: ctx)
                    }
                }
            } else {
                let pad = min(pixel.width, pixel.height) * 0.045
                let anchor = config.position.anchor
                let center = CGPoint(
                    x: pad + anchor.x * (pixel.width - 2 * pad),
                    y: pad + anchor.y * (pixel.height - 2 * pad)
                )
                drawCentered(stamp, at: center, angle: angle, in: ctx)
            }
            ctx.restoreGState()
        }
    }

    /// 生成水印图章（透明底）
    private static func makeStamp(config: WatermarkConfig, canvas: CGSize) -> UIImage? {
        switch config.type {
        case .text:
            let text = config.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            let fontSize = max(min(canvas.width, canvas.height) * config.sizeRatio, 8)
            let font = UIFont.systemFont(ofSize: fontSize, weight: .semibold)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: config.color,
                .strokeColor: UIColor.black.withAlphaComponent(0.18),
                .strokeWidth: -0.6
            ]
            let size = (text as NSString).size(withAttributes: attrs)
            let fmt = UIGraphicsImageRendererFormat.default()
            fmt.scale = 1
            fmt.opaque = false
            let r = UIGraphicsImageRenderer(size: CGSize(width: ceil(size.width) + 4,
                                                          height: ceil(size.height) + 4), format: fmt)
            return r.image { _ in
                (text as NSString).draw(at: CGPoint(x: 2, y: 2), withAttributes: attrs)
            }

        case .image:
            guard let source = WatermarkConfig.loadImage() else { return nil }
            let side = min(canvas.width, canvas.height) * config.sizeRatio * 5
            let ratio = min(side / source.size.width, side / source.size.height)
            let size = CGSize(width: source.size.width * ratio, height: source.size.height * ratio)
            let fmt = UIGraphicsImageRendererFormat.default()
            fmt.scale = 1
            fmt.opaque = false
            let r = UIGraphicsImageRenderer(size: size, format: fmt)
            return r.image { _ in source.draw(in: CGRect(origin: .zero, size: size)) }
        }
    }

    private static func drawCentered(_ stamp: UIImage,
                                     at center: CGPoint,
                                     angle: CGFloat,
                                     in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: angle)
        stamp.draw(in: CGRect(x: -stamp.size.width / 2,
                              y: -stamp.size.height / 2,
                              width: stamp.size.width,
                              height: stamp.size.height))
        ctx.restoreGState()
    }
}
