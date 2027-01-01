"""Renders the Apple TV brand assets: the layered app icon and the Top Shelf images.

Same planet and ring as tools/make_icon.py, split into layers so the icon moves with the remote.
Usage: python3 tools/make_tv_assets.py ios/PuzzallTV/Assets.xcassets
"""
import json
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

INFO = {"author": "xcode", "version": 1}


def sky(w, h):
    """The opaque back layer: a gradient, stars and a glow."""
    small = Image.new("RGB", (w // 8, h // 8))
    px = small.load()
    for y in range(small.height):
        for x in range(small.width):
            t = min(1, math.hypot(x / small.width - 0.3, y / small.height - 0.25) * 1.1)
            px[x, y] = (int(40 - 31 * t), int(22 - 14 * t), int(84 - 60 * t))
    img = small.resize((w, h), Image.BICUBIC)
    rng = random.Random(7)
    draw = ImageDraw.Draw(img)
    for _ in range(int(220 * w / h)):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        r = rng.choice([1, 1, 1.5, 2, 3]) * h / 1024
        a = rng.randint(120, 255)
        draw.ellipse([x - r, y - r, x + r, y + r], fill=(a, a, min(255, a + 20)))
    glow = Image.new("RGB", (w, h))
    ImageDraw.Draw(glow).ellipse([w / 2 - h * 0.34, h * 0.16, w / 2 + h * 0.34, h * 0.84], fill=(120, 80, 255))
    return Image.blend(img, glow.filter(ImageFilter.GaussianBlur(h * 0.09)), 0.35)


def planet(w, h):
    """The transparent front layer: the planet with its puzzle grid, inside the ring."""
    s = 2  # drawn twice as large, then scaled down for smooth edges
    W, H = w * s, h * s
    cx, cy, R = W / 2, H / 2, H * 0.30
    ring = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    for width, colour in [(0.036, (255, 196, 120, 255)), (0.015, (255, 236, 200, 255))]:
        rd.ellipse([cx - R * 1.72, cy - R * 0.44, cx + R * 1.72, cy + R * 0.44], outline=colour,
                   width=max(1, int(H * width)))
    back, front = ring.copy(), ring.copy()
    ImageDraw.Draw(back).rectangle([0, cy, W, H], fill=(0, 0, 0, 0))
    ImageDraw.Draw(front).rectangle([0, 0, W, cy - 1], fill=(0, 0, 0, 0))
    img = back.rotate(-18, resample=Image.BICUBIC, center=(cx, cy))

    body = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(body)
    steps = 60
    for i in range(steps):  # shading: rings of light growing toward the upper left
        k = i / steps
        r = R * (1 - k * 0.9)
        x, y = cx - R * 0.35 * k, cy - R * 0.4 * k
        draw.ellipse([x - r, y - r, x + r, y + r],
                     fill=(int(70 + 150 * k), int(110 + 120 * k), int(230 + 25 * k), 255))
    grid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grid)
    line = max(1, int(H * 0.012))
    for i in range(1, 3):
        gd.line([cx - R + i * 2 * R / 3, cy - R, cx - R + i * 2 * R / 3, cy + R], fill=(255, 255, 255, 150), width=line)
        gd.line([cx - R, cy - R + i * 2 * R / 3, cx + R, cy - R + i * 2 * R / 3], fill=(255, 255, 255, 150), width=line)
    body.alpha_composite(grid)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).ellipse([cx - R, cy - R, cx + R, cy + R], fill=255)
    img.paste(body, (0, 0), mask)
    img.alpha_composite(front.rotate(-18, resample=Image.BICUBIC, center=(cx, cy)))
    return img.resize((w, h), Image.LANCZOS)


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")


def imageset(folder, name, size, scales, render):
    images = []
    for scale in scales:
        file = f"{name}@{scale}x.png"
        os.makedirs(folder, exist_ok=True)
        render(size[0] * scale, size[1] * scale).save(os.path.join(folder, file), optimize=True)
        images.append({"filename": file, "idiom": "tv", "scale": f"{scale}x"})
    write(os.path.join(folder, "Contents.json"), {"images": images, "info": INFO})


def imagestack(folder, size, scales):
    layers = [("Front", planet), ("Back", sky)]
    write(os.path.join(folder, "Contents.json"),
          {"info": INFO, "layers": [{"filename": f"{n}.imagestacklayer"} for n, _ in layers]})
    for name, render in layers:
        layer = os.path.join(folder, f"{name}.imagestacklayer")
        write(os.path.join(layer, "Contents.json"), {"info": INFO})
        imageset(os.path.join(layer, "Content.imageset"), name.lower(), size, scales, render)


def shelf(w, h):
    img = sky(w, h).convert("RGBA")
    img.alpha_composite(planet(w, h))
    return img.convert("RGB")


if __name__ == "__main__":
    root = sys.argv[1]
    write(os.path.join(root, "Contents.json"), {"info": INFO})
    brand = os.path.join(root, "App Icon & Top Shelf Image.brandassets")
    imagestack(os.path.join(brand, "App Icon - App Store.imagestack"), (1280, 768), [1])
    imagestack(os.path.join(brand, "App Icon.imagestack"), (400, 240), [1, 2])
    imageset(os.path.join(brand, "Top Shelf Image.imageset"), "shelf", (1920, 720), [1, 2], shelf)
    imageset(os.path.join(brand, "Top Shelf Image Wide.imageset"), "shelf-wide", (2320, 720), [1, 2], shelf)
    write(os.path.join(brand, "Contents.json"), {"info": INFO, "assets": [
        {"filename": "App Icon - App Store.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768"},
        {"filename": "App Icon.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240"},
        {"filename": "Top Shelf Image Wide.imageset", "idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720"},
        {"filename": "Top Shelf Image.imageset", "idiom": "tv", "role": "top-shelf-image", "size": "1920x720"},
    ]})
