//
//  EmojiPickerViewController.swift
//  FaceShy
//
//  贴图面板：男生 / 女生 / 动漫 / 表情 / 我的贴纸
//  每组 6 列，纯透明底贴图，无系统 emoji。
//  点选后通过 onPick 回调给编辑器替换贴纸内容。
//

import UIKit

final class EmojiPickerViewController: UIViewController {

    var onPick: ((ItemContent) -> Void)?
    var isReplacingItem = false

    // MARK: - State

    private let segmentedControl = UISegmentedControl()
    private let hintLabel = UILabel()
    private var collectionView: UICollectionView!

    private let store = CustomStickerStore.shared
    private var customStickers: [String] = []
    /// 当前页签的文件名快照：只在切换页签时计算一次，
    /// 避免 cellForItemAt 每次都重新枚举 bundle（90 个 URL + 排序）导致滚动卡死。
    private var currentNames: [String] = []

    /// 页签顺序：男生 / 女生 / 动漫 / 表情 / 我的贴纸
    private enum Tab: Int, CaseIterable {
        case boy = 0, girl, anime, face, custom

        var pack: StickerPack? {
            switch self {
            case .boy: return .boy
            case .girl: return .girl
            case .anime: return .anime
            case .face: return .face
            case .custom: return nil
            }
        }

        var title: String {
            pack?.title ?? "我的贴纸"
        }
    }

    private var currentTab: Tab {
        Tab(rawValue: max(0, segmentedControl.selectedSegmentIndex)) ?? .boy
    }

    private var isCustomMode: Bool { currentTab == .custom }

    private let columnCount: CGFloat = 6
    private let cellSpacing: CGFloat = 8
    private let sectionInset = UIEdgeInsets(top: 12, left: 12, bottom: 28, right: 12)

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        setupSheet()
        setupUI()
        customStickers = store.stickerFileNames()
        reloadCurrentTab()
    }

    private func setupSheet() {
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 26
        }
    }

    // MARK: - UI

    private func setupUI() {
        let titleLabel = UILabel()
        titleLabel.text = isReplacingItem ? "更换贴图" : "选择贴图"
        titleLabel.font = Theme.roundedFont(18, weight: .bold)
        titleLabel.textColor = Theme.textPrimary

        let closeButton = UIButton(type: .system)
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = Theme.textTertiary
        closeButton.addAction(UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        }, for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.widthAnchor.constraint(equalToConstant: 30).isActive = true
        closeButton.heightAnchor.constraint(equalToConstant: 30).isActive = true

        let header = UIStackView(arrangedSubviews: [titleLabel, UIView(), closeButton])
        header.axis = .horizontal
        header.alignment = .center

        for (index, tab) in Tab.allCases.enumerated() {
            segmentedControl.insertSegment(withTitle: tab.title, at: index, animated: false)
        }
        segmentedControl.selectedSegmentIndex = 0
        segmentedControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segmentedControl.setTitleTextAttributes([.font: Theme.font(12, weight: .medium)], for: .normal)
        segmentedControl.setTitleTextAttributes([.font: Theme.font(12, weight: .semibold)], for: .selected)

        hintLabel.font = Theme.font(12)
        hintLabel.textColor = Theme.textSecondary
        hintLabel.numberOfLines = 0
        hintLabel.text = hint(for: currentTab)

        let flowLayout = UICollectionViewFlowLayout()
        flowLayout.minimumInteritemSpacing = cellSpacing
        flowLayout.minimumLineSpacing = cellSpacing
        flowLayout.sectionInset = sectionInset

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: flowLayout)
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(StickerCell.self, forCellWithReuseIdentifier: StickerCell.reuseIdentifier)
        collectionView.alwaysBounceVertical = true

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        collectionView.addGestureRecognizer(longPress)

        let emptyLabel = UILabel()
        emptyLabel.text = "这一组还没有贴图"
        emptyLabel.font = Theme.font(14)
        emptyLabel.textColor = Theme.textTertiary
        emptyLabel.textAlignment = .center
        emptyLabel.tag = 998
        emptyLabel.isHidden = true

        let stack = UIStackView(arrangedSubviews: [header, segmentedControl, hintLabel, collectionView])
        stack.axis = .vertical
        stack.spacing = 12
        stack.setCustomSpacing(14, after: header)

        view.addSubviews(stack, emptyLabel)
        stack.pinEdges(to: view, insets: UIEdgeInsets(top: 18, left: 12, bottom: 0, right: 12))
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func hint(for tab: Tab) -> String {
        if tab == .custom {
            return "本机上传的贴图，长按可删除。"
        }
        if isReplacingItem {
            return "点一下即可替换当前贴纸。"
        }
        return "点选后替换人脸贴纸；未选中时替换全部。"
    }

    // MARK: - Data

    private func reloadCustomStickers() {
        customStickers = store.stickerFileNames()
        collectionView.reloadData()
        updateEmptyState()
    }

    /// 切换页签时刷新一次数据快照，并后台预热缩略图
    private func reloadCurrentTab() {
        currentNames = namesForCurrentTab()
        if let pack = currentTab.pack {
            StickerCatalog.preloadThumbnails(for: pack)
        }
        collectionView.setContentOffset(.zero, animated: false)
        collectionView.reloadData()
        updateEmptyState()
    }

    private func updateEmptyState() {
        let count = collectionView.numberOfItems(inSection: 0)
        view.viewWithTag(998)?.isHidden = count > 0
    }

    @objc private func segmentChanged() {
        hintLabel.text = hint(for: currentTab)
        reloadCurrentTab()
    }

    private var customItemCount: Int { customStickers.count + 1 }

    private func namesForCurrentTab() -> [String] {
        guard let pack = currentTab.pack else { return [] }
        return StickerCatalog.fileNames(for: pack)
    }

    // MARK: - 上传 / 删除

    private func addCustomSticker() {
        StickerUploadFlow.start(from: self) { [weak self] fileName in
            guard let self = self else { return }
            self.reloadCustomStickers()
            self.onPick?(.customSticker(fileName: fileName))
            self.dismiss(animated: true)
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, isCustomMode else { return }
        let point = gesture.location(in: collectionView)
        guard let indexPath = collectionView.indexPathForItem(at: point),
              indexPath.item > 0,
              indexPath.item - 1 < customStickers.count else { return }

        let fileName = customStickers[indexPath.item - 1]
        let alert = UIAlertController(title: "删除这张贴纸？",
                                      message: "删除后无法恢复（不影响已添加到照片上的贴纸）。",
                                      preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            self.store.deleteSticker(named: fileName)
            self.reloadCustomStickers()
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let popover = alert.popoverPresentationController {
            popover.sourceView = collectionView
            popover.sourceRect = collectionView.cellForItem(at: indexPath)?.frame ?? .zero
        }
        present(alert, animated: true)
    }
}

// MARK: - UICollectionViewDataSource

extension EmojiPickerViewController: UICollectionViewDataSource {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        isCustomMode ? customItemCount : currentNames.count
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: StickerCell.reuseIdentifier,
                                                      for: indexPath) as! StickerCell
        if isCustomMode {
            if indexPath.item == 0 {
                cell.configureUpload()
            } else if indexPath.item - 1 < customStickers.count {
                cell.configure(image: store.image(named: customStickers[indexPath.item - 1]))
            }
        } else if let pack = currentTab.pack, indexPath.item < currentNames.count {
            let name = currentNames[indexPath.item]
            cell.configure(image: StickerCatalog.thumbnail(named: name, pack: pack))
        } else {
            // 数据快照与 indexPath 不一致时清空，避免复用残留上一张图
            cell.configure(image: nil)
        }
        return cell
    }
}

