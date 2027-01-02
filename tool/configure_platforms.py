import json
import math
import os
import plistlib
import re
import struct
import zlib
import xml.etree.ElementTree as ET
from pathlib import Path


ANDROID_NS = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID_NS)

_BACKGROUND = (11, 15, 25)
_ACCENT = (0, 213, 232)


def _inside_polygon(x: float, y: float, points: list[tuple[float, float]]) -> bool:
    inside = False
    previous = points[-1]
    for current in points:
        x1, y1 = previous
        x2, y2 = current
        if (y1 > y) != (y2 > y):
            crossing_x = (x2 - x1) * (y - y1) / (y2 - y1) + x1
            if x < crossing_x:
                inside = not inside
        previous = current
    return inside


def _png_chunk(kind: bytes, data: bytes) -> bytes:
    checksum = zlib.crc32(kind + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", checksum)


def _logo_png(size: int) -> bytes:
    center = size / 2
    radius = size * 0.43
    hexagon = [
        (
            center + radius * math.cos((index * 60 - 30) * math.pi / 180),
            center + radius * math.sin((index * 60 - 30) * math.pi / 180),
        )
        for index in range(6)
    ]
    bar = [
        (size * 0.29, size * 0.34),
        (size * 0.71, size * 0.34),
        (size * 0.71, size * 0.46),
        (size * 0.56, size * 0.46),
        (size * 0.56, size * 0.70),
        (size * 0.44, size * 0.70),
        (size * 0.44, size * 0.46),
        (size * 0.29, size * 0.46),
    ]
    pixels = bytearray()
    for y in range(size):
        pixels.append(0)
        for x in range(size):
            if _inside_polygon(x + 0.5, y + 0.5, bar):
                pixels.extend(_BACKGROUND)
            elif _inside_polygon(x + 0.5, y + 0.5, hexagon):
                pixels.extend(_ACCENT)
            else:
                pixels.extend(_BACKGROUND)
    header = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", header)
        + _png_chunk(b"IDAT", zlib.compress(bytes(pixels), level=9))
        + _png_chunk(b"IEND", b"")
    )


def _write_launcher_icons() -> None:
    android_res = Path("android/app/src/main/res")
    density_sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for density, size in density_sizes.items():
        directory = android_res / density
        directory.mkdir(parents=True, exist_ok=True)
        icon = _logo_png(size)
        (directory / "ic_launcher.png").write_bytes(icon)
        (directory / "ic_launcher_round.png").write_bytes(icon)

    adaptive = android_res / "mipmap-anydpi-v26"
    adaptive.mkdir(parents=True, exist_ok=True)
    adaptive_icon = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
