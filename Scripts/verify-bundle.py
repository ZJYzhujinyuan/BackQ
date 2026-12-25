"""Fail closed if the application contains development paths or contact details."""
import plistlib
import re
import sys
from pathlib import Path

contents = Path(sys.argv[1]) / "Contents"
info = plistlib.loads((contents / "Info.plist").read_bytes())
resources = contents / "Resources"
supported = {"en", "zh-Hans", "zh-Hant"}
if set(info["CFBundleLocalizations"]) != supported or {p.stem for p in resources.glob("*.lproj")} != supported:
    raise SystemExit("Unexpected language set")
if info["CFBundleIdentifier"] != "com.julian.backq" or not info.get("LSUIElement"):
    raise SystemExit("Wrong identifier or activation policy")
for path in contents.rglob("*"):
    if not path.is_file():
        continue
    data = path.read_bytes()
    if any(fragment.encode(enc) in data for enc in ("utf-8", "utf-16-be", "utf-16-le")
           for fragment in ("/Users/", "/Volumes/", "/private/var/", "/private/tmp/", "-----BEGIN PRIVATE KEY")):
        raise SystemExit("Development path or private material in " + str(path.relative_to(contents)))
    if re.search(rb"[\w.+-]{1,64}@(?![23]x\.(?:png|jpg|icns)\b)(?:[\w-]+\.)+[A-Za-z]{2,12}\b", data):
        raise SystemExit("Review possible email in " + str(path.relative_to(contents)))
