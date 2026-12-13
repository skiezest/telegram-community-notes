import Foundation
import UIKit

/// Community Notes' mark: a message bubble with two lines of text and a pencil writing the second, in Telegram's own
/// icon language. It is drawn on the geometry of Telegram's Message icon (the bubble: radius 3, the tail straight down
/// and back on a diagonal) and Edit icon (the pencil: a blunt tip, a separate eraser cap), on their 24 × 24 grid.
///
/// The solid form: the bubble filled, its lines knocked out of it, the pencil lying in a channel knocked out of it.
/// Every measure is in grid units, scaled to the side asked for, so the bot's picture and the sheet's header draw the
/// same mark.
public enum CommunityNotesIcon {
    static let grid: CGFloat = 24.0
    /// The width of the bubble's outline, as Telegram's line icons.
    static let outline: CGFloat = 1.33
    /// The width of a knocked-out line of text.
    static let textLine: CGFloat = 1.55
    /// The pencil's width, and the gap kept clear around it.
    static let pencilWidth: CGFloat = 2.3
    static let pencilGap: CGFloat = 1.15

    static let firstLine = (from: CGPoint(x: 8.0, y: 9.4), to: CGPoint(x: 13.2, y: 9.4))
    static let secondLine = (from: CGPoint(x: 8.0, y: 13.4), to: CGPoint(x: 10.4, y: 13.4))
    /// Where the pencil writes: the end of the second line, with the gap.
    static let pencilTip = CGPoint(x: 12.3, y: 13.4)

    /// The bubble's outline, a centre line: stroked at `outline` and filled.
    static func bubblePath() -> CGPath {
        let left: CGFloat = 4.0, right: CGFloat = 20.0, top: CGFloat = 5.0, bottom: CGFloat = 18.0, radius: CGFloat = 3.0
        let path = CGMutablePath()
        path.move(to: CGPoint(x: left + radius, y: top))
        path.addLine(to: CGPoint(x: right - radius, y: top))
        path.addArc(tangent1End: CGPoint(x: right, y: top), tangent2End: CGPoint(x: right, y: top + radius), radius: radius)
        path.addLine(to: CGPoint(x: right, y: bottom - radius))
        path.addArc(tangent1End: CGPoint(x: right, y: bottom), tangent2End: CGPoint(x: right - radius, y: bottom), radius: radius)
        // The tail: back on a diagonal to its point, straight up.
        path.addLine(to: CGPoint(x: 12.3, y: bottom))
        path.addLine(to: CGPoint(x: 8.0, y: 21.0))
        path.addLine(to: CGPoint(x: 8.0, y: bottom))
        path.addLine(to: CGPoint(x: left + radius, y: bottom))
        path.addArc(tangent1End: CGPoint(x: left, y: bottom), tangent2End: CGPoint(x: left, y: bottom - radius), radius: radius)
        path.addLine(to: CGPoint(x: left, y: top + radius))
        path.addArc(tangent1End: CGPoint(x: left, y: top), tangent2End: CGPoint(x: left + radius, y: top), radius: radius)
        path.closeSubpath()
        return path
    }

    /// Lays the pencil's own frame (its tip at the origin, pointing along -x) over the grid: tip at `pencilTip`, the
    /// pencil rising up and to the right at 45°, as in Edit.
    static func pencilTransform(offset: CGPoint = .zero) -> CGAffineTransform {
        return CGAffineTransform(translationX: pencilTip.x + offset.x, y: pencilTip.y + offset.y).rotated(by: -CGFloat.pi / 4.0)
    }

    /// The pencil, in its own frame: the body with its blunt tip, and the eraser cap apart from it.
    static func pencilPath(offset: CGPoint = .zero) -> CGPath {
        let h = pencilWidth / 2.0
        let bodyStart: CGFloat = 1.77, bodyEnd: CGFloat = 12.3, capStart: CGFloat = 13.1, capEnd: CGFloat = 13.9
        let path = CGMutablePath()
        path.move(to: CGPoint(x: bodyStart, y: -h))
        path.addLine(to: CGPoint(x: bodyEnd, y: -h))
        path.addLine(to: CGPoint(x: bodyEnd, y: h))
        path.addLine(to: CGPoint(x: bodyStart, y: h))
        path.addQuadCurve(to: CGPoint(x: -0.05, y: 0.0), control: CGPoint(x: 0.55, y: h * 0.55))
        path.addQuadCurve(to: CGPoint(x: bodyStart, y: -h), control: CGPoint(x: 0.55, y: -h * 0.55))
        path.closeSubpath()
        path.move(to: CGPoint(x: capStart, y: -h))
        path.addLine(to: CGPoint(x: capEnd - h, y: -h))
        path.addArc(center: CGPoint(x: capEnd - h, y: 0.0), radius: h, startAngle: -CGFloat.pi / 2.0, endAngle: CGFloat.pi / 2.0, clockwise: false)
        path.addLine(to: CGPoint(x: capStart, y: h))
        path.closeSubpath()
        var transform = pencilTransform(offset: offset)
        return path.copy(using: &transform) ?? path
    }