"""
    (adaptive / "ic_launcher.xml").write_text(adaptive_icon)
    (adaptive / "ic_launcher_round.xml").write_text(adaptive_icon)
    values = android_res / "values"
    values.mkdir(parents=True, exist_ok=True)
    (values / "ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources><color name="ic_launcher_background">#0B0F19</color></resources>\n'
    )
    foreground = android_res / "drawable" / "ic_launcher_foreground.xml"
    foreground.parent.mkdir(parents=True, exist_ok=True)
    foreground.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android" '
        'android:width="108dp" android:height="108dp" '
        'android:viewportWidth="108" android:viewportHeight="108">\n'
        '    <path android:fillColor="#00D5E8" '
        'android:pathData="M54,8 L94,31 L94,77 L54,100 L14,77 L14,31 Z"/>\n'
        '    <path android:fillColor="#0B0F19" '
        'android:pathData="M31,34 L77,34 L77,47 L60,47 L60,75 L48,75 L48,47 L31,47 Z"/>\n'
        '</vector>\n'
    )

    ios_set = Path("ios/Runner/Assets.xcassets/AppIcon.appiconset")
    ios_set.mkdir(parents=True, exist_ok=True)
    image_entries = []
    sizes = (
        ("iphone", "20x20", (2, 3)),
        ("iphone", "29x29", (2, 3)),
        ("iphone", "40x40", (2, 3)),
        ("iphone", "60x60", (2, 3)),
        ("ipad", "20x20", (1, 2)),
        ("ipad", "29x29", (1, 2)),
        ("ipad", "40x40", (1, 2)),
        ("ipad", "76x76", (1, 2)),
        ("ipad", "83.5x83.5", (2,)),
        ("ios-marketing", "1024x1024", (1,)),
    )
    for idiom, logical_size, scales in sizes:
        width, _height = (float(part) for part in logical_size.split("x"))
        for scale in scales:
            pixel_size = round(width * scale)
            filename = (
                "Icon-1024.png"
                if idiom == "ios-marketing"
                else f"Icon-{str(width).replace('.', '-')}-{scale}x.png"
            )
            (ios_set / filename).write_bytes(_logo_png(pixel_size))
            image_entries.append(
                {
                    "filename": filename,
                    "idiom": idiom,
                    "scale": f"{scale}x",
                    "size": logical_size,
                }
            )
    (ios_set / "Contents.json").write_text(
        json.dumps(
            {"images": image_entries, "info": {"author": "xcode", "version": 1}},
            indent=2,
        )
        + "\n"
    )


def configure_android() -> None:
    gradle_path = Path("android/app/build.gradle")
    if not gradle_path.exists():
        gradle_path = Path("android/app/build.gradle.kts")
    if gradle_path.exists():
        gradle = gradle_path.read_text()
        gradle = re.sub(
            r"(minSdk(?:Version)?\s*=?\s*)(?:flutter\.minSdkVersion|\d+)",
            r"\g<1>23",
            gradle,
        )
        gradle = re.sub(
            r"(compileSdk(?:Version)?\s*=?\s*)(?:flutter\.compileSdkVersion|\d+)",
            r"\g<1>34",
            gradle,
        )
        gradle_path.write_text(gradle)

    # Plugin packages such as webview_flutter_android ship Kotlin 1.9 metadata,
    # which the Flutter template's Kotlin 1.7 Gradle plugin cannot compile.
    for settings_name in ("android/settings.gradle", "android/settings.gradle.kts"):
        settings_path = Path(settings_name)
        if settings_path.exists():
            settings = settings_path.read_text()
            settings = re.sub(
                r'(org\.jetbrains\.kotlin\.android"\s+version\s+")([^"]+)(")',
                r"\g<1>1.9.24\g<3>",
                settings,
            )
            settings_path.write_text(settings)
    root_gradle = Path("android/build.gradle")
    if root_gradle.exists():
        root = root_gradle.read_text()
        root = re.sub(
            r"(ext\.kotlin_version\s*=\s*)['\"][^'\"]+['\"]",
            r"\g<1>'1.9.24'",
            root,
        )
        root_gradle.write_text(root)

    manifest_path = Path("android/app/src/main/AndroidManifest.xml")
    if not manifest_path.exists():
        return
    tree = ET.parse(manifest_path)
    root = tree.getroot()
    for permission in (
        "android.permission.RECORD_AUDIO",
        "android.permission.CAMERA",
        "android.permission.READ_MEDIA_IMAGES",
        "android.permission.READ_MEDIA_VIDEO",
        "android.permission.READ_EXTERNAL_STORAGE",
    ):
        if not any(
            node.get(f"{{{ANDROID_NS}}}name") == permission
            for node in root.findall("uses-permission")
        ):
            node = ET.Element("uses-permission")
            node.set(f"{{{ANDROID_NS}}}name", permission)
            root.insert(0, node)
    application = root.find("application")
    if application is None:
        raise SystemExit("AndroidManifest.xml has no application element.")
    application.set(f"{{{ANDROID_NS}}}label", "TRAVIS AI")
    application.set(f"{{{ANDROID_NS}}}icon", "@mipmap/ic_launcher")
    application.set(f"{{{ANDROID_NS}}}roundIcon", "@mipmap/ic_launcher_round")

    app_id = os.getenv("ADMOB_ANDROID_APP_ID", "").strip()
    if app_id:
        metadata_name = "com.google.android.gms.ads.APPLICATION_ID"
        metadata = next(
            (
                node
                for node in application.findall("meta-data")
                if node.get(f"{{{ANDROID_NS}}}name") == metadata_name
            ),
            None,
        )
        if metadata is None:
            metadata = ET.SubElement(application, "meta-data")
        metadata.set(f"{{{ANDROID_NS}}}name", metadata_name)
        metadata.set(f"{{{ANDROID_NS}}}value", app_id)
    tree.write(manifest_path, encoding="utf-8", xml_declaration=True)


def configure_ios() -> None:
    project_path = Path("ios/Runner.xcodeproj/project.pbxproj")
    if project_path.exists():
        project = project_path.read_text()
        project = re.sub(
            r"IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;",
            "IPHONEOS_DEPLOYMENT_TARGET = 13.0;",
            project,
        )
        project_path.write_text(project)
    podfile_path = Path("ios/Podfile")
    if podfile_path.exists():
        podfile = podfile_path.read_text()
        podfile = re.sub(
            r"^\s*#?\s*platform :ios,\s*['\"][0-9.]+['\"]",
            "platform :ios, '13.0'",
            podfile,
            count=1,
            flags=re.MULTILINE,
        )
        podfile_path.write_text(podfile)

    plist_path = Path("ios/Runner/Info.plist")
    if not plist_path.exists():
        return
    with plist_path.open("rb") as file:
        plist = plistlib.load(file)
    plist["CFBundleDisplayName"] = "TRAVIS AI"
    usage_descriptions = {
        "NSMicrophoneUsageDescription":
            "TRAVIS uses the microphone so you can dictate messages.",
        "NSSpeechRecognitionUsageDescription":
            "TRAVIS converts your speech to text for voice messages.",
        "NSPhotoLibraryUsageDescription":
            "TRAVIS needs photo access so you can attach images and videos.",
        "NSCameraUsageDescription":
            "TRAVIS needs the camera so you can capture photos and videos to attach.",
    }
    for key, description in usage_descriptions.items():
        plist.setdefault(key, description)
    app_id = os.getenv("ADMOB_IOS_APP_ID", "").strip()
    if app_id:
        plist["GADApplicationIdentifier"] = app_id
    with plist_path.open("wb") as file:
        plistlib.dump(plist, file)


_write_launcher_icons()
configure_android()
configure_ios()
