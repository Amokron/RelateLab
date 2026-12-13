"""Decode the two full-resolution openings. Optionally check the assembled HAP."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "entry/src/main/resources/rawfile"
FF = os.environ.get("FFMPEG") or shutil.which("ffmpeg") or ROOT / "verification/local/intro-render/ffmpeg.exe"


def sha(stream):
    digest = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(chunk)
    return digest.hexdigest()


def validate_movie(file, size):
    decoded = subprocess.run([FF, "-hide_banner", "-nostats", "-xerror", "-threads", "4", "-i", file,
                              "-filter_threads", "3", "-vf", "freezedetect=n=-70dB:d=0.35",
                              "-f", "null", "-"], capture_output=True, check=True)
    info = decoded.stderr.decode("utf8", errors="replace")
    assert "Duration: 00:00:52.00" in info, info
    assert re.search(r"Video: h264[^\n]*" + size + r"[^\n]*\b60 fps", info), info
    assert "Audio: aac" in info and "48000 Hz, stereo" in info, info
    assert re.search(r"frame=\s*3120\b", info), info
    # Only the deliberately flattened broadcast waveform may hold. Performance,
    # camera moves and subtitles elsewhere should advance without a long stall.
    starts = [float(t) for t in re.findall(r"freeze_start: ([\d.]+)", info)]
    ends = [float(t) for t in re.findall(r"freeze_end: ([\d.]+)", info)]
    assert len(starts) == len(ends), info
    for a, b in zip(starts, ends):
        assert 4.4 <= a < b <= 5.85, f"unexpected hold from {a} to {b}"
    audio = subprocess.check_output([FF, "-v", "error", "-i", file, "-map", "0:a:0", "-c:a", "copy",
                                     "-f", "hash", "-hash", "sha256", "-"])
    print(file.name, size, "52.00s 3120 frames 60fps H.264 AAC stereo, holds >= 350ms", list(zip(starts, ends)), flush=True)
    return audio


def verify_bundle(hap):
    prefix = "resources/rawfile/"
    pictures = {f"{who}_{pose}.png" for who in ("xu", "ning")
                for pose in ("guarded", "relieved", "neutral")}
    with zipfile.ZipFile(hap) as z:
        paths = [p[len(prefix):] for p in z.namelist() if p.startswith(prefix) and not p.endswith("/")]
        assert len(paths) == len(set(paths)), "duplicate rawfile path"
        assert {p for p in paths if p.startswith(("xu_", "ning_")) and p.endswith(".png")} == pictures
        assert {p for p in paths if p.endswith(".mp4")} == {"opening.mp4", "opening_wide.mp4"}
        assert not any(p.endswith((".blend", "tracks.json", "syllables.json")) or
                       "/backplates/" in p or "/performance/" in p for p in z.namelist())
        assets = [p for p in RAW.rglob("*") if p.is_file() and p.suffix in {".wav", ".mp4", ".png", ".jpg"}]
        for file in assets:
            name = prefix + file.relative_to(RAW).as_posix()
            with z.open(name) as packaged, file.open("rb") as source:
                assert sha(packaged) == sha(source), name
    print("HAP and project match on", len(assets), "assets, six static portraits, no facial overlays")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=RAW)
    parser.add_argument("--hap", type=Path)
    options = parser.parse_args()
    portrait = validate_movie(options.source / "opening.mp4", "1080x1920")
    landscape = validate_movie(options.source / "opening_wide.mp4", "1920x1080")
    assert portrait == landscape, "audio packets differ between formats"
    print("Soundtrack identical", portrait.decode().strip())
    if options.hap:
        verify_bundle(options.hap)
    print("PASS opening verification")
