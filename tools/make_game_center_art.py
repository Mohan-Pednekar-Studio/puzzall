"""Render Puzzall Game Center artwork from original glyphs and the native brand assets.

Offline authoring tool. Requires Pillow and Inkscape. The catalog ID is the file stem;
no App Store requests are made. Usage: python3 tools/make_game_center_art.py OUTPUT_DIR
"""
import argparse
import base64
import hashlib
import json
import math
import os
import random
import subprocess
import struct
import tempfile
from pathlib import Path

from PIL import Image, ImageCms

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "PuzzallKit/Sources/PuzzallKit/Resources/gamecenter.json"
NATIVE = ROOT / "ios/Puzzall/Resources/Assets.xcassets"
GOLD = "#ffcc5c"  # AchievementBadge's earnedGold
SPACE = "#090818"  # Theme.space
SPACE_TOP = "#1c1245"  # Theme.spaceTop
ICE = "#a6ebff"  # canonical Brand/mark-dark.svg
LAVENDER = "#aaa4ff"
ACCENTS = {
    "puzzles": ICE, "daily": "#ffad70", "expedition": "#63eac5",
    "streaks": LAVENDER, "leagues": "#fa91ca",
}
CATEGORY = {
    "firstLight": "puzzles", "liftoff": "daily", "polymath": "puzzles",
    "cartographer": "expedition", "unaided": "daily", "clockwork": "puzzles",
    "nightOwl": "puzzles", "earlyBird": "puzzles", "steadyOrbit": "streaks",
    "promoted": "leagues", "eventHorizon": "leagues", "planetaryAlignment": "expedition",
    "lightYear": "streaks", "notRocketScience": "puzzles", "piInTheSky": "puzzles",
    "houstonNoProblem": "puzzles", "gravityAssist": "puzzles", "escapeVelocity": "puzzles",
    "retrograde": "leagues", "spacedOut": "streaks", "reEntry": "streaks", "multiverse": "puzzles",
}


def path(d, fill="none", stroke="url(#gold)", width=28, extra=""):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'


def circle(x, y, r, fill="none", stroke="url(#gold)", width=24, extra=""):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{width}" {extra}/>'


def star(x, y, r, fill="url(#gold)"):
    return path(f"M{x} {y-r} Q{x+r*.21} {y-r*.21} {x+r} {y} Q{x+r*.21} {y+r*.21} {x} {y+r} Q{x-r*.21} {y+r*.21} {x-r} {y} Q{x-r*.21} {y-r*.21} {x} {y-r}Z", fill, "none", 0)


def orbit(x, y, rx, ry, tilt, stroke="url(#gold)", width=20, opacity=1):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({tilt} {x} {y})" fill="none" stroke="{stroke}" stroke-width="{width}" opacity="{opacity}"/>'


def square(x, y, size, fill, stroke="none", width=0):
    return f'<rect x="{x}" y="{y}" width="{size}" height="{size}" rx="15" fill="{fill}" stroke="{stroke}" stroke-width="{width}"/>'


def rays(x, y, count, r1, r2, stroke="url(#gold)", width=18, offset=0):
    return "".join(
        path(f"M{x+r1*math.cos(a):.2f} {y+r1*math.sin(a):.2f} L{x+r2*math.cos(a):.2f} {y+r2*math.sin(a):.2f}",
             stroke=stroke, width=width)
        for a in (math.tau*i/count+offset for i in range(count))
    )


def image_asset(name, x, y, size):
    """Embed original transparent native asset, maintaining square aspect."""
    data = base64.b64encode((NATIVE / name).read_bytes()).decode("ascii")
    return f'<image xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="data:image/png;base64,{data}" x="{x}" y="{y}" width="{size}" height="{size}"/>'


def board(x, y, step=108):
    return "".join(square(x+c*step,y+r*step,step-17,"url(#gold)" if (r+c)%3==0 else "#4c447e", "url(#gold)", 7)
                   for r in range(3) for c in range(3))


