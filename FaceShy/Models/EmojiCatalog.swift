//
//  StickerCatalog.swift
//  FaceShy
//
//  内置贴图目录，分四组：男生 / 女生 / 动漫 / 表情。
//  资源随 App 打包在 StickerPacks 下，运行时动态枚举，
//  新增素材只需把 PNG 放进对应目录即可出现在面板中，无需改代码。
//  不提供系统 emoji —— 全部使用透明底的高清贴图。
//

import UIKit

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

    static func pack(for gender: AvatarGender) -> StickerPack {
        gender == .girl ? .girl : .boy
    }

    /// 枚举某组全部贴图文件名（去掉 .png），按名称排序
    static func fileNames(for pack: StickerPack) -> [String] {
        // 文件夹引用在 bundle 中位于根目录（子目录名即 folder）
        let urls = Bundle.main.urls(forResourcesWithExtension: "png", subdirectory: pack.folder)
            ?? Bundle.main.urls(forResourcesWithExtension: "png", subdirectory: "StickerPacks/\(pack.folder)")
        guard let urls else { return [] }
        return urls.compactMap { $0.deletingPathExtension().lastPathComponent }.sorted()
    }

    static func image(named fileName: String, pack: StickerPack) -> UIImage? {
        // pbxproj 用 folder reference 打包，bundle 中目录直接位于根目录（如 Boys/），
        // 而非 StickerPacks/Boys/。两种路径都兼容，避免不同打包方式下贴图空白。
        let dirs = [pack.folder, "StickerPacks/\(pack.folder)"]
        for dir in dirs {
            guard let url = Bundle.main.url(forResource: fileName,
                                            withExtension: "png",
                                            subdirectory: dir),
                  let data = try? Data(contentsOf: url) else { continue }
            return UIImage(data: data)
        }
        return nil
    }

    static func avatarImage(named fileName: String, gender: AvatarGender) -> UIImage? {
        image(named: fileName, pack: pack(for: gender))
    }

    /// 随机贴图（带防重复）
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
