// swift-tools-version: 6.0
import PackageDescription
import Foundation

let vendor = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path + "/Vendor"
let lib = vendor + "/iphoneos/lib"
let frameworks = "Foundation UIKit CoreFoundation CoreGraphics CoreVideo CoreAudio AudioToolbox AVFoundation Metal QuartzCore GameController CoreMotion IOSurface CoreBluetooth CoreHaptics".split(separator: " ")
let libraries = "SDL2 SDL2_image SDL2_sound SDL2_ttf freetype pixman-1 ogg vorbis vorbisfile theora theoradec physfs uchardet openal fluidsynth ssl crypto z bz2 iconv ANGLE_static EGL_static GLESv2_static c++".split(separator: " ")
let platform = ["-platform_version", "ios", "17.0", "27.3"].flatMap { ["-Xlinker", $0] }
let flags = ["-L"+lib, "-L"+vendor+"/ANGLE/iphoneos/lib", "-Xlinker", "-force_load", "-Xlinker", lib+"/libmkxpz-core.a"] + ["18","19","31"].map { lib+"/mkxp"+$0+"-merged.o" }
let package = Package(name: "Changed", platforms: [.iOS(.v17)],
    products: [.library(name: "Changed", targets: ["Changed"])],
    targets: [.target(name: "Bridge"), .target(name: "Changed", dependencies: ["Bridge"],
        linkerSettings: [.unsafeFlags(flags + platform)] + frameworks.map { .linkedFramework(String($0)) } + libraries.map { .linkedLibrary(String($0)) })],
    swiftLanguageModes: [.v5])