def rocket():
    return (
        path("M370 610 Q362 410 560 275 Q621 240 682 244 Q690 344 655 432 Q587 585 422 650Z", "url(#gold)", "#fff1ba", 12)
        + circle(585, 385, 48, SPACE, ICE, 10)
        + path("M370 510 Q292 532 264 617 L370 610 M443 642 Q432 745 353 769 L422 650", "#7462b5", "#f4d38c", 16)
        + path("M370 649 Q335 719 242 774 Q275 680 342 642", "#fa9564", "#ffe4a7", 10)
        + star(711,245,39,ICE) + star(290,383,29,LAVENDER)
    )


def motif(kind):
    """Original reduced pictograms, not exported Apple/SF Symbols."""
    if kind == "firstLight":
        return star(512,500,236)+star(714,290,61,ICE)+star(301,691,52,LAVENDER)+circle(512,500,96,"#fff5d2","none")
    if kind == "liftoff":
        return rocket()
    if kind == "polymath":
        return board(351,351)+star(740,277,45,ICE)+star(274,740,37,LAVENDER)
    if kind == "cartographer":
        return path("M265 362 L430 312 L585 362 L760 312 V665 L585 715 L430 665 L265 715Z","#35275f","url(#gold)",20)+path("M430 312 V665 M585 362 V715 M312 590 Q385 486 465 550 T664 470",stroke=ICE,width=16)+circle(312,590,17,ICE,"none")+star(665,470,43)
    if kind == "unaided":
        return path("M390 706 Q395 645 346 594 Q304 550 314 466 Q323 340 452 308 Q565 275 643 338 Q689 379 699 450 L740 508 L697 527 V576 Q695 622 624 622 L614 704Z","#2e285e","url(#gold)",25)+star(484,456,108)+circle(484,456,130,"none",ICE,12,extra='stroke-dasharray="16 18"')
    if kind == "clockwork":
        return circle(512,545,197,"#211c40")+path("M454 314 H570 M512 314 V346 M512 545 V401 M512 545 L615 605 M653 395 L693 355",width=34)+rays(512,545,12,157,179,width=9)+circle(512,545,20,"#fff1ba","none")
    if kind == "nightOwl":
        return path("M645 305 A214 214 0 1 0 718 635 A179 179 0 0 1 645 305Z","url(#gold)","#fff0c0",9)+star(686,390,62,ICE)+star(743,496,35,LAVENDER)+star(622,485,23,ICE)
    if kind == "earlyBird":
        return path("M323 587 A189 189 0 0 1 701 587Z","url(#gold)","#fff0b9",10)+path("M272 614 H752 M341 671 H683 M413 720 H611",stroke=ICE,width=19)+path("M512 310 V356 M337 375 L370 411 M687 375 L654 411 M272 498 L318 516 M752 498 L706 516",width=22)
    if kind == "steadyOrbit":
        return circle(512,512,116,"#665ba2","url(#gold)",16)+orbit(512,512,252,128,-25)+orbit(512,512,252,128,32,ICE,11,.75)+circle(727,398,34,"url(#gold)","#fff0ba",6)+circle(321,649,20,ICE,"none")+star(512,512,67)
    if kind == "promoted":
        return path("M512 266 L733 510 H600 V700 H424 V510 H291Z","url(#gold)","#ffeec0",12)+path("M343 741 H681",stroke=ICE,width=23)+star(512,331,34,SPACE)
    if kind == "eventHorizon":
        return image_asset("LeagueOrbit8.imageset/image.png",212,212,600)+orbit(512,512,252,160,-24,"url(#gold)",15,.85)+star(734,323,38,ICE)
    if kind == "planetaryAlignment":
        return path("M266 645 L757 367",stroke=ICE,width=12)+ "".join(circle(x,y,r,f"url(#planet{n%3})","url(#gold)",10) for n,(x,y,r) in enumerate([(286,632,37),(386,576,57),(500,511,79),(624,441,50),(735,379,33)]))+star(735,299,32,ICE)
    if kind == "lightYear":
        return orbit(512,512,248,184,-36,ICE,14,.8)+star(512,512,214)+star(714,339,40,ICE)+star(318,693,34,LAVENDER)+rays(512,512,16,264,280,width=7)
    if kind == "notRocketScience":
        return path("M437 605 Q323 577 321 480 Q320 391 403 391 Q431 356 482 365 Q467 292 501 277 Q530 276 563 365 Q612 349 651 388 Q685 419 683 484 Q747 524 718 592 L654 633 L616 649 H437Z", "#49416e","url(#gold)",23)+circle(595,430,20,"#fff1ba","none")+path("M268 475 H350 M241 527 H324 M278 583 H364",stroke=ICE,width=18)+star(705,329,50)
    if kind == "piInTheSky":
        # A hand-drawn mathematical pi, not a typeface or text label.
        return path("M326 370 Q415 336 514 361 H705 M427 374 V584 Q427 658 378 704 M603 369 V625 Q603 708 677 697",stroke="url(#gold)",width=55)+star(312,288,40,ICE)+star(724,700,46,LAVENDER)+orbit(512,512,244,123,-35,ICE,10,.44)
    if kind == "houstonNoProblem":
        return circle(512,512,210,"#30275b")+circle(512,512,173,"none",ICE,10,extra='stroke-dasharray="9 20"')+path("M386 505 L478 595 L653 405",stroke="url(#gold)",width=56)+star(700,290,32)
    if kind == "gravityAssist":
        return path("M400 584 Q348 541 348 459 A164 164 0 1 1 676 459 Q676 541 624 584 Q602 607 595 635 H429 Q422 607 400 584Z","url(#gold)","#fff1ba",12)+path("M433 663 H591 M455 704 H569 M484 740 H540",width=26)+path("M451 486 L512 549 L573 486 M512 549 V638",stroke="#49345e",width=23)+orbit(512,500,267,130,-20,ICE,12,.65)+star(729,340,33,ICE)
    if kind == "escapeVelocity":
        return path("M490 270 L330 550 H493 L453 751 L705 437 H536 L595 270Z","url(#gold)","#fff1ba",11)+path("M267 660 L366 519 M299 736 L413 589 M643 370 L715 265",stroke=ICE,width=18)+star(730,579,37,LAVENDER)
    if kind == "retrograde":
        return path("M710 430 Q710 318 520 318 Q336 318 336 512 Q336 699 524 699 Q677 699 716 570",stroke="url(#gold)",width=45)+path("M646 422 L711 492 L772 422",stroke="url(#gold)",width=45)+path("M353 557 L288 487 L228 557",stroke=ICE,width=23)+star(512,512,85)
    if kind == "spacedOut":
        return orbit(512,512,231,159,-26,ICE,16,.75)+circle(512,512,131,"url(#planet1)","url(#gold)",17)+path("M303 351 Q273 512 352 615",stroke="url(#gold)",width=30)+path("M239 440 L298 340 L392 395",stroke="url(#gold)",width=28)+star(708,345,44)+star(741,621,32,LAVENDER)
    if kind == "reEntry":
        return rays(512,512,6,0,233,width=23,offset=-math.pi/2)+"".join(path(f"M{x:.2f} {y:.2f} l{dx:.2f} {dy:.2f} M{x:.2f} {y:.2f} l{ex:.2f} {ey:.2f}",stroke=ICE,width=17) for a in [math.tau*i/6-math.pi/2 for i in range(6)] for x,y in [(512+159*math.cos(a),512+159*math.sin(a))] for dx,dy in [(68*math.cos(a+math.pi*2/3),68*math.sin(a+math.pi*2/3))] for ex,ey in [(68*math.cos(a-math.pi*2/3),68*math.sin(a-math.pi*2/3))])+circle(512,512,48,"url(#gold)","#fff1ba",9)
    if kind == "multiverse":
        return "".join(orbit(x,y,178,91,-28,"url(#gold)",17)+circle(x,y,89,f"url(#planet{n})",ICE,8)+star(x,y,36) for n,(x,y) in enumerate([(510,340),(354,604),(667,604)]))
    raise ValueError(f"unknown achievement {kind}")