    /// The channel the pencil lies in: the pencil grown by `pencilGap` all round, one closed outline (so it can be an
    /// even-odd hole in a mask).
    static func pencilChannelPath(offset: CGPoint = .zero) -> CGPath {
        let h = pencilWidth / 2.0 + pencilGap
        let capCenter = 13.9 - pencilWidth / 2.0
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 1.6, y: -h))
        path.addLine(to: CGPoint(x: capCenter, y: -h))
        path.addArc(center: CGPoint(x: capCenter, y: 0.0), radius: h, startAngle: -CGFloat.pi / 2.0, endAngle: CGFloat.pi / 2.0, clockwise: false)
        path.addLine(to: CGPoint(x: 1.6, y: h))
        path.addQuadCurve(to: CGPoint(x: -1.25, y: 0.0), control: CGPoint(x: -0.55, y: h * 0.62))
        path.addQuadCurve(to: CGPoint(x: 1.6, y: -h), control: CGPoint(x: -0.55, y: -h * 0.62))
        path.closeSubpath()
        var transform = pencilTransform(offset: offset)
        return path.copy(using: &transform) ?? path
    }

    /// A knocked-out line of text as a capsule outline, `fraction` of the way written from its left end; `nil` for no
    /// line at all (a point, with the same path elements, so it animates into a line).
    static func linePath(_ line: (from: CGPoint, to: CGPoint), fraction: CGFloat? = 1.0) -> CGPath {
        guard let fraction else {
            let rect = CGRect(x: line.from.x - 0.001, y: line.from.y - 0.001, width: 0.002, height: 0.002)
            return CGPath(roundedRect: rect, cornerWidth: 0.0009, cornerHeight: 0.0009, transform: nil)
        }
        let r = textLine / 2.0
        let length = max(0.02, (line.to.x - line.from.x) * fraction)
        let rect = CGRect(x: line.from.x - r, y: line.from.y - r, width: length + r * 2.0, height: r * 2.0)
        return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    }

    /// The mark in one colour on a clear background, `side` points square.
    public static func image(side: CGFloat, color: UIColor, scale: CGFloat = 0.0) -> UIImage {
        return renderImage(side: side, scale: scale) { c in
            draw(in: c, side: side, color: color)
        }
    }

    /// Draws the mark at the context's origin, in a `side` square. Draws into a transparency layer, so the knock-outs
    /// clear only the mark.
    public static func draw(in c: CGContext, side: CGFloat, color: UIColor) {
        drawBubble(in: c, side: side, color: color, knocksOutSecondLine: true, knocksOutChannel: true)
        c.saveGState()
        c.scaleBy(x: side / grid, y: side / grid)
        c.setFillColor(color.cgColor)
        c.addPath(pencilPath())
        c.fillPath()
        c.restoreGState()
    }

    /// The bubble with its first line knocked out, and optionally the second line and the pencil's channel.
    static func drawBubble(in c: CGContext, side: CGFloat, color: UIColor, knocksOutSecondLine: Bool, knocksOutChannel: Bool) {
        c.saveGState()
        c.scaleBy(x: side / grid, y: side / grid)
        c.beginTransparencyLayer(auxiliaryInfo: nil)
        c.setFillColor(color.cgColor)
        c.setStrokeColor(color.cgColor)
        c.setLineWidth(outline)
        c.setLineJoin(.round)
        c.setLineCap(.round)
        c.addPath(bubblePath())
        c.drawPath(using: .fillStroke)
        c.setBlendMode(.clear)
        c.addPath(linePath(firstLine))
        if knocksOutSecondLine {
            c.addPath(linePath(secondLine))
        }
        c.fillPath()
        if knocksOutChannel {
            c.addPath(pencilChannelPath())
            c.fillPath()
        }
        c.endTransparencyLayer()
        c.restoreGState()
    }

    static func renderImage(side: CGFloat, scale: CGFloat, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        if scale > 0.0 {
            format.scale = scale
        }
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            draw(context.cgContext)
        }
    }
}

