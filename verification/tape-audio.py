"""Build unlocked tape excerpts from the existing demo WAVs."""

import os
from pathlib import Path
import subprocess

RAW = Path(__file__).resolve().parents[1] / 'entry/src/main/resources/rawfile'
CLIPS = ('recording_listen_2', 'voice_1')
FILTER = (
    '[0:a]highpass=f=300,lowpass=f=2800,vibrato=f=0.65:d=0.08,volume=0.88[voice];'
    '[voice][1:a]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.9'
)


def main():
    output = RAW / 'tape'
    output.mkdir(exist_ok=True)
    for key in CLIPS:
        subprocess.run([
            os.environ.get('FFMPEG', 'ffmpeg'), '-nostdin', '-y', '-v', 'error',
            '-i', str(RAW / 'voice' / f'{key}.wav'),
            '-f', 'lavfi', '-i', 'anoisesrc=r=24000:a=0.013:c=pink:s=17',
            '-filter_complex', FILTER, '-ar', '24000', '-ac', '1', '-c:a', 'pcm_s16le',
            str(output / f'{key}.wav')
        ], check=True)
        print(output / f'{key}.wav')


if __name__ == '__main__':
    main()