def background(w,h,accent):
    return f'''<defs>
      <radialGradient id="space" cx=".32" cy=".20" r=".95"><stop stop-color="{SPACE_TOP}"/><stop offset="1" stop-color="{SPACE}"/></radialGradient>
      <radialGradient id="nebula" cx=".5" cy=".5" r=".5"><stop stop-color="{accent}" stop-opacity=".26"/><stop offset="1" stop-color="{accent}" stop-opacity="0"/></radialGradient>
      <radialGradient id="medal" cx=".34" cy=".19" r=".84"><stop stop-color="#3f3474"/><stop offset=".65" stop-color="#21183e"/><stop offset="1" stop-color="#18132e"/></radialGradient>
      <linearGradient id="gold" x1=".12" y1="0" x2=".85" y2="1"><stop stop-color="#fff1ba"/><stop offset=".42" stop-color="{GOLD}"/><stop offset="1" stop-color="#e49c3e"/></linearGradient>
      <radialGradient id="planet0" cx=".28" cy=".2" r=".9"><stop stop-color="{ICE}"/><stop offset="1" stop-color="#4f4c98"/></radialGradient>
      <radialGradient id="planet1" cx=".28" cy=".2" r=".9"><stop stop-color="#f6a4ee"/><stop offset="1" stop-color="#6b4198"/></radialGradient>
      <radialGradient id="planet2" cx=".28" cy=".2" r=".9"><stop stop-color="#ffe5a8"/><stop offset="1" stop-color="#8f584b"/></radialGradient>
    </defs><rect width="{w}" height="{h}" fill="url(#space)"/><ellipse cx="{w*.5}" cy="{h*.47}" rx="{w*.5}" ry="{h*.55}" fill="url(#nebula)"/>'''


