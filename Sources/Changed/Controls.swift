import UIKit
import Bridge

private final class RoundButton: UIButton {
    // Scale only the visible button so sliding between keys uses fixed hit areas.
    let face = UIButton(type: .custom)

    init() {
        super.init(frame: .zero)
        face.isUserInteractionEnabled = false
        face.isAccessibilityElement = false
        addSubview(face)
    }

    required init?(coder: NSCoder) { fatalError("Use init()") }

    override func layoutSubviews() {
        super.layoutSubviews()
        face.bounds = bounds
        face.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }

    override var isHighlighted: Bool {
        didSet {
            guard isHighlighted != oldValue else { return }
            let scale: CGFloat = isHighlighted ? 1.12 : 1
            UIView.animate(withDuration: 0.1, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.face.transform = CGAffineTransform(scaleX: scale, y: scale)
            }
        }
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        hypot(point.x - bounds.midX, point.y - bounds.midY) <= bounds.width / 2
    }
}

final class Controls: UIViewController {
    var game: URL?
    var running = false
    let status = UILabel()
    private var keys = [Int32: RoundButton]()
    private var held = Set<Int32>()
    private var touches = [UITouch: Set<Int32>]()
    private let stick = Joystick()
    private var pulse = StickPulse()
    private var tap = StickTap()
    private var stickTouch: UITouch?
    private var viewportSize = CGSize.zero
    private var runMode = RunMode()
    private let runButton = RoundButton()
    private lazy var press: UIImpactFeedbackGenerator = {
        if #available(iOS 17.5, *) { return UIImpactFeedbackGenerator(style: .light, view: view) }
        return UIImpactFeedbackGenerator(style: .light)
    }()
    private lazy var direction: UISelectionFeedbackGenerator = {
        if #available(iOS 17.5, *) { return UISelectionFeedbackGenerator(view: view) }
        return UISelectionFeedbackGenerator()
    }()
    private var lastTick: TimeInterval = 0
    private let mint = UIColor(red: 0.49, green: 0.96, blue: 0.82, alpha: 1)
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.isMultipleTouchEnabled = true
        view.isOpaque = false
        status.textColor = mint
        status.font = .monospacedSystemFont(ofSize: 18, weight: .bold)
        status.numberOfLines = 0
        status.textAlignment = .center
        view.addSubview(status)
        overrideUserInterfaceStyle = .dark
        stick.isHidden = true
        view.addSubview(stick)
        let names: [Int32: String] = [29:"Z",27:"X",44:"Space"]
        for (code, name) in names {
            let key = RoundButton()
            // Track touches on the parent so dragging across keys works.
            key.isUserInteractionEnabled = false
            var config = buttonStyle(pressed: false)
            if code == 44 {
                config.image = spaceIcon()
                key.accessibilityLabel = name
            } else {
                var title = AttributedString(name)
                title.font = UIFont.systemFont(ofSize: 23, weight: .bold)
                config.attributedTitle = title
            }
            key.face.configuration = config
            key.isHidden = true
            keys[code] = key
            view.addSubview(key)
        }
        runButton.isHidden = true
        runButton.addTarget(self, action: #selector(toggleRun), for: .touchUpInside)
        view.addSubview(runButton)
        displayRunMode()
        paint()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let b = view.bounds
        guard b.width > 0, b.height > 0 else { return }
        let safe = b.inset(by: view.safeAreaInsets)
        status.frame = safe.insetBy(dx: 30, dy: 20)
        let width = Input.padWidth(bounds: b, safe: safe)
        let inset = max(8, safe.minX * 0.6)
        let pad = CGRect(x: inset, y: safe.maxY - width - 12, width: width, height: width)
        stick.frame = pad
        // mkxp aspect-fits the original 544 x 416 image in the full display.
        if viewportSize != b.size {
            viewportSize = b.size
            mkxp_setHostViewportRegion(0, 0, 1, 1, b.height > b.width)
        }
        let right = b.maxX - max(8, (b.maxX - safe.maxX) * 0.6) - width/2
        let layout = ActionLayout(center: CGPoint(x: right, y: pad.midY), width: width)
        func place(_ button: UIButton?, _ rect: CGRect) {
            button?.bounds = CGRect(origin: .zero, size: rect.size)
            button?.center = CGPoint(x: rect.midX, y: rect.midY)
        }
        place(runButton, layout.run)
        place(keys[27], layout.cancel)
        place(keys[29], layout.confirm)
        place(keys[44], layout.space)
    }

