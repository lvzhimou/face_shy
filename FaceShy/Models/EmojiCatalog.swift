//
//  StickerCatalog.swift
//  FaceShy
//
//  内置贴图目录，分四组：男生 / 女生 / 动漫 / 表情。
//  资源随 App 打包在 StickerPacks 下，运行时动态枚举，
//  新增素材只需把 PNG 放进对应目录即可出现在面板中，无需改代码。
//  不提供系统 emoji —— 全部使用透明底的高清贴图。
//
//  性能：目录枚举结果与解码后的图片都做内存缓存，面板用下采样缩略图，
//  避免滚动时反复扫描 bundle / 主线程全尺寸解码造成卡顿。
//

import UIKit
import ImageIO

/// 贴图分组
enum StickerPack: String, CaseIterable {
    case boy
    case girl
    case anime
    case face

    var title: String {
        switch self {
        case .boy: return "男生"
        case .girl: return "女生"
        case .anime: return "动漫"
        case .face: return "表情"
        }
    }

    /// Bundle 中的文件夹名
    var folder: String {
        switch self {
        case .boy: return "Boys"
        case .girl: return "Girls"
        case .anime: return "Anime"
        case .face: return "Faces"
        }
    }

    /// 是否参与「按性别自动贴表情」
    var gender: AvatarGender? {
        switch self {
        case .boy: return .boy
        case .girl: return .girl
        default: return nil
        }
    }
}

enum StickerCatalog {

    // MARK: - 缓存

    private static let namesLock = NSLock()
    private static var namesCache: [StickerPack: [String]] = [:]

    private static let fullCache = NSCache<NSString, UIImage>()
    private static let thumbCache = NSCache<NSString, UIImage>()
    private static let setupLock = NSLock()
    private static var cachesConfigured = false

    private static func configureCaches() {
        setupLock.lock()
        defer { setupLock.unlock() }
        guard !cachesConfigured else { return }
        cachesConfigured = true
        // 按解码后像素内存计费，内存紧张时 NSCache 自动淘汰
        fullCache.totalCostLimit = 36 * 1024 * 1024
        thumbCache.totalCostLimit = 18 * 1024 * 1024
        thumbCache.countLimit = 400
    }

    private static func cacheCost(_ image: UIImage) -> Int {
        Int(image.size.width * image.size.height * image.scale * image.scale * 4)
    }

    // MARK: - 目录枚举

    static func pack(for gender: AvatarGender) -> StickerPack {
        gender == .girl ? .girl : .boy
    }

    /// 枚举某组全部贴图文件名（去掉 .png），按名称排序。结果缓存，只扫描一次 bundle。
    static func fileNames(for pack: StickerPack) -> [String] {
        namesLock.lock()
        if let cached = namesCache[pack] {
            namesLock.unlock()
            return cached
        }
        namesLock.unlock()

        // 文件夹引用在 bundle 中位于根目录（子目录名即 folder）
        let urls = Bundle.main.urls(forResourcesWithExtension: "png", subdirectory: pack.folder)
            ?? Bundle.main.urls(forResourcesWithExtension: "png", subdirectory: "StickerPacks/\(pack.folder)")
        let names = (urls ?? []).compactMap { $0.deletingPathExtension().lastPathComponent }.sorted()

        namesLock.lock()
        namesCache[pack] = names
        namesLock.unlock()
        return names
    }

    /// pbxproj 用 folder reference 打包，bundle 中目录直接位于根目录（如 Boys/），
    /// 而非 StickerPacks/Boys/。两种路径都兼容，避免不同打包方式下贴图空白。
    private static func url(for fileName: String, pack: StickerPack) -> URL? {
        for dir in [pack.folder, "StickerPacks/\(pack.folder)"] {
            if let url = Bundle.main.url(forResource: fileName,
                                         withExtension: "png",
                                         subdirectory: dir) {
                return url
            }
        }
        return nil
    }

    // MARK: - 图片

    /// 全尺寸贴图（编辑器视图 / 导出渲染用），带内存缓存。
    static func image(named fileName: String, pack: StickerPack) -> UIImage? {
        configureCaches()
        let key = "full/\(pack.rawValue)/\(fileName)" as NSString
        if let cached = fullCache.object(forKey: key) { return cached }
        guard let url = url(for: fileName, pack: pack),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else { return nil }
        fullCache.setObject(image, forKey: key, cost: cacheCost(image))
        return image
    }

    /// 面板缩略图：用 ImageIO 下采样解码，比 UIImage(data:) 解码整图快很多且省内存。
    static func thumbnail(named fileName: String, pack: StickerPack, maxPixel: CGFloat = 180) -> UIImage? {
        configureCaches()
        let key = "thumb/\(pack.rawValue)/\(fileName)" as NSString
        if let cached = thumbCache.object(forKey: key) { return cached }
        guard let url = url(for: fileName, pack: pack),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [String: Any] = [
            kCGImageSourceThumbnailMaxPixelSize as String: Int(maxPixel),
            kCGImageSourceCreateThumbnailFromImageAlways as String: true,
            kCGImageSourceCreateThumbnailWithTransform as String: true,
            kCGImageSourceShouldCacheImmediately as String: true
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let image = UIImage(cgImage: cgImage)
        thumbCache.setObject(image, forKey: key, cost: cacheCost(image))
        return image
    }

    /// 后台预热某一组的缩略图，打开面板后滚动即可全部命中缓存。
    static func preloadThumbnails(for pack: StickerPack) {
        DispatchQueue.global(qos: .utility).async {
            for name in fileNames(for: pack) {
                _ = thumbnail(named: name, pack: pack)
            }
        }
    }

    static func avatarImage(named fileName: String, gender: AvatarGender) -> UIImage? {
        image(named: fileName, pack: pack(for: gender))
    }

    // MARK: - 随机

    /// 随机贴图（带防重复），从缓存池取值，不再每次扫描 bundle
    private static var lastRandomValue: String?

    static func randomSticker(for pack: StickerPack) -> String? {
        let pool = fileNames(for: pack)
        guard !pool.isEmpty else { return nil }
        var candidate = pool.randomElement() ?? pool[0]
        var guardCount = 0
        let key = "\(pack.rawValue)/\(candidate)"
        while key == lastRandomValue && pool.count > 1 && guardCount < 20 {
            candidate = pool.randomElement() ?? pool[0]
            guardCount += 1
        }
        lastRandomValue = "\(pack.rawValue)/\(candidate)"
        return candidate
    }

    static func randomAvatar(gender: AvatarGender) -> String? {
        randomSticker(for: pack(for: gender))
    }
}
