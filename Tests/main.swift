import Foundation
let fm = FileManager.default
let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? fm.removeItem(at: dir) }
let source = dir.appendingPathComponent("Game")
let docs = dir.appendingPathComponent("Documents")
try fm.createDirectory(at: source, withIntermediateDirectories: true)
let slot = "Save1.rvdata"
let seed = Data("test save".utf8)
for name in ["Game.ini", "Game.rgss2a", "Audio", "Fonts"] {
    try Data().write(to: source.appendingPathComponent(name))
}
try seed.write(to: source.appendingPathComponent(slot))
func install() throws -> URL {
    try Storage.prepare(source: source, documents: docs).appendingPathComponent(slot)
}
let save = try install()
precondition(!fm.fileExists(atPath: save.path))
print("Fresh installation ignores bundled saves")
let updated = Data("updated".utf8)
try updated.write(to: save)
let second = try Data(contentsOf: install())
precondition(second == updated)
try fm.removeItem(at: save)
let deleted = try install()
precondition(!fm.fileExists(atPath: deleted.path))
try fm.removeItem(at: save.deletingLastPathComponent().appendingPathComponent(".installed"))
try updated.write(to: save)
let recovered = try Data(contentsOf: install())
precondition(recovered == updated)
print("Save persistence, deletion and recovery tests passed")