    func poll() {
        viewportSize = .zero
        Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] timer in
            guard let self, mkxp_isEngineTerminated() == 0 else { timer.invalidate(); return }
            if mkxp_isGameReady() != 0 {
                timer.invalidate()
                self.running = true
                self.refreshDisplay()
                self.view.backgroundColor = .clear
                self.view.isOpaque = false
                self.status.isHidden = true
                self.runButton.isHidden = false
                self.stick.isHidden = false
                self.keys.values.forEach { $0.isHidden = false }
                self.view.setNeedsLayout()
            }
        }
    }

    private func spaceIcon() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 26, height: 12))
        return renderer.image { _ in
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 2, y: 2))
            path.addLine(to: CGPoint(x: 2, y: 10))
            path.addLine(to: CGPoint(x: 24, y: 10))
            path.addLine(to: CGPoint(x: 24, y: 2))
            path.lineWidth = 3
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.stroke()
        }.withRenderingMode(.alwaysTemplate)
    }

    private func buttonStyle(pressed: Bool) -> UIButton.Configuration {
        var config: UIButton.Configuration
        if #available(iOS 26.0, *) {
            config = pressed ? .prominentGlass() : .glass()
        } else {
            config = pressed ? .filled() : .tinted()
        }
        config.cornerStyle = .capsule
        config.contentInsets = .zero
        config.baseBackgroundColor = pressed ? UIColor(red: 0.15, green: 0.88, blue: 0.81, alpha: 1) : UIColor.darkGray.withAlphaComponent(0.55)
        config.baseForegroundColor = pressed ? .black : .white
        return config
    }

    private func displayRunMode() {
        var config = buttonStyle(pressed: runMode.enabled)
        let symbol = runMode.enabled ? "figure.run" : "figure.walk"
        config.image = UIImage(systemName: symbol, withConfiguration:
            UIImage.SymbolConfiguration(pointSize: 15, weight: .medium))
        UIView.performWithoutAnimation {
            runButton.face.configuration = config
            runButton.face.layoutIfNeeded()
        }
        runButton.accessibilityLabel = String(localized: "run")
        runButton.accessibilityTraits = runMode.enabled ? [.button, .selected] : .button
    }

    @objc private func toggleRun() {
        guard running else { return }
        runMode.toggle()
        displayRunMode()
        syncTouches()
        press.impactOccurred()
    }

    private func paint() {
        for (code, key) in keys {
            let down = held.contains(code)
            guard key.isHighlighted != down else { continue }
            key.isHighlighted = down
            var config = buttonStyle(pressed: down)
            config.attributedTitle = key.face.configuration?.attributedTitle
            config.image = key.face.configuration?.image
            key.face.configuration = config
        }
    }

    // SDL owns a separate UIWindow. Keep device-wide developer settings intact.
    func refreshDisplay(retries: Int = 10) {
        guard running, mkxp_isEngineTerminated() == 0 else { return }
        var drawableSize = CGSize.zero
        func visit(_ layer: CALayer) {
            if let metal = layer as? CAMetalLayer {
                drawableSize = metal.drawableSize
                metal.developerHUDProperties = ["mode": "disabled", "logging": "disabled"]
            }
            layer.sublayers?.forEach(visit)
        }
        if let pointer = mkxp_getGameWindow() {
            let gameWindow = Unmanaged<UIWindow>.fromOpaque(pointer).takeUnretainedValue()
            gameWindow.layoutIfNeeded()
            visit(gameWindow.layer)
            let size = gameWindow.bounds.size
            if size == view.bounds.size && size.width > size.height && size.height > 0,
               drawableSize.width > drawableSize.height && drawableSize.height > 0 {
                changedRefreshDrawable(Int32(size.width), Int32(size.height))
                return
            }
        }
        // UIKit can finish laying out the overlay before SDL's Metal view.
        guard retries > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.refreshDisplay(retries: retries - 1)
        }
    }

    private func pulseDirection(_ keys: Set<Int32>) {
        pulse.press(keys, at: ProcessInfo.processInfo.systemUptime)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.syncTouches()
        }
    }

    private func update(_ changed: Set<UITouch>, ended: Bool = false) {
        guard running else { return }
        for touch in changed {
            let previous = touches.removeValue(forKey: touch)
            if ended {
                if touch === stickTouch {
                    if let arrow = tap.finish(), touch.phase == .ended {
                        pulseDirection([arrow])
                    }
                    stickTouch = nil
                    stick.reset()
                }
                continue
            }
            let p = touch.location(in: view)
            let distance = hypot(p.x - stick.frame.midX, p.y - stick.frame.midY)
            if touch.phase == .began && stickTouch == nil && distance <= stick.bounds.midX + 10 {
                tap.begin(touch: p, center: stick.center, padRadius: stick.bounds.midX)
                stickTouch = touch
            }
            if touch === stickTouch {
                let next = stick.track(p)
                if previous != next && !next.isEmpty {
                    tap.cancel()
                    pulseDirection(next)
                }
                touches[touch] = next
                // Debounce sector boundaries without delaying movement.
                if touch.phase == .began || (previous != next && touch.timestamp - lastTick >= 0.065) {
                    direction.selectionChanged()
                    lastTick = touch.timestamp
                }
            } else if let key = keys.first(where: { _, button in
                button.point(inside: button.convert(p, from: view), with: nil)
            })?.key {
                if previous?.contains(key) != true { press.impactOccurred() }
                touches[touch] = [key]
            }
        }
        syncTouches()
    }

    private func syncTouches() {
        let pending = pulse.pending(at: ProcessInfo.processInfo.systemUptime)
        let pressed = touches.values.reduce(into: pending) { $0.formUnion($1) }
        setKeys(runMode.keys(for: pressed))
    }

    private func setKeys(_ next: Set<Int32>) {
        for k in held.subtracting(next) { mkxp_injectKeyEvent(k, 0) }
        for k in next.subtracting(held) { mkxp_injectKeyEvent(k, 1) }
        held = next
        paint()
    }
    func releaseKeys() {
        pulse = StickPulse()
        tap.cancel()
        touches.removeAll()
        stickTouch = nil
        stick.reset()
        setKeys([])
    }
    override func touchesBegan(_ t: Set<UITouch>, with event: UIEvent?) { update(t) }
    override func touchesMoved(_ t: Set<UITouch>, with event: UIEvent?) { update(t) }
    override func touchesEnded(_ t: Set<UITouch>, with event: UIEvent?) { update(t, ended: true) }
    override func touchesCancelled(_ t: Set<UITouch>, with event: UIEvent?) { update(t, ended: true) }

    func message(_ text: String) {
        releaseKeys()
        let dialog = UIAlertController(title: "Changed", message: text, preferredStyle: .alert)
        dialog.addAction(UIAlertAction(title: "OK", style: .default) { _ in mkxp_signalErrorDismissed() })
        if let top = presentedViewController { top.present(dialog, animated: true) }
        else { present(dialog, animated: true) }
    }

    func finish() {
        if mkxp_didEngineExitCleanly() != 0 { exit(EXIT_SUCCESS) }
        releaseKeys()
        running = false
        runButton.isHidden = true
        stick.isHidden = true
        keys.values.forEach { $0.isHidden = true }
        view.backgroundColor = .black
        status.isHidden = false
        status.text = String(localized: "error")
    }
}
