import Foundation
import UIKit
import TelegramCore
import TelegramPresentationData
import Display

/// A note writer's picture: their alias's emoji on a gradient in one of Telegram's peer colours. Anonymous by design: the
/// same for every reader, and nothing of the writer's own account in it.
public enum CommunityNoteAuthorAvatar {
    /// Top and bottom colours, in the order of the peer name colours (red, orange, violet, green, cyan, blue, pink).
    private static let gradients: [(UInt32, UInt32)] = [
        (0xff885e, 0xff516a),
        (0xffcd6a, 0xffa85c),
        (0x82b1ff, 0x665fff),
        (0xa0de7e, 0x54cb68),
        (0x53edd6, 0x28c9b7),
        (0x72d5fd, 0x2a9ef1),
        (0xe0a2f3, 0xd669ed)
    ]

    public static func image(author: CommunityNoteMessageAttribute.Author, side: CGFloat) -> UIImage {
        let (top, bottom) = gradients[Int(abs(author.colorIndex)) % gradients.count]
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            let c = context.cgContext
            c.addEllipse(in: CGRect(x: 0.0, y: 0.0, width: side, height: side))
            c.clip()
            let colors = [UIColor(rgb: top).cgColor, UIColor(rgb: bottom).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
                c.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0.0, y: side), options: [])
            }
            let string = NSAttributedString(string: author.emoji, attributes: [.font: UIFont.systemFont(ofSize: side * 0.56)])
            let size = string.size()
            string.draw(at: CGPoint(x: (side - size.width) / 2.0, y: (side - size.height) / 2.0 + side * 0.02))
        }
    }
}

