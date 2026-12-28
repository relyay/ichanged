import Foundation

enum Input {
    // Movement remains digital in RGSS2, but the thumb follows the finger
    // continuously and stops at the rim even if the finger goes farther.
    static func stick(dx: CGFloat, dy: CGFloat, radius: CGFloat) -> (offset: CGPoint, keys: Set<Int32>) {
        let distance = hypot(dx, dy)
        guard radius > 0, distance > 0 else { return (.zero, []) }
        let scale = min(1, radius / distance)
        let offset = CGPoint(x: dx * scale, y: dy * scale)
        guard distance >= min(4, radius * 0.16) else { return (offset, []) }
        // A stray horizontal key can consume the menu's vertical repeat.
        // Require deliberate diagonals while preserving all eight directions.
        let horizontal: Int32 = dx < 0 ? 80 : 79
        let vertical: Int32 = dy < 0 ? 82 : 81
        if abs(dx) * 3 < abs(dy) * 2 { return (offset, [vertical]) }
        if abs(dy) * 3 < abs(dx) * 2 { return (offset, [horizontal]) }
        return (offset, [horizontal, vertical])
    }

    // Start drags anywhere inside the pad. Reserve the rim for instant taps.
    static func stickOrigin(touch: CGPoint, center: CGPoint, padRadius: CGFloat) -> CGPoint {
        hypot(touch.x - center.x, touch.y - center.y) < padRadius * 0.9 ? touch : center
    }

    static func padWidth(bounds: CGRect, safe: CGRect) -> CGFloat {
        let margin = max(safe.minX, bounds.maxX - safe.maxX)
        let gutter = (bounds.width - bounds.height * 544 / 416) / 2
        let available = gutter - max(8, margin * 0.6) - 5
        return min(192, safe.height * 0.53, max(132, available))
    }
}

// Let a quick flick survive a frame boundary without delaying a direction change.
struct StickPulse {
    private var keys = Set<Int32>()
    private var deadline: TimeInterval = 0

    mutating func press(_ next: Set<Int32>, at time: TimeInterval) {
        keys = next
        deadline = time + 0.05
    }

    func pending(at time: TimeInterval) -> Set<Int32> {
        time < deadline ? keys : []
    }
}

// Keep the player's choice across pauses, but only inject Shift while moving.
// This leaves the RGSS action key released in dialogs and when stationary.
struct RunMode {
    private(set) var enabled = false

    mutating func toggle() { enabled.toggle() }

    func keys(for pressed: Set<Int32>) -> Set<Int32> {
        guard enabled, pressed.contains(where: { (79...82).contains($0) }) else { return pressed }
        return pressed.union([225])
    }
}

struct ActionLayout {
    let run, cancel, confirm, space: CGRect

    init(center: CGPoint, width: CGFloat) {
        let diameter = (width * 0.38).rounded(.down)
        let offset = (width - diameter) / 2
        func rect(_ dx: CGFloat, _ dy: CGFloat) -> CGRect {
            CGRect(x: center.x + dx - diameter/2, y: center.y + dy - diameter/2,
                   width: diameter, height: diameter)
        }
        run = rect(0, -offset)
        space = rect(-offset, 0)
        cancel = rect(offset, 0)
        confirm = rect(0, offset)
    }
}
