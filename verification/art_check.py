"""Verify the 2D stage assets included in the runnable chapter."""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "entry/src/main/resources/rawfile"
errors = []


def test(condition, message):
    print("PASS" if condition else "FAIL", message)
    if not condition:
        errors.append(message)


if __name__ == '__main__':
    test(not list(RAW.glob("*_knee_*.png")), "No offline character renders in the application")
    for actor in ("xu", "ning"):
        for part in ("neutral", "guarded", "relieved"):
            name = f"{actor}_{part}.png"
            with Image.open(RAW / name) as im:
                test(im.mode == "RGBA" and im.size == (480,480), name)
                x,y,r,b = im.getchannel("A").getbbox()
                test(r-x > 240 and b-y > 400 and y < 45, f"{name} reference")
    test(not any(list(RAW.glob(pat)) for pat in ("*_blink.png", "*_talk*.png", "*_rest.png")),
         "No facial overlays in rawfile")
    for name in ("studio.jpg", "hall.jpg"):
        for sub, size in (("", (1000,1500)), ("bg_wide", (2560,1440))):
            with Image.open(RAW / sub / name) as im:
                test(im.size == size, f"{sub}/{name} {size}")
    if errors:
        raise SystemExit(f"{len(errors)} failed check(s)")
    print("PASS 2D runtime art")
