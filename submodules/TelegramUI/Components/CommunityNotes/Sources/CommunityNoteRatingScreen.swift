import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import ComponentFlow
import ViewControllerComponent
import SheetComponent
import MultilineTextComponent
import GlassBarButtonComponent
import BundleIconComponent

/// The note block under a post, handed to the rating sheet so the block itself can move into the sheet and back:
/// pictures of it (the block without its badge, and the badge alone, both the block's size), where it is in the
/// window, and a way to hide the real one while it is away.
public final class CommunityNoteTransitionSource {
    public let badgeImage: UIImage
    public let cardImage: UIImage
    public let frame: CGRect
    public let cornerRadius: CGFloat
    public let backgroundColor: UIColor
    public let setHidden: (Bool) -> Void
    /// The post's window, where the flight is drawn.
    public weak var window: UIWindow?

    public init(badgeImage: UIImage, cardImage: UIImage, frame: CGRect, cornerRadius: CGFloat, backgroundColor: UIColor, window: UIWindow?, setHidden: @escaping (Bool) -> Void) {
        self.badgeImage = badgeImage
        self.cardImage = cardImage
        self.frame = frame
        self.cornerRadius = cornerRadius
        self.backgroundColor = backgroundColor
        self.window = window
        self.setHidden = setHidden
    }
}

/// Where the sheet's copy of the note is, for the flight. Set by the content's layout.
private final class CommunityNoteRatingTransitionHost {
    weak var cardView: UIView?
    weak var header: CommunityNotesHeaderView?
    var cornerRadius: CGFloat = 0.0
}

/// The resting shadow of the note in the sheet, which the flight's shadow starts or ends at.
private let communityNoteCardShadowOpacity: Float = 0.12

/// The sheet's header: a faint, scattered pattern of the feature's symbols that fades out downwards, and the feature's
/// mark in the middle, which arrives as the sheet rises.
private final class CommunityNotesHeaderView: UIView {
    private let patternView = UIImageView()
    private let patternMask = CAGradientLayer()
    private let icon = CommunityNotesIconView()
    private var appliedSize: CGSize?
    private var appliedColor: UIColor?

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false

        self.patternMask.colors = [UIColor.black.cgColor, UIColor.black.withAlphaComponent(0.0).cgColor]
        self.patternMask.startPoint = CGPoint(x: 0.5, y: 0.25)
        self.patternMask.endPoint = CGPoint(x: 0.5, y: 1.0)
        self.patternView.layer.mask = self.patternMask
        self.addSubview(self.patternView)

        self.addSubview(self.icon)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(size: CGSize, sealCenter: CGPoint, color: UIColor) {
        if self.appliedSize != size || self.appliedColor != color {
            self.appliedSize = size
            self.appliedColor = color
            self.patternView.image = CommunityNotesHeaderView.generatePattern(size: size, color: color.withMultipliedAlpha(0.14))
        }
        self.patternView.frame = CGRect(origin: .zero, size: size)
        self.patternMask.frame = CGRect(origin: .zero, size: size)
        // The mark's grid keeps Telegram's padding: its drawing is about 0.7 of the side.
        let iconSide: CGFloat = 104.0
        self.icon.frame = CGRect(x: sealCenter.x - iconSide / 2.0, y: sealCenter.y - iconSide / 2.0, width: iconSide, height: iconSide)
        self.icon.update(side: iconSide, color: color)
    }

    func animateIn(delay: Double) {
        self.icon.animateIn(delay: delay)
    }

    /// Check marks, seals, quotes, people and links, scattered on a staggered grid. Seeded, so it never changes.
    private static func generatePattern(size: CGSize, color: UIColor) -> UIImage {
        let names = ["checkmark.seal.fill", "quote.bubble.fill", "person.2.fill", "link", "checkmark.circle.fill", "text.magnifyingglass", "checkmark"]
        var seed: UInt64 = 0x9E3779B97F4A7C15
        func random() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((seed >> 33) % 10000) / 10000.0
        }
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let c = context.cgContext
            let step: CGFloat = 44.0
            var row = 0
            var y: CGFloat = 8.0
            while y < size.height + step {
                var x: CGFloat = row % 2 == 0 ? 10.0 : 10.0 + step / 2.0
                while x < size.width + step {
                    let name = names[min(names.count - 1, Int(random() * CGFloat(names.count)))]
                    let configuration = UIImage.SymbolConfiguration(pointSize: 12.0 + random() * 8.0, weight: .semibold)
                    if let image = UIImage(systemName: name, withConfiguration: configuration)?.withTintColor(color, renderingMode: .alwaysOriginal) {
                        c.saveGState()
                        c.translateBy(x: x + (random() - 0.5) * 12.0, y: y + (random() - 0.5) * 12.0)
                        c.rotate(by: (random() - 0.5) * 0.8)
                        image.draw(in: CGRect(x: -image.size.width / 2.0, y: -image.size.height / 2.0, width: image.size.width, height: image.size.height))
                        c.restoreGState()
                    }
                    x += step
                }
                y += step * 0.78
                row += 1
            }
        }
    }
}

