"""Create Mac and visionOS icons from Puzzall's existing planet/ring artwork.

The Mac bitmap is sized for the Dock. The Vision icon uses two separate layers,
with a circular safe area and an opaque back. The wordmark is copied exactly from
the existing iOS catalogue, never modified for another platform.
Run: python3 tools/make_windowed_assets.py
"""
from pathlib import Path
import shutil
from PIL import Image, ImageDraw
from make_tv_assets import INFO, planet, sky, write

IOS = Path(__file__).resolve().parent.parent / "ios"
SOURCE = IOS / "Puzzall" / "Resources" / "Assets.xcassets"


def catalog(name):
    root = IOS / (name + ".xcassets")
    write(str(root / "Contents.json"), {"info": INFO})
    return root


def mac_icon():
    root = catalog("PuzzallMacAssets") / "PuzzallMacIcon.appiconset"
    root.mkdir(parents=True, exist_ok=True)
    art = Image.open(SOURCE / "AppIcon.appiconset" / "AppIcon.png").convert("RGBA")
    # Leave breathing room and rounded corners in the square Mac icon image.
    inset = art.resize((824, 824), Image.Resampling.LANCZOS)
    mask = Image.new("L", (824, 824))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 823, 823), radius=184, fill=255)
    inset.putalpha(mask)
    icon = Image.new("RGBA", (1024, 1024))
    icon.alpha_composite(inset, (100, 100))
    images = []
    for size in (16, 32, 128, 256, 512):
        for scale in (1, 2):
            pixels = size * scale
            filename = f"icon-{pixels}.png"
            icon.resize((pixels, pixels), Image.Resampling.LANCZOS).save(root / filename, optimize=True)
            images.append({"filename": filename, "idiom": "mac", "size": f"{size}x{size}", "scale": f"{scale}x"})
    write(str(root / "Contents.json"), {"images": images, "info": INFO})


def vision_icon():
    root = catalog("PuzzallVisionAssets") / "PuzzallVisionIcon.solidimagestack"
    # The actual mark stays inside a circle, not merely the square image bounds.
    front = Image.new("RGBA", (1024, 1024))
    front.alpha_composite(planet(800, 800), (112, 112))
    layers = [("Front", front), ("Back", sky(1024, 1024))]
    write(str(root / "Contents.json"), {
        "info": INFO, "layers": [{"filename": name + ".solidimagestacklayer"} for name, _ in layers]
    })
    for name, artwork in layers:
        layer = root / (name + ".solidimagestacklayer")
        write(str(layer / "Contents.json"), {"info": INFO})
        content = layer / "Content.imageset"
        write(str(content / "Contents.json"), {"info": INFO, "images": [
            {"filename": name.lower() + "@2x.png", "idiom": "vision", "scale": "2x"}
        ]})
        artwork.save(content / (name.lower() + "@2x.png"), optimize=True)


def main():
    shared = catalog("PuzzallWindowedAssets")
    shutil.copytree(SOURCE / "BrandWordmarkRoman.imageset", shared / "BrandWordmarkRoman.imageset", dirs_exist_ok=True)
    mac_icon()
    vision_icon()


if __name__ == "__main__":
    main()