def sky(w,h,seed):
    rng=random.Random(seed)
    return "".join(circle(f"{rng.uniform(w*.04,w*.96):.2f}",f"{rng.uniform(h*.04,h*.96):.2f}",rng.choice([1.2,1.7,2.5,3.5]),rng.choice(["#756cac","#a1b2d8","#c5e7ee","#f4d38c"]),"none",0,extra=f'opacity="{rng.uniform(.3,.75):.2f}"') for _ in range(125))


def svg_head(w,h,vw,vh):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {vw} {vh}">'


def achievement_svg(identifier):
    kind=identifier.rsplit(".",1)[-1]
    accent=ACCENTS[CATEGORY[kind]]
    return (svg_head(1024,1024,1024,1024)+background(1024,1024,accent)+sky(1024,1024,identifier)
            +circle(512,512,426,"#17122c",accent,4,extra='opacity=".78"')
            +circle(512,512,406,"url(#medal)","url(#gold)",14)
            +circle(512,512,380,"none",accent,3,extra='opacity=".63"')
            +rays(512,512,48,389,399,stroke="#f2c770",width=4)
            +orbit(512,512,348,243,-25,accent,2,.25)
            +motif(kind)+star(512,909,20)+star(512,115,20)+ '</svg>')


def puzzle_planet(x, y, variant):
    # Illustrative puzzle families, never the actual date's generated set.
    # Their tint/white-symbol treatment follows native PlanetBadge and PlanetDot.
    colors = [("#29d4ed","#255a9c"),("#fa73d9","#864aa9"),("#ff6b4d","#a64d4a"),("#bf5bff","#6045a7"),("#73c7ff","#4464ad")]
    lighter,darker = colors[variant]
    gradient = f"dailyPlanet{variant}"
    art = f'<defs><radialGradient id="{gradient}" cx=".3" cy=".25" r=".8"><stop stop-color="{lighter}"/><stop offset="1" stop-color="{darker}"/></radialGradient></defs>'
    art += circle(x,y,75,f"url(#{gradient})","#dfedff",3)
    art += orbit(x,y,102,26,-18,"#eae5f3",7,.78)
    if variant==0:
        art += "".join(f'<rect x="{x-40+c*29}" y="{y-40+r*29}" width="22" height="22" rx="3" fill="{("#fff" if (r+c)%3==0 else "none")}" stroke="white" stroke-width="3"/>' for r in range(3) for c in range(3))
    elif variant==1:
        art += path(f"M{x-34} {y-25} L{x+12} {y} L{x-34} {y+25} M{x+30} {y-32} V{y+32}",stroke="white",width=9)
    elif variant==2:
        art += circle(x-21,y,23,"white","none",0)+circle(x+24,y,23,"none","white",8)
    elif variant==3:
        art += "".join(f'<rect x="{x-40+c*29}" y="{y-40+r*29}" width="22" height="22" rx="2" fill="{("white" if r<=c else "#66679b")}"/>' for r in range(3) for c in range(3))
    else:
        art += path(f"M{x-40} {y-31} H{x+40} V{y+31} H{x-18} V{y-4} H{x+14}",stroke="white",width=10)+circle(x-40,y-31,8,ICE,"none")
    return art