/// One of the three answers: a symbol over a short label, on a rounded tile.
private final class CommunityNoteRatingTileView: UIControl {
    private let iconView = UIImageView()
    private let label = UILabel()
    var action: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.layer.cornerRadius = 18.0
        self.layer.cornerCurve = .continuous
        self.iconView.contentMode = .center
        self.label.textAlignment = .center
        self.label.font = Font.semibold(15.0)
        self.addSubview(self.iconView)
        self.addSubview(self.label)
        self.addTarget(self, action: #selector(self.pressed), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func pressed() {
        self.action?()
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: self.isHighlighted ? 0.08 : 0.25, delay: 0.0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
                self.alpha = self.isHighlighted ? 0.7 : 1.0
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
            })
        }
    }

    func update(symbol: String, title: String, background: UIColor, foreground: UIColor, size: CGSize) {
        self.backgroundColor = background
        self.iconView.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 22.0, weight: .semibold))?.withTintColor(foreground, renderingMode: .alwaysOriginal)
        self.label.text = title
        self.label.textColor = foreground
        self.bounds = CGRect(origin: .zero, size: size)
        self.iconView.frame = CGRect(x: 0.0, y: 12.0, width: size.width, height: 28.0)
        self.label.frame = CGRect(x: 4.0, y: size.height - 32.0, width: size.width - 8.0, height: 20.0)
    }
}

/// The sheet a reader rates someone else's note in: what Community Notes are, the note itself, and three answers.
private final class CommunityNoteRatingContentComponent: Component {
    typealias EnvironmentType = ViewControllerComponentContainer.Environment

    struct Card {
        let image: UIImage
        let sourceSize: CGSize
        let cornerRadius: CGFloat
        let backgroundColor: UIColor
    }

    let noteText: String
    let author: CommunityNoteMessageAttribute.Author?
    let card: Card?
    let host: CommunityNoteRatingTransitionHost
    let rate: (CommunityNoteMessageAttribute.Rating) -> Void
    let close: () -> Void

    init(noteText: String, author: CommunityNoteMessageAttribute.Author?, card: Card?, host: CommunityNoteRatingTransitionHost, rate: @escaping (CommunityNoteMessageAttribute.Rating) -> Void, close: @escaping () -> Void) {
        self.noteText = noteText
        self.author = author
        self.card = card
        self.host = host
        self.rate = rate
        self.close = close
    }

    static func ==(lhs: CommunityNoteRatingContentComponent, rhs: CommunityNoteRatingContentComponent) -> Bool {
        return lhs.noteText == rhs.noteText && lhs.author == rhs.author && lhs.card?.image === rhs.card?.image && lhs.host === rhs.host
    }

    final class View: UIView {
        private let header = CommunityNotesHeaderView()
        private let closeButton = ComponentView<Empty>()
        private let title = ComponentView<Empty>()

        // The note: the post's own block, enlarged (with a source), or drawn here (without one).
        private let cardShadowView = UIView()
        private let cardView = UIView()
        private let cardImageView = UIImageView()
        private let quoteBackground = UIView()
        private let quoteBar = UIView()
        private let quoteTitle = ComponentView<Empty>()
        private let quoteText = ComponentView<Empty>()

        private var rowIcons: [UIImageView] = []
        private var rowTitles: [ComponentView<Empty>] = []
        private var rowTexts: [ComponentView<Empty>] = []
        private var tiles: [CommunityNoteRatingTileView] = []
        /// The first row, when the writer is known: their alias, which opens their card.
        private let authorRowButton = HighlightTrackingButton()
        private let authorChevron = UIImageView()
        private var authorCard: CommunityNoteAuthorCardView?
        private var authorCardDim: UIView?
        private var authorRowFrame: CGRect = .zero
        private var cardArea: CGRect = .zero
        private weak var lastTheme: PresentationTheme?
        private var lastAuthor: CommunityNoteMessageAttribute.Author?

        override init(frame: CGRect) {
            super.init(frame: frame)

            self.addSubview(self.header)

            self.cardView.clipsToBounds = true
            self.cardView.layer.cornerCurve = .continuous
            self.cardImageView.contentMode = .scaleToFill
            self.cardView.addSubview(self.cardImageView)
            self.cardShadowView.layer.shadowColor = UIColor.black.cgColor
            self.cardShadowView.layer.shadowOpacity = communityNoteCardShadowOpacity
            self.cardShadowView.layer.shadowRadius = 14.0
            self.cardShadowView.layer.shadowOffset = CGSize(width: 0.0, height: 4.0)
            self.cardShadowView.addSubview(self.cardView)
            self.addSubview(self.cardShadowView)

            self.quoteBackground.layer.cornerRadius = 14.0
            self.quoteBackground.clipsToBounds = true
            self.addSubview(self.quoteBackground)
            self.quoteBackground.addSubview(self.quoteBar)

            for _ in 0 ..< 3 {
                let icon = UIImageView()
                icon.contentMode = .center
                self.addSubview(icon)
                self.rowIcons.append(icon)
                self.rowTitles.append(ComponentView<Empty>())
                self.rowTexts.append(ComponentView<Empty>())
                let tile = CommunityNoteRatingTileView()
                self.addSubview(tile)
                self.tiles.append(tile)
            }

            self.authorChevron.image = UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.0, weight: .semibold))?.withRenderingMode(.alwaysTemplate)
            self.authorChevron.contentMode = .center
            self.addSubview(self.authorChevron)
            self.addSubview(self.authorRowButton)
            self.authorRowButton.addTarget(self, action: #selector(self.authorRowPressed), for: .touchUpInside)
            self.authorRowButton.highligthedChanged = { [weak self] highlighted in
                guard let self else {
                    return
                }
                let alpha: CGFloat = highlighted ? 0.5 : 1.0
                for view in [self.rowIcons[0], self.rowTitles[0].view, self.rowTexts[0].view, self.authorChevron].compactMap({ $0 }) {
                    if highlighted {
                        view.alpha = alpha
                    } else {
                        UIView.animate(withDuration: 0.2, animations: { view.alpha = alpha })
                    }
                }
            }
        }

