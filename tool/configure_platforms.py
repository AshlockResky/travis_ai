import os
import plistlib
import re
import xml.etree.ElementTree as ET
from pathlib import Path


ANDROID_NS = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID_NS)


def configure_android() -> None:
    manifest_path = Path("android/app/src/main/AndroidManifest.xml")
    if not manifest_path.exists():
        return
    tree = ET.parse(manifest_path)
    root = tree.getroot()
    application = root.find("application")
    if application is None:
        raise SystemExit("AndroidManifest.xml has no application element.")
    application.set(f"{{{ANDROID_NS}}}label", "TRAVIS AI")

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
    app_id = os.getenv("ADMOB_IOS_APP_ID", "").strip()
    if app_id:
        plist["GADApplicationIdentifier"] = app_id
    with plist_path.open("wb") as file:
        plistlib.dump(plist, file)


configure_android()
configure_ios()
