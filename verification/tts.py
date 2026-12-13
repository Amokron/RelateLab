"""Optional Edge voice fallback keyed exactly like Game.voiceKey.

The manifest is produced by verification/voice-manifest.mjs from Story.ets, so a
line that changes text gets a new file on the next run. Requires edge-tts and
ffmpeg (both used only at build time; the HAP ships the wav files only).
"""

import asyncio
import json
import os
import pathlib
import re
import subprocess
import sys

import edge_tts

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "entry" / "src" / "main" / "resources" / "rawfile" / "voice" / "v4"
TMP = ROOT / "verification" / "local" / "tts-tmp"

VOICES = {
    "xu": ("zh-CN-YunxiNeural", "+4%", "-3Hz"),
    "ning": ("zh-CN-XiaoyiNeural", "-3%", "+1Hz"),
    "narration": ("zh-CN-XiaoxiaoNeural", "-10%", "-2Hz"),
}

# Loudness is matched per line so consecutive lines do not jump in volume.
FILTER = (
    "loudnorm=I=-18:TP=-2:LRA=7,"
    "afade=t=in:st=0:d=0.03,"
    "areverse,afade=t=in:st=0:d=0.05,areverse"
)


async def synth(item, ffmpeg):
    voice, rate, pitch = VOICES[item["speaker"]]
    mp3 = TMP / f"{item['key']}.mp3"
    wav = OUT / f"{item['key']}.wav"
    if re.search(r"[\u4e00-\u9fffA-Za-z0-9]", item["text"]) is None:
        # A line that is only punctuation is a beat of silence, not speech.
        subprocess.run(
            [str(ffmpeg), "-y", "-loglevel", "error", "-f", "lavfi", "-i",
             "anullsrc=r=24000:cl=mono", "-t", "0.8", "-c:a", "pcm_s16le", str(wav)],
            check=True,
        )
        return wav.stat().st_size
    last_error = None
    for attempt in range(4):
        try:
            await edge_tts.Communicate(item["text"], voice, rate=rate, pitch=pitch).save(str(mp3))
            break
        except Exception as error:  # network hiccups are retried, not ignored
            last_error = error
            if attempt == 3:
                raise
            await asyncio.sleep(1.5 * (attempt + 1))
    subprocess.run(
        [str(ffmpeg), "-y", "-loglevel", "error", "-i", str(mp3),
         "-af", FILTER, "-ar", "24000", "-ac", "1", "-c:a", "pcm_s16le", str(wav)],
        check=True,
    )
    mp3.unlink(missing_ok=True)
    return wav.stat().st_size


async def main():
    ffmpeg = pathlib.Path(os.environ["FFMPEG"])
    lines = json.loads((ROOT / "verification" / "voice-lines.json").read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    TMP.mkdir(parents=True, exist_ok=True)
    total = 0
    for index, item in enumerate(lines, start=1):
        size = await synth(item, ffmpeg)
        total += size
        print(f"[{index:02d}/{len(lines)}] {item['key']:<22} {size / 1024:6.1f} KB  {item['text'][:18]}")
    print(f"{len(lines)} lines, {total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    asyncio.run(main())