// MARK: - UICollectionViewDelegateFlowLayout

extension EmojiPickerViewController: UICollectionViewDelegateFlowLayout {

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let available = collectionView.bounds.width
            - sectionInset.left - sectionInset.right
            - (columnCount - 1) * cellSpacing
        let side = max(floor(available / columnCount), 36)
        return CGSize(width: side, height: side)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: false)
        if isCustomMode {
            if indexPath.item == 0 {
                addCustomSticker()
            } else {
                onPick?(.customSticker(fileName: customStickers[indexPath.item - 1]))
                dismiss(animated: true)
            }
            return
        }
        guard let pack = currentTab.pack, indexPath.item < currentNames.count else { return }
        let name = currentNames[indexPath.item]
        onPick?(.sticker(fileName: name, pack: pack))
        dismiss(animated: true)
    }
}

// MARK: - Cell

final class StickerCell: UICollectionViewCell {

    static let reuseIdentifier = "StickerCell"

    private let imageView = UIImageView()
    private let plusIcon = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = Theme.surface
        contentView.roundCorners(radius: 14)
        contentView.layer.borderWidth = 0.5
        contentView.layer.borderColor = Theme.separator.cgColor

        // 必须先把子视图加入视图层级，再激活约束；
        // 否则 imageView / plusIcon 与 contentView 没有共同祖先，会抛
        // "Unable to activate constraint ... no common ancestor" 异常并崩溃。
        contentView.addSubviews(imageView, plusIcon)

        imageView.contentMode = .scaleAspectFit
        imageView.pinEdges(to: contentView, insets: UIEdgeInsets(top: 3, left: 3, bottom: 3, right: 3))

        plusIcon.image = UIImage(systemName: "plus")
        plusIcon.tintColor = Theme.brand
        plusIcon.contentMode = .scaleAspectFit
        NSLayoutConstraint.activate([
            plusIcon.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            plusIcon.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            plusIcon.widthAnchor.constraint(equalToConstant: 22),
            plusIcon.heightAnchor.constraint(equalToConstant: 22)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet { contentView.backgroundColor = isHighlighted ? Theme.surfaceAlt : Theme.surface }
    }

    func configure(image: UIImage?) {
        contentView.backgroundColor = Theme.surface
        imageView.image = image
        imageView.isHidden = false
        plusIcon.isHidden = true
    }

    func configureUpload() {
        contentView.backgroundColor = Theme.brandSoft
        imageView.image = nil
        imageView.isHidden = true
        plusIcon.isHidden = false
    }
}
