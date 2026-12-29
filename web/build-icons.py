"""Stage the approved PentaStellar PWA exports and derive only the touch icon."""
from pathlib import Path
from shutil import copyfile
from PIL import Image

root = Path("dist")
brand = Path(__file__).resolve().parent / "brand"
for size, filename in ((32, "icon-32.png"), (192, "icon-192.png"),
                       (512, "icon-512.png"), (1024, "icon.png")):
    source = brand / f"app-icon-dark-{size}.png"
    with Image.open(source) as icon:
        if icon.size != (size, size) or icon.format != "PNG":
            raise ValueError(f"Invalid approved brand icon: {source.name}")
    copyfile(source, root / filename)
with Image.open(root / "icon.png") as original:
    original.resize((180, 180), Image.Resampling.LANCZOS).save(
        root / "icon-180.png", "PNG", optimize=True
    )
copyfile(brand / "Montserrat-OFL.txt", root / "brand-license.txt")
