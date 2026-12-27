#!/usr/bin/env python3
"""Prüft ein vorhandenes iPhone-Archiv von Album ohne Netzwerkzugriff."""

import argparse
import plistlib
from pathlib import Path
import subprocess


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def read_plist(path):
    require(path.is_file(), f"Datei fehlt: {path}")
    return plistlib.loads(path.read_bytes())


def symbols(path):
    lines = subprocess.check_output(["xcrun", "dwarfdump", "--uuid", path], text=True)
    return {line.split()[2]: line.split()[1] for line in lines.splitlines() if line.startswith("UUID:")}


def check_product(archive, product, bundle_id, unsigned):
    info = read_plist(product / "Info.plist")
    require(info.get("CFBundleIdentifier") == bundle_id, f"Falsche Bundle-ID in {product.name}")
    require(info.get("UIDeviceFamily") == [1] and info.get("CFBundleSupportedPlatforms") == ["iPhoneOS"],
            f"Unerwartetes Geräteziel in {product.name}")
    exe = info["CFBundleExecutable"]
    debug = archive / "dSYMs" / (product.name + ".dSYM") / "Contents/Resources/DWARF" / exe
    ids = symbols(product / exe)
    require("(arm64)" in ids and ids == symbols(debug), f"Fehlendes oder unpassendes dSYM für {exe}")
    if not unsigned:
        subprocess.run(["codesign", "--verify", "--strict", product], check=True)
        rights = subprocess.check_output(["codesign", "-d", "--entitlements", ":-", product],
                                         stderr=subprocess.DEVNULL)
        groups = plistlib.loads(rights).get("com.apple.security.application-groups", [])
        require("group.de.privatealbum.prague" in groups, f"App Group fehlt in {exe}")
    print(product.name, info["CFBundleShortVersionString"], info["CFBundleVersion"], ids["(arm64)"])
    return info


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--unsigned", action="store_true", help="Signatur und App Group auslassen")
    args = parser.parse_args()
    app = args.archive / "Products/Applications/Album.app"
    share = app / "PlugIns/AlbumShare.appex"
    info = check_product(args.archive, app, "de.privatealbum.prague", args.unsigned)
    ext = check_product(args.archive, share, "de.privatealbum.prague.share", args.unsigned)
    for key in ["CFBundleShortVersionString", "CFBundleVersion", "MinimumOSVersion"]:
        require(ext[key] == info[key], f"{key} stimmt zwischen App und Erweiterung nicht überein")
    require(info.get("ITSAppUsesNonExemptEncryption") is False,
            "ITSAppUsesNonExemptEncryption muss in Album Info.plist auf false stehen")
    require(ext.get("CFBundleDevelopmentRegion") == "de",
            "CFBundleDevelopmentRegion in AlbumShare muss 'de' sein")
    require("de" in ext.get("CFBundleLocalizations", []),
            "CFBundleLocalizations in AlbumShare muss 'de' enthalten")
    require(ext["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.share-services",
            "Teilen-Erweiterung falsch registriert")
    for name in ["Assets.car", "tram-bell.riv", "PrivacyInfo.xcprivacy", *info["UIAppFonts"]]:
        require((app / name).is_file() and (app / name).stat().st_size, f"Ressource fehlt: {name}")
    require((share / "PrivacyInfo.xcprivacy").is_file() and (share / "PrivacyInfo.xcprivacy").stat().st_size,
            "Datenschutzmanifest in AlbumShare fehlt")
    for key in ["NSCameraUsageDescription", "NSLocationWhenInUseUsageDescription", "NSPhotoLibraryAddUsageDescription"]:
        require(info.get(key, "").strip(), f"Nutzungstext fehlt: {key}")
    if not args.unsigned:
        require(info.get("AlbumWebURL", "").startswith("https://"),
                "ALBUM_WEB_URL ist leer. Ohne sie fehlen in der App die Links zu Datenschutz und Hilfe (Richtlinie 5.1.1)")
    app_privacy = read_plist(app / "PrivacyInfo.xcprivacy")
    require(app_privacy.get("NSPrivacyCollectedDataTypes"), "Das Datenschutzmanifest nennt keine erhobenen Daten")
    accessed = {
        entry.get("NSPrivacyAccessedAPIType"): set(entry.get("NSPrivacyAccessedAPITypeReasons", []))
        for entry in app_privacy.get("NSPrivacyAccessedAPITypes", [])
    }
    require("E174.1" in accessed.get("NSPrivacyAccessedAPICategoryDiskSpace", set()),
            "NSPrivacyAccessedAPICategoryDiskSpace mit Grund E174.1 fehlt in Album/PrivacyInfo.xcprivacy")
    require("CA92.1" in accessed.get("NSPrivacyAccessedAPICategoryUserDefaults", set()),
            "NSPrivacyAccessedAPICategoryUserDefaults mit Grund CA92.1 fehlt in Album/PrivacyInfo.xcprivacy")
    icon_path = Path(__file__).resolve().parent.parent / "Album/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
    require(icon_path.is_file(), f"Quell-AppIcon fehlt: {icon_path}")
    sips_out = subprocess.check_output(
        ["sips", "-g", "hasAlpha", "-g", "pixelWidth", "-g", "pixelHeight", str(icon_path)],
        text=True,
    )
    icon_meta = {
        k.strip(): v.strip()
        for line in sips_out.splitlines()
        if ":" in line and line.startswith("  ")
        for k, v in [line.split(":", 1)]
    }
    require(icon_meta.get("hasAlpha") == "no", "AppIcon.png darf keinen Alphakanal enthalten (ITMS-90717)")
    require(icon_meta.get("pixelWidth") == "1024" and icon_meta.get("pixelHeight") == "1024",
            f"AppIcon.png muss 1024x1024 sein, ist {icon_meta.get('pixelWidth')}x{icon_meta.get('pixelHeight')}")
    manifests = list(app.rglob("PrivacyInfo.xcprivacy"))
    for manifest in manifests:
        read_plist(manifest)
    print(f"iOS {info['MinimumOSVersion']}, {len(manifests)} lesbare Datenschutzmanifeste, AppIcon 1024x1024 ohne Alpha")
    print("Signatur und App Group ungeprüft" if args.unsigned else "Signaturen und App Group geprüft")


if __name__ == "__main__":
    main()