        /// The writer's card springs out of their row, over the sheet; a tap anywhere puts it back.
        @objc private func authorRowPressed() {
            guard self.authorCard == nil, let author = self.lastAuthor, let theme = self.lastTheme else {
                return
            }
            let dim = UIView(frame: self.bounds)
            dim.backgroundColor = theme.list.modalBlocksBackgroundColor.withAlphaComponent(0.72)
            dim.alpha = 0.0
            dim.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self.authorCardTapped)))
            self.addSubview(dim)
            self.authorCardDim = dim

            let card = CommunityNoteAuthorCardView()
            let size = card.update(author: author, theme: theme, width: self.cardArea.width)
            card.bounds = CGRect(origin: .zero, size: size)
            card.center = self.authorCardCenter(height: size.height)
            card.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self.authorCardTapped)))
            self.addSubview(card)
            self.authorCard = card

            UIView.animate(withDuration: 0.22, animations: { dim.alpha = 1.0 })
            card.animateIn(from: CGPoint(x: self.authorRowFrame.minX + 15.0, y: self.authorRowFrame.midY))
        }

        /// Over the rows and the answers, its bottom no lower than the answers' (clear of the sheet's rounded corners).
        private func authorCardCenter(height: CGFloat) -> CGPoint {
            return CGPoint(x: self.cardArea.midX, y: min(self.cardArea.midY, self.cardArea.maxY - height / 2.0))
        }

        @objc private func authorCardTapped() {
            guard let card = self.authorCard, let dim = self.authorCardDim else {
                return
            }
            self.authorCard = nil
            self.authorCardDim = nil
            UIView.animate(withDuration: 0.2, animations: { dim.alpha = 0.0 }, completion: { _ in dim.removeFromSuperview() })
            card.animateOut(completion: { card.removeFromSuperview() })
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        private func place(_ componentView: ComponentView<Empty>, frame: CGRect, transition: ComponentTransition, in parent: UIView? = nil) {
            if let view = componentView.view {
                if view.superview == nil {
                    (parent ?? self).addSubview(view)
                }
                transition.setFrame(view: view, frame: frame)
            }
        }

        func update(component: CommunityNoteRatingContentComponent, availableSize: CGSize, state: EmptyComponentState, environment: Environment<EnvironmentType>, transition: ComponentTransition) -> CGSize {
            let environment = environment[EnvironmentType.self].value
            let theme = environment.theme
            let accent = theme.list.itemAccentColor

            self.backgroundColor = .clear

            let sideInset: CGFloat = 24.0
            let contentWidth = max(1.0, availableSize.width - sideInset * 2.0)

            let headerHeight: CGFloat = 150.0
            self.header.frame = CGRect(x: 0.0, y: 0.0, width: availableSize.width, height: headerHeight)
            self.header.update(size: CGSize(width: availableSize.width, height: headerHeight), sealCenter: CGPoint(x: availableSize.width / 2.0, y: 82.0), color: accent)
            component.host.header = self.header

            // The glass close button every sheet has, top left.
            let closeButtonSize = self.closeButton.update(
                transition: .immediate,
                component: AnyComponent(GlassBarButtonComponent(
                    size: CGSize(width: 44.0, height: 44.0),
                    backgroundColor: nil,
                    isDark: theme.overallDarkAppearance,
                    state: .glass,
                    component: AnyComponentWithIdentity(id: "close", component: AnyComponent(
                        BundleIconComponent(
                            name: "Navigation/Close",
                            tintColor: theme.chat.inputPanel.panelControlColor
                        )
                    )),
                    action: { _ in
                        component.close()
                    }
                )),
                environment: {},
                containerSize: CGSize(width: 44.0, height: 44.0)
            )
            self.place(self.closeButton, frame: CGRect(origin: CGPoint(x: environment.safeInsets.left + 16.0, y: 16.0), size: closeButtonSize), transition: transition)

            var contentHeight: CGFloat = headerHeight - 14.0
            let titleSize = self.title.update(
                transition: transition,
                component: AnyComponent(MultilineTextComponent(
                    text: .plain(NSAttributedString(string: CommunityNotesStrings.ratingTitle, font: Font.bold(24.0), textColor: theme.list.itemPrimaryTextColor)),
                    horizontalAlignment: .center,
                    maximumNumberOfLines: 1
                )),
                environment: {},
                containerSize: CGSize(width: contentWidth, height: 100.0)
            )
            self.place(self.title, frame: CGRect(origin: CGPoint(x: floorToScreenPixels((availableSize.width - titleSize.width) / 2.0), y: contentHeight), size: titleSize), transition: transition)
            contentHeight += titleSize.height + 18.0

            // The note.
            let noteFrame: CGRect
            if let card = component.card {
                // The post's own block, scaled up as a whole: the flight from the post is one picture growing.
                let scale = min(contentWidth / card.sourceSize.width, 1.18)
                let size = CGSize(width: floor(card.sourceSize.width * scale), height: floor(card.sourceSize.height * scale))
                noteFrame = CGRect(origin: CGPoint(x: floorToScreenPixels((availableSize.width - size.width) / 2.0), y: contentHeight), size: size)
                let cornerRadius = card.cornerRadius * scale
                self.cardShadowView.isHidden = false
                self.quoteBackground.isHidden = true
                self.cardView.backgroundColor = card.backgroundColor
                self.cardView.layer.cornerRadius = cornerRadius
                self.cardImageView.image = card.image
                transition.setFrame(view: self.cardShadowView, frame: noteFrame)
                self.cardShadowView.layer.shadowPath = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: cornerRadius).cgPath
                self.cardView.frame = CGRect(origin: .zero, size: size)
                self.cardImageView.frame = CGRect(origin: .zero, size: size)
                component.host.cardView = self.cardShadowView
                component.host.cornerRadius = cornerRadius
            } else {
                // No block to take (the rating was opened from the menu): the note, drawn as the block is.
                self.cardShadowView.isHidden = true
                self.quoteBackground.isHidden = false
                let quoteInsets = UIEdgeInsets(top: 11.0, left: 16.0, bottom: 12.0, right: 14.0)
                let quoteTextWidth = contentWidth - quoteInsets.left - quoteInsets.right
                let quoteTitleSize = self.quoteTitle.update(
                    transition: transition,
                    component: AnyComponent(MultilineTextComponent(
                        text: .plain(NSAttributedString(string: CommunityNotesStrings.title, font: Font.semibold(15.0), textColor: accent)),
                        maximumNumberOfLines: 1
                    )),
                    environment: {},
                    containerSize: CGSize(width: quoteTextWidth, height: 100.0)
                )
                let quoteTextSize = self.quoteText.update(
                    transition: transition,
                    component: AnyComponent(MultilineTextComponent(
                        text: .plain(NSAttributedString(string: component.noteText, font: Font.regular(15.0), textColor: theme.list.itemPrimaryTextColor)),
                        maximumNumberOfLines: 6,
                        lineSpacing: 0.1
                    )),
                    environment: {},
                    containerSize: CGSize(width: quoteTextWidth, height: 400.0)
                )
                noteFrame = CGRect(x: sideInset, y: contentHeight, width: contentWidth, height: quoteInsets.top + quoteTitleSize.height + 3.0 + quoteTextSize.height + quoteInsets.bottom)
                self.quoteBackground.backgroundColor = accent.withMultipliedAlpha(0.1)
                self.quoteBar.backgroundColor = accent
                transition.setFrame(view: self.quoteBackground, frame: noteFrame)
                transition.setFrame(view: self.quoteBar, frame: CGRect(x: 0.0, y: 0.0, width: 4.0, height: noteFrame.height))
                self.place(self.quoteTitle, frame: CGRect(origin: CGPoint(x: quoteInsets.left, y: quoteInsets.top), size: quoteTitleSize), transition: transition, in: self.quoteBackground)
                self.place(self.quoteText, frame: CGRect(origin: CGPoint(x: quoteInsets.left, y: quoteInsets.top + quoteTitleSize.height + 3.0), size: quoteTextSize), transition: transition, in: self.quoteBackground)
                component.host.cardView = self.quoteBackground
                component.host.cornerRadius = self.quoteBackground.layer.cornerRadius
            }
            contentHeight = noteFrame.maxY + 24.0

            // What Community Notes are, in three lines.
            let rows: [(String, String, String)] = [
                ("person.2.fill", CommunityNotesStrings.explainReadersTitle, CommunityNotesStrings.explainReadersText),
                ("checkmark.seal.fill", CommunityNotesStrings.explainAgreeTitle, CommunityNotesStrings.explainAgreeText),
                ("link", CommunityNotesStrings.explainSourcesTitle, CommunityNotesStrings.explainSourcesText)
            ]
            let iconColumn: CGFloat = 40.0
            self.lastTheme = theme
            self.lastAuthor = component.author
            let rowsTop = contentHeight
            for (index, (symbol, title, text)) in rows.enumerated() {
                let author = index == 0 ? component.author : nil
                let title = author.flatMap({ "Written by \($0.alias)" }) ?? title
                let text = author.flatMap({ ($0.isTopWriter ? "\(CommunityNotesStrings.topWriter): " : "") + CommunityNotesStrings.authorRecord($0) }) ?? text
                let textX = sideInset + iconColumn
                let textWidth = contentWidth - iconColumn
                let titleSize = self.rowTitles[index].update(
                    transition: transition,
                    component: AnyComponent(MultilineTextComponent(
                        text: .plain(NSAttributedString(string: title, font: Font.semibold(15.0), textColor: theme.list.itemPrimaryTextColor)),
                        maximumNumberOfLines: 1
                    )),
                    environment: {},
                    containerSize: CGSize(width: textWidth, height: 100.0)
                )
                let textSize = self.rowTexts[index].update(
                    transition: transition,
                    component: AnyComponent(MultilineTextComponent(
                        text: .plain(NSAttributedString(string: text, font: Font.regular(14.0), textColor: theme.list.itemSecondaryTextColor)),
                        maximumNumberOfLines: 0,
                        lineSpacing: 0.1
                    )),
                    environment: {},
                    containerSize: CGSize(width: textWidth, height: 200.0)
                )
                let icon = self.rowIcons[index]
                if let author {
                    // The alias's own picture, where the row's symbol would be.
                    icon.image = CommunityNoteAuthorAvatar.image(author: author, side: 30.0)
                    icon.frame = CGRect(x: sideInset - 1.0, y: contentHeight + 2.0, width: 30.0, height: 30.0)
                } else {
                    icon.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 19.0, weight: .semibold))?.withTintColor(accent, renderingMode: .alwaysOriginal)
                    icon.frame = CGRect(x: sideInset, y: contentHeight, width: 28.0, height: 28.0)
                }
                self.place(self.rowTitles[index], frame: CGRect(origin: CGPoint(x: textX, y: contentHeight), size: titleSize), transition: transition)
                self.place(self.rowTexts[index], frame: CGRect(origin: CGPoint(x: textX, y: contentHeight + titleSize.height + 1.0), size: textSize), transition: transition)
                if index == 0 {
                    self.authorRowFrame = CGRect(x: sideInset, y: contentHeight - 6.0, width: contentWidth, height: titleSize.height + 1.0 + textSize.height + 12.0)
                }
                contentHeight += titleSize.height + 1.0 + textSize.height + (index == rows.count - 1 ? 0.0 : 14.0)
            }
            contentHeight += 24.0
            self.authorRowButton.isHidden = component.author == nil
            self.authorChevron.isHidden = component.author == nil
            self.authorRowButton.frame = self.authorRowFrame
            self.authorChevron.tintColor = theme.list.itemSecondaryTextColor.withMultipliedAlpha(0.6)
            self.authorChevron.frame = CGRect(x: self.authorRowFrame.maxX - 16.0, y: self.authorRowFrame.midY - 10.0, width: 16.0, height: 20.0)

            // The answers, side by side.
            let tileSpacing: CGFloat = 10.0
            let tileSize = CGSize(width: floor((contentWidth - tileSpacing * 2.0) / 3.0), height: 78.0)
            // Plain answers, none picked in advance: a tap rates the note and closes the sheet.
            let answers: [(String, String, CommunityNoteMessageAttribute.Rating)] = [
                ("hand.thumbsup.fill", CommunityNotesStrings.ratingHelpful, .helpful),
                ("circle.lefthalf.filled", CommunityNotesStrings.ratingSomewhat, .somewhatHelpful),
                ("hand.thumbsdown.fill", CommunityNotesStrings.ratingNotHelpful, .notHelpful)
            ]
            for (index, (symbol, title, rating)) in answers.enumerated() {
                let tile = self.tiles[index]
                tile.update(
                    symbol: symbol,
                    title: title,
                    background: theme.list.itemPrimaryTextColor.withMultipliedAlpha(0.07),
                    foreground: theme.list.itemPrimaryTextColor,
                    size: tileSize
                )
                tile.center = CGPoint(x: sideInset + (tileSize.width + tileSpacing) * CGFloat(index) + tileSize.width / 2.0, y: contentHeight + tileSize.height / 2.0)
                tile.action = {
                    component.rate(rating)
                }
            }
            contentHeight += tileSize.height
            // The writer's card sits over the rows and the answers.
            self.cardArea = CGRect(x: sideInset, y: rowsTop - 8.0, width: contentWidth, height: contentHeight - rowsTop + 8.0)
            if let card = self.authorCard {
                card.center = self.authorCardCenter(height: card.bounds.height)
                self.authorCardDim?.frame = CGRect(origin: .zero, size: CGSize(width: availableSize.width, height: contentHeight + 200.0))
            }
            contentHeight += max(30.0, environment.safeInsets.bottom + 8.0)

            return CGSize(width: availableSize.width, height: contentHeight)
        }
    }

    func makeView() -> View {
        return View(frame: CGRect())
    }

    func update(view: View, availableSize: CGSize, state: EmptyComponentState, environment: Environment<EnvironmentType>, transition: ComponentTransition) -> CGSize {
        return view.update(component: self, availableSize: availableSize, state: state, environment: environment, transition: transition)
    }
}

