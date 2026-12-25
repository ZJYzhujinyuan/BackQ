"""Write and verify Finder geometry on the mounted image. No Finder automation."""
from pathlib import Path
import sys
from ds_store import DSStore
from mac_alias import Alias

root = Path(sys.argv[1]).resolve()
volume = sys.argv[2]
background = root / ".background" / "install.tiff"
positions = {"BackQ.app": (156, 205), "应用程序": (504, 205)}
store = str(root / ".DS_Store")
if "--verify" not in sys.argv:
    alias = Alias.for_file(str(background))
    # Never include the temporary mount directory in a distributed alias.
    alias.volume.posix_path = "/Volumes/" + volume
    with DSStore.open(store, "w+") as ds:
        ds["."]["vSrn"] = ("long", 1)
        ds["."]["icvl"] = ("type", b"icnv")
        ds["."]["bwsp"] = {
            "ShowStatusBar": False, "ShowTabView": False, "ShowToolbar": False,
            "ShowPathbar": False, "ShowSidebar": False, "ContainerShowSidebar": False,
            "SidebarWidth": 0, "WindowBounds": "{{180, 160}, {660, 396}}",
        }
        ds["."]["icvp"] = {
            "viewOptionsVersion": 1, "backgroundType": 2, "backgroundImageAlias": alias.to_bytes(),
            "arrangeBy": "none", "gridOffsetX": 0.0, "gridOffsetY": 0.0, "gridSpacing": 100.0,
            "labelOnBottom": True, "scrollPositionX": 0.0, "scrollPositionY": 0.0,
            "showIconPreview": True, "showItemInfo": False, "iconSize": 96.0, "textSize": 13.0,
        }
        for name, point in positions.items():
            ds[name]["Iloc"] = point

with DSStore.open(store, "r") as ds:
    for name, point in positions.items():
        if ds[name]["Iloc"] != point:
            raise SystemExit("Invalid Finder icon positions")
    data = ds["."]["icvp"]["backgroundImageAlias"]
    if Alias.from_bytes(data).target.posix_path != "/.background/install.tiff" or not background.is_file():
        raise SystemExit("Missing installer background")
    if (root / "应用程序").resolve() != Path("/Applications") or not (root / "应用程序").is_symlink():
        raise SystemExit("Invalid Applications link")
    if b"/Users/" in data or b"/private/" in data:
        raise SystemExit("Machine-specific path in installer")