for x in -1...1 {
    for y in -1...1 {
        var want = Set<Int32>()
        if x != 0 { want.insert(x < 0 ? 80 : 79) }
        if y != 0 { want.insert(y < 0 ? 82 : 81) }
        precondition(Input.stick(dx: CGFloat(x), dy: CGFloat(y), radius: 1).keys == want)
    }
}
precondition(Input.stick(dx: 0.1, dy: -0.1, radius: 1).keys.isEmpty)
print("Joystick tests passed")
for radius: CGFloat in [37, 45, 54] {
    let tilt: CGFloat = 4
    precondition(Input.stick(dx: 0, dy: -tilt, radius: radius).keys == [82])
    precondition(Input.stick(dx: 0, dy: tilt - 0.1, radius: radius).keys.isEmpty)
    precondition(Input.stick(dx: 0, dy: tilt, radius: radius).keys == [81])
    precondition(Input.stick(dx: -tilt, dy: 0, radius: radius).keys == [80])
    precondition(Input.stick(dx: tilt, dy: 0, radius: radius).keys == [79])
}
let center = CGPoint(x: 100, y: 120)
let grab = CGPoint(x: 115, y: 140)
let origin = Input.stickOrigin(touch: grab, center: center, padRadius: 40)
precondition(origin == grab)
precondition(Input.stick(dx: grab.x - origin.x, dy: grab.y - 4 - origin.y, radius: 45).keys == [82])
let ring = CGPoint(x: 100, y: 160)
precondition(Input.stickOrigin(touch: ring, center: center, padRadius: 40) == center)
print("Short joystick tilts, off-center drags, ring taps and neutral zone passed")
var tap = StickTap()
for (dx, dy, arrow) in [(0, -50, 82), (0, 50, 81), (-50, 0, 80), (50, 0, 79), (40, -45, 82)] {
    let point = CGPoint(x: center.x + CGFloat(dx), y: center.y + CGFloat(dy))
    precondition(Input.stickOrigin(touch: point, center: center, padRadius: 75) == point)
    tap.begin(touch: point, center: center, padRadius: 75)
    precondition(tap.finish() == Int32(arrow))
    precondition(tap.finish() == nil)
}
tap.begin(touch: grab, center: center, padRadius: 75)
precondition(tap.finish() == nil)
tap.begin(touch: ring, center: center, padRadius: 75)
tap.cancel()
precondition(tap.finish() == nil)
print("Single arrow taps for password digits, neutral thumb and cancelled taps passed")
var pulse = StickPulse()
pulse.press([82], at: 1)
precondition(pulse.pending(at: 1.03) == [82])
pulse.press([81], at: 1.04)
precondition(pulse.pending(at: 1.06) == [81])
precondition(pulse.pending(at: 1.10).isEmpty)
print("Quick flick duration, reversal and release passed")
let display = CGRect(x: 0, y: 0, width: 896, height: 414)
let safe = CGRect(x: 48, y: 0, width: 800, height: 393)
let padWidth = Input.padWidth(bounds: display, safe: safe)
precondition(padWidth >= 132 && padWidth + 48 * 0.6 <= (896 - 414 * 544.0 / 416) / 2)
print("Full-height layout fits the iPhone's side margins")
// Off-center swipes from the iPhone 11 menu trace.
for (start, delta, key) in [
    (CGPoint(x: 41.5, y: -28), CGPoint(x: 4.5, y: -11.5), Int32(82)),
    (CGPoint(x: 36.5, y: -16), CGPoint(x: 3.5, y: -7.5), Int32(82)),
    (CGPoint(x: 43.5, y: 44), CGPoint(x: -1, y: 12), Int32(81))
] {
    let anchor = Input.stickOrigin(touch: start, center: .zero, padRadius: padWidth / 2)
    precondition(anchor == start)
    let keys = Input.stick(dx: start.x + delta.x - anchor.x, dy: start.y + delta.y - anchor.y,
                           radius: padWidth * 0.28).keys
    precondition(keys == [key])
}
print("Vertical menu swipes avoid simultaneous horizontal input")
let drag = Input.stick(dx: -300, dy: 400, radius: 50)
precondition(drag.offset == CGPoint(x: -30, y: 40) && drag.keys == [80,81])
precondition(Input.stick(dx: 0, dy: 0, radius: 50).offset == .zero)
let testGame = dir.appendingPathComponent("langGame")
try fm.createDirectory(at: testGame.appendingPathComponent("Audio"), withIntermediateDirectories: true)
let langFile = testGame.appendingPathComponent("Audio/lang.txt")
for (tag, id) in [("zh-CN",1),("zh-TW",2),("en-US",3),("ja-JP",4),("ko",5),("pt-BR",6),("ru-RU",7),("es-MX",8),("th",9),("fr-CA",10),("pl",11)] {
    try Language.sync(game: testGame, preferences: [tag])
    let actual = try Data(contentsOf: langFile)
    precondition(actual == Data(String(id).utf8))
}
try Data("7".utf8).write(to: langFile)
try Language.sync(game: testGame, preferences: ["pl-PL"])
let manual = try Data(contentsOf: langFile)
precondition(manual == Data("7".utf8))
precondition(Language.select(["de-DE", "zh-Hant-HK"]) == "zh-Hant")
precondition(Language.select(["de-DE"]) == "en")
print("Stick travel, all 11 languages, manual selection and fallback passed")
let f13: Int32 = 104
var mode = RunMode()
precondition(!mode.enabled && mode.keys(for: [80]) == [80])
mode.toggle()
precondition(mode.enabled && mode.keys(for: []) == [])
precondition(mode.keys(for: [29, 27]) == [29, 27])
for direction: Int32 in 79...82 {
    precondition(mode.keys(for: [direction]) == [direction, f13])
}
precondition(mode.keys(for: [80, 82, 29]) == [80, 82, 29, f13])
precondition(mode.keys(for: []) == [] && mode.enabled)
precondition(mode.keys(for: [79]) == [79, f13])
mode.toggle()
precondition(mode.keys(for: [79]) == [79] && !mode.enabled)
print("Run toggle uses F13 without Shift for every arrow and action combination")
for width in stride(from: CGFloat(132), through: 192, by: 1) {
    let layout = ActionLayout(center: CGPoint(x: 125, y: 180), width: width)
    let radius = layout.cancel.midX - 125
    precondition(radius > 0 && layout.space.midX == 125 - radius)
    precondition(layout.run.midY == 180 - radius && layout.confirm.midY == 180 + radius)
    precondition(layout.run.midX == 125 && layout.confirm.midX == 125)
    precondition(layout.space.midY == 180 && layout.cancel.midY == 180)
    let buttons = [layout.run, layout.cancel, layout.confirm, layout.space]
    for (i, button) in buttons.enumerated() {
        precondition(button.size == layout.run.size && button.width == button.height)
        precondition(button.width >= 44 && radius + button.width/2 <= width/2)
        for other in buttons.dropFirst(i+1) {
            precondition(hypot(button.midX - other.midX, button.midY - other.midY) >= button.width + 7)
        }
    }
}
print("Action layout alignment, size and spacing passed")