/// The mark as live layers, so it can arrive: the bubble pops up, the pencil flies in to the start of the second
/// line, then writes it, the line opening behind the tip and the channel moving with the pencil.
final class CommunityNotesIconView: UIView {
    /// Holds the bubble; its mask opens the second line.
    private let bubbleContainer = UIView()
    private let lineMask = CAShapeLayer()
    /// The bubble with its first line knocked out; its mask is the pencil's channel.
    private let bubbleView = UIImageView()
    private let channelMask = CAShapeLayer()
    private let pencilLayer = CAShapeLayer()
    private var appliedSide: CGFloat?
    private var appliedColor: UIColor?

    /// How far left of its place the pencil starts writing: the second line's length, so the line's end keeps the
    /// gap behind the tip all the way.
    private static let writeDistance: CGFloat = CommunityNotesIcon.secondLine.to.x - CommunityNotesIcon.secondLine.from.x

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.lineMask.fillRule = .evenOdd
        self.channelMask.fillRule = .evenOdd
        self.bubbleContainer.layer.mask = self.lineMask
        self.bubbleView.layer.mask = self.channelMask
        self.bubbleContainer.addSubview(self.bubbleView)
        self.addSubview(self.bubbleContainer)
        self.layer.addSublayer(self.pencilLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(side: CGFloat, color: UIColor) {
        if self.appliedSide == side && self.appliedColor == color {
            return
        }
        self.appliedSide = side
        self.appliedColor = color
        let bounds = CGRect(origin: .zero, size: CGSize(width: side, height: side))
        self.bubbleContainer.frame = bounds
        self.bubbleView.frame = bounds
        self.bubbleView.image = CommunityNotesIcon.renderImage(side: side, scale: 0.0) { c in
            CommunityNotesIcon.drawBubble(in: c, side: side, color: color, knocksOutSecondLine: false, knocksOutChannel: false)
        }
        self.lineMask.frame = bounds
        self.channelMask.frame = bounds
        self.pencilLayer.frame = bounds
        self.pencilLayer.fillColor = color.cgColor
        self.lineMask.path = self.lineMaskPath(fraction: 1.0)
        self.channelMask.path = self.channelMaskPath(offset: .zero)
        self.pencilLayer.path = self.scaled(CommunityNotesIcon.pencilPath())
    }

    private func scaled(_ path: CGPath) -> CGPath {
        let scale = (self.appliedSide ?? CommunityNotesIcon.grid) / CommunityNotesIcon.grid
        var transform = CGAffineTransform(scaleX: scale, y: scale)
        return path.copy(using: &transform) ?? path
    }

    /// Everything but the second line, `fraction` of it written.
    private func lineMaskPath(fraction: CGFloat?) -> CGPath {
        let path = CGMutablePath()
        path.addRect(CGRect(x: -12.0, y: -12.0, width: 48.0, height: 48.0))
        path.addPath(CommunityNotesIcon.linePath(CommunityNotesIcon.secondLine, fraction: fraction))
        return self.scaled(path)
    }

    /// Everything but the pencil's channel, the pencil `offset` grid units from its place.
    private func channelMaskPath(offset: CGPoint) -> CGPath {
        let path = CGMutablePath()
        path.addRect(CGRect(x: -12.0, y: -12.0, width: 48.0, height: 48.0))
        path.addPath(CommunityNotesIcon.pencilChannelPath(offset: offset))
        return self.scaled(path)
    }

    /// The arrival, starting after `delay` seconds.
    func animateIn(delay: Double) {
        guard let side = self.appliedSide else {
            return
        }
        let start = CACurrentMediaTime() + delay
        let unit = side / CommunityNotesIcon.grid

        func spring(_ keyPath: String, from: Any, to: Any, damping: CGFloat, stiffness: CGFloat, at: Double) -> CASpringAnimation {
            let animation = CASpringAnimation(keyPath: keyPath)
            animation.fromValue = from
            animation.toValue = to
            animation.mass = 1.0
            animation.damping = damping
            animation.stiffness = stiffness
            animation.duration = animation.settlingDuration
            animation.beginTime = at
            animation.fillMode = .backwards
            animation.isRemovedOnCompletion = true
            return animation
        }
        func basic(_ keyPath: String, from: Any, to: Any, duration: Double, at: Double, timing: CAMediaTimingFunctionName = .easeInEaseOut) -> CABasicAnimation {
            let animation = CABasicAnimation(keyPath: keyPath)
            animation.fromValue = from
            animation.toValue = to
            animation.duration = duration
            animation.beginTime = at
            animation.timingFunction = CAMediaTimingFunction(name: timing)
            animation.fillMode = .backwards
            animation.isRemovedOnCompletion = true
            return animation
        }

        // 1. The bubble pops up from its tail, overshooting a little.
        let tail = CGPoint(x: 8.0 / CommunityNotesIcon.grid, y: 21.0 / CommunityNotesIcon.grid)
        self.bubbleContainer.layer.anchorPoint = tail
        self.bubbleContainer.layer.position = CGPoint(x: tail.x * side, y: tail.y * side)
        self.bubbleContainer.layer.add(spring("transform.scale", from: 0.4, to: 1.0, damping: 13.0, stiffness: 260.0, at: start), forKey: "arrive")
        self.bubbleContainer.layer.add(basic("opacity", from: 0.0, to: 1.0, duration: 0.15, at: start), forKey: "fade")

        // 2. The pencil flies in from up and to the right, to the start of the second line, its channel with it.
        // Before the flight, pencil and channel wait clear of the bubble.
        let distance = CommunityNotesIconView.writeDistance
        let flyAt = start + 0.16
        let away = CGPoint(x: -distance + 10.0, y: -10.0)
        let writeStart = CGPoint(x: -distance, y: 0.0)
        func points(_ p: CGPoint) -> NSValue { NSValue(cgPoint: CGPoint(x: p.x * unit, y: p.y * unit)) }
        let flyDuration = 0.24
        let flyIn = basic("transform.translation", from: points(away), to: points(writeStart), duration: flyDuration, at: flyAt, timing: .easeOut)
        flyIn.fillMode = .both
        flyIn.isRemovedOnCompletion = false
        self.pencilLayer.add(flyIn, forKey: "fly")
        self.pencilLayer.add(basic("opacity", from: 0.0, to: 1.0, duration: 0.12, at: flyAt), forKey: "fade")
        let channelFly = basic("path", from: self.channelMaskPath(offset: away), to: self.channelMaskPath(offset: writeStart), duration: flyDuration, at: flyAt, timing: .easeOut)
        channelFly.fillMode = .both
        channelFly.isRemovedOnCompletion = false
        self.channelMask.add(channelFly, forKey: "fly")

        // 3. As it lands it writes the second line: the pencil and its channel slide right, the line opening behind
        // the tip. These take over from the flight's held end at `writeAt` (no backwards fill, or they would hide the
        // flight). Until then the line is not there at all.
        let writeAt = flyAt + flyDuration
        let writeDuration = 0.32
        let write = basic("transform.translation", from: points(writeStart), to: points(.zero), duration: writeDuration, at: writeAt)
        write.fillMode = .removed
        self.pencilLayer.add(write, forKey: "write")
        let channelWrite = basic("path", from: self.channelMaskPath(offset: writeStart), to: self.channelMaskPath(offset: .zero), duration: writeDuration, at: writeAt)
        channelWrite.fillMode = .removed
        self.channelMask.add(channelWrite, forKey: "write")
        let line = CAKeyframeAnimation(keyPath: "path")
        line.values = [self.lineMaskPath(fraction: nil), self.lineMaskPath(fraction: 0.0), self.lineMaskPath(fraction: 1.0)]
        line.keyTimes = [0.0, 0.02, 1.0]
        line.timingFunctions = [CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(name: .easeInEaseOut)]
        line.duration = writeDuration
        line.beginTime = writeAt
        line.fillMode = .backwards
        self.lineMask.add(line, forKey: "write")

        // The flight's held end goes once the writing has taken over.
        DispatchQueue.main.asyncAfter(deadline: .now() + delay + 0.16 + flyDuration + 0.1) { [weak self] in
            self?.pencilLayer.removeAnimation(forKey: "fly")
            self?.channelMask.removeAnimation(forKey: "fly")
        }
    }
}
