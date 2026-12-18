#!/usr/bin/env python3
"""Create the personal macOS feed; Sparkle signs it after generation."""
import argparse
import base64
from datetime import datetime, timezone
from email.utils import format_datetime
from pathlib import Path
from urllib.parse import quote
import xml.etree.ElementTree as ET

SPARKLE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
RELEASES = "https://github.com/perhorst1234/m3u-tv/releases/download"
BUNDLE_ID = "io.github.perhorst1234.m3utv"
ET.register_namespace("sparkle", SPARKLE)


def create_appcast(archive, signature, version, build):
    if not build.isdecimal() or int(build) <= 78:
        raise ValueError("Build number must increase beyond 78")
    if len(base64.b64decode(signature, validate=True)) != 64:
        raise ValueError("Invalid update signature")
    rss = ET.Element("rss", version="2.0")
    channel = ET.SubElement(rss, "channel")
    ET.SubElement(channel, "title").text = "M3U TV Persoonlijk voor Mac"
    ET.SubElement(channel, f"{{{SPARKLE}}}bundleIdentifier").text = BUNDLE_ID
    item = ET.SubElement(channel, "item")
    ET.SubElement(item, "title").text = f"M3U TV Persoonlijk {version}+{build}"
    ET.SubElement(item, f"{{{SPARKLE}}}version").text = build
    ET.SubElement(item, f"{{{SPARKLE}}}shortVersionString").text = f"{version}+{build}"
    ET.SubElement(item, f"{{{SPARKLE}}}minimumSystemVersion").text = "12.0"
    ET.SubElement(item, "pubDate").text = format_datetime(datetime.now(timezone.utc), usegmt=True)
    ET.SubElement(item, "description").text = (
        "Persoonlijke Mac-update met surroundgeluid, Dolby Digital/DTS-doorgifte "
        "en automatische updates vanuit de app."
    )
    ET.SubElement(item, "enclosure", {
        "url": f"{RELEASES}/personal-macos-{build}/{quote(archive.name, safe='')}",
        f"{{{SPARKLE}}}edSignature": signature,
        "length": str(archive.stat().st_size),
        "type": "application/octet-stream",
    })
    ET.indent(rss)
    return ET.tostring(rss, encoding="utf-8", xml_declaration=True) + b"\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("signature", type=Path)
    parser.add_argument("version")
    parser.add_argument("build")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.write_bytes(create_appcast(
        args.archive, args.signature.read_text().strip(), args.version, args.build,
    ))