/// How the note is picked up and put down: it rises (scales up, tilts, lifts off with a deeper shadow) over
/// `riseEnd` seconds, floats until `dropStart`, then drops into place on an underdamped spring, dipping just below
/// its resting size and settling.
private struct CommunityNoteLift {
    var riseEnd: Double
    var dropStart: Double
    /// Radians at the top of the lift; the drop swings it back through zero.
    var tilt: CGFloat

    static let scale: CGFloat = 0.06
    static let height: CGFloat = 14.0
    static let dampingRatio: Double = 0.45
    static let angularFrequency: Double = 22.0
    /// The bounce is under a point (0.05 of the lift) by then; the last keyframe puts it to rest.
    static let settleTime: Double = 0.34

    var duration: Double {
        return self.dropStart + CommunityNoteLift.settleTime
    }

    /// 0 on the post or in the sheet, 1 at the top of the lift; below 0 while it bounces after the drop.
    func amount(at t: Double) -> CGFloat {
        if t <= 0.0 {
            return 0.0
        }
        if t < self.riseEnd {
            let p = t / self.riseEnd
            return CGFloat(1.0 - pow(1.0 - p, 3.0))
        }
        if t < self.dropStart {
            return 1.0
        }
        let tau = t - self.dropStart
        let zeta = CommunityNoteLift.dampingRatio
        let omega = CommunityNoteLift.angularFrequency
        let dampedOmega = omega * sqrt(1.0 - zeta * zeta)
        return CGFloat(exp(-zeta * omega * tau) * (cos(dampedOmega * tau) + zeta * omega / dampedOmega * sin(dampedOmega * tau)))
    }
}