def wide_svg(identifier):
    # 1920x1080 drawing coordinates; important objects lie inside the central
    # 1465x767 safe crop. No baked-in localized text or fictional scores.
    kind=identifier.rsplit(".",1)[-1]
    accent=ICE if kind=="today" else (LAVENDER if kind=="league" else "#ffad70")
    art=svg_head(3840,2160,1920,1080)+background(1920,1080,accent)+sky(1920,1080,identifier)
    art+=orbit(960,500,772,290,-12,accent,7,.28)+orbit(960,510,712,333,19,LAVENDER,5,.25)
    if identifier=="puzzall.activity.today":
        # Five illustrative puzzle-colored planets (not league ranks), and the
        # canonical native constellation mark.
        art+=image_asset("BrandMark.imageset/Mark.png",720,250,480)
        for variant,(x,y) in enumerate([(350,415),(545,265),(960,245),(1375,265),(1570,415)]):
            art+=puzzle_planet(x,y,variant)
        art+=path("M350 505 Q960 780 1570 505",stroke="url(#gold)",width=5)
    elif identifier=="puzzall.activity.league":
        # Rank order follows League.allCases, not raw-value order:
        # Hypergiant, Supernova, Pulsar, Quasar, Singularity.
        for rank_id,(x,y,s) in zip([10,6,5,7,8],[(417,500,250),(675,452,310),(960,410,405),(1245,452,310),(1503,500,250)]):
            art+=image_asset(f"LeagueOrbit{rank_id}.imageset/image.png",x-s/2,y-s/2,s)
        art+=orbit(960,445,268,105,-23,"url(#gold)",10,.9)
        art+=star(960,178,36)
    elif identifier=="puzzall.challenge.lunar":
        art+=image_asset("LeagueOrbit3.imageset/image.png",315,210,650)
        art+=f'<g transform="translate(960 75) scale(.75)">{motif("clockwork")}</g>'
        art+=path("M730 500 L1090 500 M770 548 H1040",stroke=ICE,width=11)
    else: # Streak duel: two independent orbits, not a ranked/result claim.
        for x,a in [(625,"#aaa4ff"),(1295,"#a6ebff")]:
            art+=circle(x,440,234,"url(#medal)","url(#gold)",12)+orbit(x,440,245,113,-29,a,9)+star(x,440,138)+circle(x+178,345,19,a,"none")
        art+=star(960,440,48)+path("M886 600 Q960 650 1034 600",stroke="url(#gold)",width=9)
    return art+'</svg>'


