import UIKit

final class Joystick: UIView {
    private let thumb = UIButton(type: .custom)
    private var origin: CGPoint?
    private var offset = CGPoint.zero

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = UIColor(white: 0.15, alpha: 0.62)
        layer.borderWidth = 1
        layer.borderColor = UIColor.white.withAlphaComponent(0.23).cgColor
        var style: UIButton.Configuration
        if #available(iOS 26, *) { style = .prominentGlass() }
        else { style = .filled() }
        style.cornerStyle = .capsule
        style.baseBackgroundColor = UIColor(red: 0.49, green: 0.96, blue: 0.82, alpha: 1)
        thumb.configuration = style
        addSubview(thumb)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        let r = bounds.width / 2
        layer.cornerRadius = r
        let diameter = bounds.width * Input.thumbRatio
        thumb.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        thumb.center = CGPoint(x: r + offset.x, y: r + offset.y)
    }

    func track(_ point: CGPoint) -> Set<Int32> {
        let start = origin ?? Input.stickOrigin(touch: point, center: center, padRadius: bounds.midX)
        origin = start
        let sample = Input.stick(dx: point.x - start.x, dy: point.y - start.y, radius: bounds.width * 0.28)
        thumb.layer.removeAllAnimations()
        offset = sample.offset
        thumb.center = CGPoint(x: bounds.midX + offset.x, y: bounds.midY + offset.y)
        return sample.keys
    }

    func reset() {
        origin = nil
        offset = .zero
        UIView.animate(withDuration: 0.13, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.thumb.center = CGPoint(x: self.bounds.midX, y: self.bounds.midY)
        }
    }
}
