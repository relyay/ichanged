"""Package an xtool device build with a private copy of the user's game."""
from pathlib import Path
import json
import plistlib
import struct
import zipfile
import zlib

def icon(n):
    # Pixel-art test tube, drawn on a 32 by 32 grid.
    def pixel(x, y):
        x, y = x * 32 // n, y * 32 // n
        u, v = x + y - 31, y - x
        if abs(u) <= 8 and -15 <= v <= -13:
            return bytes.fromhex("e5fff7")
        if abs(u) <= 6 and v >= -12 and u*u + max(0, v-10)**2 <= 36:
            if abs(u) >= 5 or u*u + max(0, v-10)**2 > 18:
                return bytes.fromhex("e5fff7")
            if v >= -u - 2:
                return bytes.fromhex("6af5cf" if u < 2 else "25bba4")
        return bytes((12 + y//3, 19 + y//2, 32 + y//2))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag+data))
    rows = b"".join(b"\0" + b"".join(pixel(x,y) for x in range(n)) for y in range(n))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB",n,n,8,2,0,0,0))
            + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))

app = Path("xtool/Changed.app")
game = Path("GameData/Changed")
vendor = Path("Vendor")
info = plistlib.loads((app / "Info.plist").read_bytes())
landscape = ["UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
# Keep the release version fixed through MVP development. Increment only the build.
info.update(CFBundleVersion="1", CFBundleShortVersionString="0.1.0",
            LSSupportsGameMode=True, GCSupportsGameMode=True, MetalHUDEnabled=False,
            LSApplicationCategoryType="public.app-category.games",
            UISupportedInterfaceOrientations=landscape, UIRequiresFullScreen=True,
            UIFileSharingEnabled=True, LSSupportsOpeningDocumentsInPlace=True,
            UIApplicationSceneManifest={"UIApplicationSupportsMultipleScenes": False,
                "UISceneConfigurations": {"UIWindowSceneSessionRoleApplication": [
                    {"UISceneConfigurationName": "Game", "UISceneDelegateClassName": "Changed.GameScene"}]}},
            UIStatusBarHidden=True)
info["UISupportedInterfaceOrientations~ipad"] = landscape
for suffix, names in [("", ["Icon60"]), ("~ipad", ["Icon76", "Icon83.5"])]:
    info["CFBundleIcons"+suffix] = {"CFBundlePrimaryIcon": {"CFBundleIconFiles": names}}
prefix = "Payload/Changed.app/"
inputs = {}
def add(path, target):
    if path.is_dir():
        for f in path.rglob("*"):
            if f.is_file():
                inputs[target + "/" + f.relative_to(path).as_posix()] = f
    else:
        inputs[target] = path

add(app/"Changed", "Changed")
add(Path("Resources/ChangedVX.rb"), "ChangedVX.rb")
add(vendor/"assets", "Assets.bundle")
add(vendor/"iphoneos/ruby-stdlib", "Ruby")
for name in ("Game.ini", "Game.rgss2a", "Fonts", "Audio"):
    add(game / name, "Game/" + name)
licenses = json.loads((vendor/"licenses.json").read_text())
locales = json.loads(Path("Resources/Localizations.json").read_text())
keys = locales.pop("keys")
info["CFBundleLocalizations"] = list(locales)
output = Path("Changed.ipa")
stage = output.with_suffix(".ipa.part")
with zipfile.ZipFile(stage, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as ipa:
    for tag, values in locales.items():
        strings = dict(zip(keys, values, strict=True))
        ipa.writestr(prefix+tag+".lproj/Localizable.strings", plistlib.dumps(strings, fmt=plistlib.FMT_BINARY))
    ipa.writestr(prefix+"Info.plist", plistlib.dumps(info))
    notices = [dict(Type="PSGroupSpecifier", Title=item["name"], FooterText=item["text"]) for item in licenses]
    ipa.writestr(prefix+"Settings.bundle/Root.plist", plistlib.dumps(dict(PreferenceSpecifiers=notices)))
    ipa.writestr(prefix+"Licenses.txt", "\n\n".join(item["name"]+"\n"+item["text"] for item in licenses))
    for name, size in [("60@2x",120),("60@3x",180),("76@2x~ipad",152),("83.5@2x~ipad",167)]:
        ipa.writestr(prefix+"Icon"+name+".png", icon(size))
    for name, file in inputs.items():
        entry = zipfile.ZipInfo.from_file(file, prefix+name)
        entry.external_attr = (0o100755 if name=="Changed" else 0o100644) << 16
        ipa.writestr(entry, file.read_bytes(), compress_type=zipfile.ZIP_DEFLATED)
with zipfile.ZipFile(stage) as ipa:
    assert ipa.testzip() is None
    assert ipa.read(prefix+"Changed")[:8] == bytes.fromhex("cffaedfe0c000001")
    for name, file in inputs.items():
        assert ipa.getinfo(prefix+name).CRC == zlib.crc32(file.read_bytes()), name
stage.replace(output)
print(f"{output} verified, {len(inputs)} input files, {output.stat().st_size:,} bytes")