/// A writer's card: who wrote the note, as far as anyone can know. Their alias and picture, whether they are a top
/// writer, their record (notes written, the share rated helpful, since when), and why there is no more to know.
final class CommunityNoteAuthorCardView: UIView {
    private let shadowView = UIView()
    private let backgroundView = UIView()
    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let badgeBackground = UIView()
    private let badgeLabel = UILabel()
    private var statValues: [UILabel] = []
    private var statLabels: [UILabel] = []
    private var statSeparators: [UIView] = []
    private let separator = UIView()
    private let lockView = UIImageView()
    private let explanationLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.shadowView.layer.shadowColor = UIColor.black.cgColor
        self.shadowView.layer.shadowOpacity = 0.14
        self.shadowView.layer.shadowRadius = 24.0
        self.shadowView.layer.shadowOffset = CGSize(width: 0.0, height: 8.0)
        self.addSubview(self.shadowView)
        self.backgroundView.layer.cornerRadius = 26.0
        self.backgroundView.layer.cornerCurve = .continuous
        self.backgroundView.clipsToBounds = true
        self.addSubview(self.backgroundView)
        for view in [self.avatarView, self.nameLabel, self.badgeBackground, self.separator, self.lockView, self.explanationLabel] as [UIView] {
            self.backgroundView.addSubview(view)
        }
        self.badgeBackground.addSubview(self.badgeLabel)
        self.nameLabel.textAlignment = .center
        self.badgeLabel.textAlignment = .center
        self.explanationLabel.numberOfLines = 0
        self.explanationLabel.textAlignment = .center
        for index in 0 ..< 3 {
            let value = UILabel()
            value.textAlignment = .center
            let label = UILabel()
            label.textAlignment = .center
            self.backgroundView.addSubview(value)
            self.backgroundView.addSubview(label)
            self.statValues.append(value)
            self.statLabels.append(label)
            if index > 0 {
                let line = UIView()
                self.backgroundView.addSubview(line)
                self.statSeparators.append(line)
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Lays the card out `width` wide; returns its size.
    func update(author: CommunityNoteMessageAttribute.Author, theme: PresentationTheme, width: CGFloat) -> CGSize {
        let accent = theme.list.itemAccentColor
        let primary = theme.list.itemPrimaryTextColor
        let secondary = theme.list.itemSecondaryTextColor
        self.backgroundView.backgroundColor = theme.list.itemBlocksBackgroundColor

        var y: CGFloat = 22.0
        let avatarSide: CGFloat = 68.0
        self.avatarView.image = CommunityNoteAuthorAvatar.image(author: author, side: avatarSide)
        self.avatarView.frame = CGRect(x: (width - avatarSide) / 2.0, y: y, width: avatarSide, height: avatarSide)
        y += avatarSide + 10.0

        self.nameLabel.attributedText = NSAttributedString(string: author.alias, attributes: [.font: UIFont.systemFont(ofSize: 21.0, weight: .bold), .foregroundColor: primary])
        self.nameLabel.frame = CGRect(x: 16.0, y: y, width: width - 32.0, height: 26.0)
        y += 26.0 + 6.0

        self.badgeBackground.isHidden = !author.isTopWriter
        if author.isTopWriter {
            let badgeText = NSAttributedString(string: CommunityNotesStrings.topWriter, attributes: [.font: UIFont.systemFont(ofSize: 13.0, weight: .semibold), .foregroundColor: accent])
            self.badgeLabel.attributedText = badgeText
            let badgeSize = CGSize(width: ceil(badgeText.size().width) + 20.0, height: 24.0)
            self.badgeBackground.backgroundColor = accent.withMultipliedAlpha(0.12)
            self.badgeBackground.layer.cornerRadius = badgeSize.height / 2.0
            self.badgeBackground.frame = CGRect(x: (width - badgeSize.width) / 2.0, y: y, width: badgeSize.width, height: badgeSize.height)
            self.badgeLabel.frame = CGRect(origin: .zero, size: badgeSize)
            y += badgeSize.height + 18.0
        } else {
            y += 12.0
        }

        // The record, in three columns.
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM yyyy"
        let since = formatter.string(from: Date(timeIntervalSince1970: Double(author.sinceDate)))
        let stats: [(String, String)] = [
            ("\(author.noteCount)", CommunityNotesStrings.authorNotes),
            ("\(author.helpfulPercent)%", CommunityNotesStrings.authorHelpful),
            (since, CommunityNotesStrings.authorSince)
        ]
        let columnWidth = floor((width - 24.0) / 3.0)
        for (index, (value, label)) in stats.enumerated() {
            let x = 12.0 + columnWidth * CGFloat(index)
            self.statValues[index].attributedText = NSAttributedString(string: value, attributes: [.font: UIFont.systemFont(ofSize: 19.0, weight: .semibold), .foregroundColor: primary])
            self.statValues[index].frame = CGRect(x: x, y: y, width: columnWidth, height: 24.0)
            self.statLabels[index].attributedText = NSAttributedString(string: label, attributes: [.font: UIFont.systemFont(ofSize: 13.0), .foregroundColor: secondary])
            self.statLabels[index].frame = CGRect(x: x, y: y + 25.0, width: columnWidth, height: 17.0)
            if index > 0 {
                let line = self.statSeparators[index - 1]
                line.backgroundColor = theme.list.itemPlainSeparatorColor
                line.frame = CGRect(x: x - 0.5, y: y + 6.0, width: 1.0 / UIScreen.main.scale, height: 32.0)
            }
        }
        y += 42.0 + 18.0

        self.separator.backgroundColor = theme.list.itemPlainSeparatorColor
        self.separator.frame = CGRect(x: 20.0, y: y, width: width - 40.0, height: 1.0 / UIScreen.main.scale)
        y += 14.0

        // Why there is no more to know.
        self.lockView.image = UIImage(systemName: "lock.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.0, weight: .semibold))?.withTintColor(secondary, renderingMode: .alwaysOriginal)
        self.lockView.contentMode = .center
        self.lockView.frame = CGRect(x: (width - 20.0) / 2.0, y: y, width: 20.0, height: 18.0)
        y += 20.0
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = 1.0
        let explanation = NSAttributedString(string: CommunityNotesStrings.aliasExplanation, attributes: [.font: UIFont.systemFont(ofSize: 14.0), .foregroundColor: secondary, .paragraphStyle: paragraph])
        self.explanationLabel.attributedText = explanation
        let explanationHeight = ceil(explanation.boundingRect(with: CGSize(width: width - 48.0, height: 200.0), options: .usesLineFragmentOrigin, context: nil).height)
        self.explanationLabel.frame = CGRect(x: 24.0, y: y, width: width - 48.0, height: explanationHeight)
        y += explanationHeight + 20.0

        let size = CGSize(width: width, height: y)
        self.backgroundView.frame = CGRect(origin: .zero, size: size)
        self.shadowView.frame = CGRect(origin: .zero, size: size)
        self.shadowView.layer.shadowPath = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 26.0).cgPath
        return size
    }

    /// Springs out of `point` (in the superview): from small at the row's picture to its place, the avatar a beat after.
    func animateIn(from point: CGPoint) {
        let offset = CGPoint(x: point.x - self.center.x, y: point.y - self.center.y)
        self.transform = CGAffineTransform(translationX: offset.x, y: offset.y).scaledBy(x: 0.2, y: 0.2)
        self.alpha = 0.0
        UIView.animate(withDuration: 0.5, delay: 0.0, usingSpringWithDamping: 0.78, initialSpringVelocity: 0.0, options: [.allowUserInteraction], animations: {
            self.transform = .identity
        })
        UIView.animate(withDuration: 0.16, animations: {
            self.alpha = 1.0
        })
        self.avatarView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        UIView.animate(withDuration: 0.55, delay: 0.08, usingSpringWithDamping: 0.55, initialSpringVelocity: 0.0, options: [], animations: {
            self.avatarView.transform = .identity
        })
    }

    func animateOut(completion: @escaping () -> Void) {
        UIView.animate(withDuration: 0.2, delay: 0.0, options: [.curveEaseIn], animations: {
            self.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
            self.alpha = 0.0
        }, completion: { _ in
            completion()
        })
    }
}