def render(svg,destination,size):
    with tempfile.TemporaryDirectory() as folder:
        source=Path(folder)/"art.svg"
        png=Path(folder)/"render.png"
        source.write_text(svg,encoding="utf-8")
        subprocess.run(["inkscape", str(source), "--export-type=png", f"--export-filename={png}"],check=True,capture_output=True)
        with Image.open(png) as im:
            if im.size != size:
                raise ValueError(f"renderer dimensions {im.size}: expected {size}")
            # Explicit opaque sRGB profile and 96dpi (Apple requires >=72).
            im=im.convert("RGB")
            profile=bytearray(ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes())
            # LittleCMS embeds the render time in profile bytes 24–35; the
            # color transform is identical. Canonicalize the ICC creation date
            # so a confirmed manifest can be reproduced on the same toolchain.
            profile[24:36]=struct.pack(">6H", 2020, 1, 1, 0, 0, 0)
            profile[84:100]=bytes(16)  # optional profile ID, no stale digest
            options=dict(dpi=(96,96),icc_profile=bytes(profile))
            # Stage in the same directory, so readers cannot see partial uploads.
            # Keep the file extension to allow Pillow to infer its encoder.
            with tempfile.NamedTemporaryFile(dir=destination.parent, prefix=".render-", suffix=destination.suffix, delete=False) as f:
                pending = Path(f.name)
            try:
                if destination.suffix==".jpg":
                    im.save(pending,quality=94,subsampling=0,optimize=True,**options)
                else:
                    im.save(pending,optimize=True,**options)
                os.replace(pending,destination)
            finally:
                pending.unlink(missing_ok=True)


def verify_art(path, expected_size):
    with Image.open(path) as im:
        im.load()
        if im.size != expected_size or im.mode != "RGB" or min(im.info.get("dpi", (0,0))) < 72:
            raise ValueError(f"{path.name}: expected {expected_size}, opaque RGB and at least 72 dpi")
        if not im.info.get("icc_profile"):
            raise ValueError(f"{path.name}: missing embedded color profile")
        if all(lo == hi for lo, hi in im.getextrema()):
            raise ValueError(f"{path.name}: blank artwork")


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("output_dir",type=Path)
    cli.add_argument("--verify-only", action="store_true", help="validate existing artwork and regenerate its manifest without rerendering")
    args=cli.parse_args()
    args.output_dir.mkdir(parents=True,exist_ok=True)
    catalog=json.loads(CATALOG.read_text())
    if {a["id"].rsplit(".",1)[-1] for a in catalog["achievements"]} != set(CATEGORY):
        raise ValueError("Achievement catalog changed: add original artwork mapping first.")
    wide_ids={entry["id"] for tag in ("activities","challenges") for entry in catalog[tag]}
    if wide_ids != {"puzzall.activity.today","puzzall.activity.league","puzzall.challenge.lunar","puzzall.challenge.streak"}:
        raise ValueError("Activity/challenge catalog changed: add an explicit artwork mapping first.")
    manifest=[]
    for tag in ("achievements","activities","challenges"):
        for entry in catalog[tag]:
            ident=entry["id"]
            achievement=tag=="achievements"
            size=(1024,1024) if achievement else (3840,2160)
            out=args.output_dir/(ident+(".png" if achievement else ".jpg"))
            if not args.verify_only:
                render(achievement_svg(ident) if achievement else wide_svg(ident),out,size)
            verify_art(out,size)
            manifest.append({"id":ident,"title":entry.get("title",entry.get("name")),"file":out.name,
                             "kind":tag,"target":"localization image" if achievement else "default image",
                             "size":list(size),"mode":"RGB","dpi":96,"sha256":hashlib.sha256(out.read_bytes()).hexdigest()})
            print(out.name,flush=True)
    if len({entry["sha256"] for entry in manifest}) != len(manifest):
        raise ValueError("Multiple Game Center components have identical artwork")
    (args.output_dir/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    return manifest


if __name__=="__main__":
    main()