/// The note block in flight between the post and the sheet: one picture of it that moves and scales as a whole.
/// The block's badge is a second picture on top, of the badge alone, that fades: the sheet's copy has none. It
/// lives in the window, above the sheet, so it outlasts the sheet.
///
/// Two layers of motion. The view itself travels: on the way in, on the sheet's own curve, started with the
/// sheet's rise, so it covers the same fraction of its way as the sheet in every frame and lands with it (curves of
/// its own arrived early and waited while the sheet slid in under it); on the way back, where nothing needs to keep
/// pace with it, on a spring. Inside it, `liftView` is picked up and put down (`CommunityNoteLift`). All of it is
/// Core Animation, run by the render server: on every frame the screen draws, and never stalled by the main thread.
private final class CommunityNoteFlightView: UIView {
    /// The sheet's own: `SheetComponent` rises on exactly this (UIKit's keyboard curve, 0.4 s).
    static let sheetTransition = ContainedViewLayoutTransition.animated(duration: 0.4, curve: .spring)

    private let liftView = UIView()
    private let clipView = UIView()
    private let cardImageView = UIImageView()
    private let badgeImageView = UIImageView()

    init(size: CGSize, source: CommunityNoteTransitionSource, cornerRadius: CGFloat) {
        super.init(frame: CGRect(origin: .zero, size: size))
        self.isUserInteractionEnabled = false

        self.liftView.frame = self.bounds
        self.liftView.layer.shadowColor = UIColor.black.cgColor
        self.liftView.layer.shadowPath = UIBezierPath(roundedRect: self.bounds, cornerRadius: cornerRadius).cgPath
        self.addSubview(self.liftView)

        self.clipView.frame = self.bounds
        self.clipView.clipsToBounds = true
        self.clipView.layer.cornerRadius = cornerRadius
        self.clipView.layer.cornerCurve = .continuous
        self.clipView.backgroundColor = source.backgroundColor
        self.liftView.addSubview(self.clipView)

        for (view, image) in [(self.cardImageView, source.cardImage), (self.badgeImageView, source.badgeImage)] {
            view.image = image
            view.contentMode = .scaleToFill
            view.frame = self.bounds
            self.clipView.addSubview(view)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Travels from `from` to `to` (centres, and scales of its own size) while being picked up and put down.
    /// `withSheet`: on the sheet's curve (the way in). Otherwise on a spring, starting at `velocity` (points per
    /// second, down positive: a released drag's), so a note let go of while moving down slows and curves back up.
    /// `completion` runs once it has settled.
    func fly(from: (CGPoint, CGFloat), to: (CGPoint, CGFloat), withSheet: Bool, velocity: CGFloat = 0.0, lift: CommunityNoteLift, shadow: (Float, Float), badgeAlpha: (CGFloat, CGFloat), completion: @escaping () -> Void) {
        UIView.performWithoutAnimation {
            self.center = from.0
            self.transform = CGAffineTransform(scaleX: from.1, y: from.1)
        }
        let travel = {
            self.center = to.0
            self.transform = CGAffineTransform(scaleX: to.1, y: to.1)
        }
        if withSheet {
            CommunityNoteFlightView.sheetTransition.animateView(travel)
        } else {
            // UIKit's spring velocity is in distances per second, positive towards the end value.
            let distance = to.0.y - from.0.y
            let normalizedVelocity = abs(distance) > 1.0 ? max(-30.0, min(30.0, velocity / distance)) : 0.0
            UIView.animate(withDuration: 0.6, delay: 0.0, usingSpringWithDamping: 0.82, initialSpringVelocity: normalizedVelocity, options: [], animations: travel)
        }

        self.badgeImageView.alpha = badgeAlpha.1
        self.badgeImageView.layer.animateAlpha(from: badgeAlpha.0, to: badgeAlpha.1, duration: 0.2)

        CATransaction.begin()
        CATransaction.setCompletionBlock(completion)
        self.animateLift(lift, shadow: shadow)
        CATransaction.commit()
    }

    /// The lift as keyframes sampled at 120 Hz: the spring is computed here, played by the render server.
    private func animateLift(_ lift: CommunityNoteLift, shadow: (Float, Float)) {
        let duration = lift.duration
        let steps = max(2, Int(duration * 120.0))
        var transforms: [NSValue] = []
        var opacities: [NSNumber] = []
        var radii: [NSNumber] = []
        var offsets: [NSValue] = []
        for i in 0 ... steps {
            let t = duration * Double(i) / Double(steps)
            let x = lift.amount(at: t)
            var transform = CATransform3DMakeTranslation(0.0, -CommunityNoteLift.height * x, 0.0)
            transform = CATransform3DRotate(transform, lift.tilt * x, 0.0, 0.0, 1.0)
            transform = CATransform3DScale(transform, 1.0 + CommunityNoteLift.scale * x, 1.0 + CommunityNoteLift.scale * x, 1.0)
            transforms.append(NSValue(caTransform3D: transform))
            // From the shadow it leaves to the one it lands in, deeper the higher it is.
            let handover = Float(min(1.0, t / (lift.dropStart + 0.12)))
            let raised = Float(max(0.0, x))
            opacities.append(NSNumber(value: shadow.0 + (shadow.1 - shadow.0) * handover + 0.14 * raised))
            radii.append(NSNumber(value: 14.0 + 12.0 * Double(raised)))
            offsets.append(NSValue(cgSize: CGSize(width: 0.0, height: 4.0 + 10.0 * CGFloat(raised))))
        }
        let layer = self.liftView.layer
        layer.transform = CATransform3DIdentity
        layer.shadowOpacity = shadow.1
        layer.shadowRadius = 14.0
        layer.shadowOffset = CGSize(width: 0.0, height: 4.0)
        for (keyPath, values) in [("transform", transforms as [Any]), ("shadowOpacity", opacities), ("shadowRadius", radii), ("shadowOffset", offsets)] {
            let animation = CAKeyframeAnimation(keyPath: keyPath)
            animation.values = values
            animation.duration = duration
            animation.calculationMode = .linear
            layer.add(animation, forKey: "lift." + keyPath)
        }
    }
}

private final class CommunityNoteRatingScreenComponent: Component {
    typealias EnvironmentType = ViewControllerComponentContainer.Environment

    let noteText: String
    let author: CommunityNoteMessageAttribute.Author?
    let transitionSource: CommunityNoteTransitionSource?
    let rate: (CommunityNoteMessageAttribute.Rating) -> Void

    init(noteText: String, author: CommunityNoteMessageAttribute.Author?, transitionSource: CommunityNoteTransitionSource?, rate: @escaping (CommunityNoteMessageAttribute.Rating) -> Void) {
        self.noteText = noteText
        self.author = author
        self.transitionSource = transitionSource
        self.rate = rate
    }

    static func ==(lhs: CommunityNoteRatingScreenComponent, rhs: CommunityNoteRatingScreenComponent) -> Bool {
        return lhs.noteText == rhs.noteText && lhs.author == rhs.author && lhs.transitionSource === rhs.transitionSource
    }

    final class View: UIView {
        private let sheet = ComponentView<(EnvironmentType, SheetComponentEnvironment)>()
        private let animateOut = ActionSlot<Action<Void>>()
        private let host = CommunityNoteRatingTransitionHost()

        private var component: CommunityNoteRatingScreenComponent?
        private var environment: EnvironmentType?
        private var didFlyIn = false
        private var didAnimateMark = false
        private var didFlyBack = false
        private var pendingFlyIn: CommunityNoteTransitionSource?
        private weak var flyInFlight: UIView?

        override func didMoveToWindow() {
            super.didMoveToWindow()

            if self.window != nil, let source = self.pendingFlyIn {
                self.pendingFlyIn = nil
                self.flyIn(source: source)
            }
        }

        /// The post's block moves into the sheet and grows to the sheet's copy of it, which is the same picture.
        ///
        /// It starts in the same transaction as the sheet's rise and runs the same UIKit curve for the same time, so
        /// it covers the same fraction of its way as the sheet does in every frame and lands with it. (Curves of its
        /// own arrived before the sheet and waited, or pulled the note down towards the sheet in the first frames.)
        private func flyIn(source: CommunityNoteTransitionSource) {
            guard let cardView = self.host.cardView, let window = self.window ?? source.window else {
                return
            }
            // The sheet's rise has set its final layout already (only its presentation is still below the screen).
            let target = cardView.convert(cardView.bounds, to: nil)
            let sourceScale = source.frame.width / max(1.0, target.width)
            cardView.alpha = 0.0

            let flight = CommunityNoteFlightView(size: target.size, source: source, cornerRadius: self.host.cornerRadius)
            window.addSubview(flight)
            self.flyInFlight = flight
            source.setHidden(true)
            // Picked up off the post at once; the drop starts just before the sheet arrives (0.4 s), so the note falls
            // into its place as the sheet lands under it.
            flight.fly(
                from: (CGPoint(x: source.frame.midX, y: source.frame.midY), sourceScale),
                to: (CGPoint(x: target.midX, y: target.midY), 1.0),
                withSheet: true,
                lift: CommunityNoteLift(riseEnd: 0.2, dropStart: 0.28, tilt: -0.045),
                shadow: (0.0, communityNoteCardShadowOpacity),
                badgeAlpha: (1.0, 0.0),
                completion: { [weak self, weak flight, weak cardView] in
                    guard let flight, flight.superview != nil else {
                        return
                    }
                    flight.removeFromSuperview()
                    if self?.didFlyBack != true {
                        cardView?.alpha = 1.0
                    }
                }
            )
        }

        /// The note goes back into the post as the sheet goes down. `completion` runs once it has landed.
        private func flyBack(source: CommunityNoteTransitionSource, velocity: CGFloat = 0.0, completion: @escaping () -> Void) {
            guard let cardView = self.host.cardView, let window = self.window ?? source.window else {
                source.setHidden(false)
                completion()
                return
            }
            // The sheet is at rest, so its copy's place is its model frame. The sheet drops away on its own; the note
            // goes straight back to the post on the curve it came on.
            var from = cardView.convert(cardView.bounds, to: nil)
            // Closed while the note was still flying in: it leaves from where that flight is now, which goes.
            if let flyInFlight = self.flyInFlight, flyInFlight.superview != nil, let presented = flyInFlight.layer.presentation() {
                from = CGRect(x: presented.position.x - from.width / 2.0, y: presented.position.y - from.height / 2.0, width: from.width, height: from.height)
                flyInFlight.removeFromSuperview()
            }
            let sourceScale = source.frame.width / max(1.0, from.width)
            cardView.alpha = 0.0

            let flight = CommunityNoteFlightView(size: from.size, source: source, cornerRadius: self.host.cornerRadius)
            window.addSubview(flight)
            // Picked up out of the sheet, carried back on a spring, dropped into the post as it gets there.
            flight.fly(
                from: (CGPoint(x: from.midX, y: from.midY), 1.0),
                to: (CGPoint(x: source.frame.midX, y: source.frame.midY), sourceScale),
                withSheet: false,
                velocity: velocity,
                lift: CommunityNoteLift(riseEnd: 0.14, dropStart: 0.24, tilt: 0.045),
                shadow: (communityNoteCardShadowOpacity, 0.0),
                badgeAlpha: (0.0, 1.0),
                completion: { [weak flight] in
                    source.setHidden(false)
                    flight?.removeFromSuperview()
                    completion()
                }
            )
        }

        /// A drag released far or fast enough: the sheet slides out on its own and only then asks to be dismissed (not
        /// animated), so the note leaves for the post now, from where the finger let go of it. Waiting for that ask
        /// left a hole in the post while the sheet slid out, and the note popped back into it at the end.
        private func willDismissByDrag() {
            guard let source = self.component?.transitionSource, !self.didFlyBack else {
                return
            }
            self.didFlyBack = true
            // The finger's speed as it let go, from the sheet's own drag (still ending, so its velocity holds).
            var scrollView: UIView? = self.host.cardView
            while let view = scrollView, !(view is UIScrollView) {
                scrollView = view.superview
            }
            let velocity = (scrollView as? UIScrollView)?.panGestureRecognizer.velocity(in: nil).y ?? 0.0
            self.flyBack(source: source, velocity: velocity, completion: {})
        }

        private func dismiss(animated: Bool, rating: CommunityNoteMessageAttribute.Rating? = nil) {
            guard let component = self.component, let controller = self.environment?.controller else {
                return
            }
            let applyRating = {
                if let rating {
                    component.rate(rating)
                }
            }
            if let source = component.transitionSource, !self.didFlyBack {
                self.didFlyBack = true
                // The rating lands after the note does, so the badge is seen to change under the post. Not animated
                // (the sheet dragged all the way off), the note still goes back, from wherever its copy is now.
                self.flyBack(source: source, completion: {
                    Queue.mainQueue().after(0.04, applyRating)
                })
            } else {
                applyRating()
            }
            if animated {
                self.animateOut.invoke(Action { _ in
                    controller()?.dismiss(completion: nil)
                })
            } else {
                controller()?.dismiss(animated: false, completion: nil)
            }
        }

        func update(component: CommunityNoteRatingScreenComponent, availableSize: CGSize, state: EmptyComponentState, environment: Environment<EnvironmentType>, transition: ComponentTransition) -> CGSize {
            self.component = component
            let environment = environment[EnvironmentType.self].value
            self.environment = environment

            let theme = environment.theme
            let card = component.transitionSource.flatMap { source in
                CommunityNoteRatingContentComponent.Card(image: source.cardImage, sourceSize: source.frame.size, cornerRadius: source.cornerRadius, backgroundColor: source.backgroundColor)
            }
            let sheetSize = self.sheet.update(
                transition: transition,
                component: AnyComponent(SheetComponent<EnvironmentType>(
                    content: AnyComponent<EnvironmentType>(CommunityNoteRatingContentComponent(
                        noteText: component.noteText,
                        author: component.author,
                        card: card,
                        host: self.host,
                        rate: { [weak self] rating in
                            self?.dismiss(animated: true, rating: rating)
                        },
                        close: { [weak self] in
                            self?.dismiss(animated: true)
                        }
                    )),
                    style: .glass,
                    backgroundColor: .color(theme.list.modalBlocksBackgroundColor),
                    followContentSizeChanges: true,
                    clipsContent: true,
                    animateOut: self.animateOut,
                    willDismiss: { [weak self] in
                        self?.willDismissByDrag()
                    }
                )),
                environment: {
                    environment
                    SheetComponentEnvironment(
                        metrics: environment.metrics,
                        deviceMetrics: environment.deviceMetrics,
                        isDisplaying: environment.isVisible,
                        isCentered: environment.presentsFloatingPanels,
                        hasInputHeight: !environment.inputHeight.isZero,
                        regularMetricsSize: CGSize(width: 430.0, height: 900.0),
                        dismiss: { [weak self] animated in
                            self?.dismiss(animated: animated)
                        }
                    )
                },
                containerSize: availableSize
            )
            if let sheetView = self.sheet.view {
                if sheetView.superview == nil {
                    self.addSubview(sheetView)
                }
                transition.setFrame(view: sheetView, frame: CGRect(origin: .zero, size: sheetSize))
            }

            // The mark arrives as the sheet comes up under it (the rise takes 0.4 s), however the sheet was opened.
            if environment.isVisible, !self.didAnimateMark, let header = self.host.header {
                self.didAnimateMark = true
                header.animateIn(delay: 0.16)
            }

            // The sheet starts rising in the update that first sees it visible; the note leaves the post with it.
            if environment.isVisible, !self.didFlyIn, let source = component.transitionSource {
                self.didFlyIn = true
                if self.window != nil {
                    self.flyIn(source: source)
                } else {
                    // The sheet becomes visible before its view is in the window, where the note's place in the
                    // window can be read: the flight starts as the view enters it, before a frame is drawn.
                    self.pendingFlyIn = source
                }
            }

            return availableSize
        }
    }

    func makeView() -> View {
        return View(frame: CGRect())
    }

    func update(view: View, availableSize: CGSize, state: EmptyComponentState, environment: Environment<EnvironmentType>, transition: ComponentTransition) -> CGSize {
        return view.update(component: self, availableSize: availableSize, state: state, environment: environment, transition: transition)
    }
}

public final class CommunityNoteRatingScreen: ViewControllerComponentContainer {
    public init(context: AccountContext, noteText: String, author: CommunityNoteMessageAttribute.Author? = nil, transitionSource: CommunityNoteTransitionSource? = nil, rate: @escaping (CommunityNoteMessageAttribute.Rating) -> Void) {
        super.init(
            context: context,
            component: CommunityNoteRatingScreenComponent(noteText: noteText, author: author, transitionSource: transitionSource, rate: rate),
            navigationBarAppearance: .none,
            statusBarStyle: .ignore,
            theme: .default
        )

        self.navigationPresentation = .flatModal
    }

    required public init(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
