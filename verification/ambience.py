"""Render a seamless 30 s rain loop for the chapter ambience.

Pure numpy: filtered noise for the window hiss, a low rumble for the building,
and sparse droplets. The tail is cross-faded into the head so the loop point is
inaudible.
"""

import pathlib

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "entry" / "src" / "main" / "resources" / "rawfile" / "audio" / "rain_loop.wav"
SR = 24000
SECONDS = 30
FADE = 2.0


def shaped_noise(rng, total, low, high, slope=1.0):
    noise = rng.standard_normal(total)
    spectrum = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(total, 1 / SR)
    gain = np.zeros_like(freqs)
    band = (freqs >= low) & (freqs <= high)
    gain[band] = 1.0
    # Soft shoulders so the filter does not ring.
    gain[(freqs > high) & (freqs < high * 1.6)] = np.linspace(1.0, 0.0, np.sum((freqs > high) & (freqs < high * 1.6)))
    gain[(freqs < low) & (freqs > low * 0.4)] = np.linspace(0.0, 1.0, np.sum((freqs < low) & (freqs > low * 0.4)))
    gain = gain * (1.0 + freqs / SR) ** (-slope)
    return np.fft.irfft(spectrum * gain, total)


def droplets(rng, total, rate_per_second):
    out = np.zeros(total)
    count = int(total / SR * rate_per_second)
    length = int(0.06 * SR)
    envelope = np.exp(-np.linspace(0, 9, length))
    for _ in range(count):
        start = rng.integers(0, total - length)
        freq = rng.uniform(1800, 5200)
        tone = np.sin(2 * np.pi * freq * np.arange(length) / SR) * envelope
        out[start:start + length] += tone * rng.uniform(0.02, 0.09)
    return out


def build():
    total = int((SECONDS + FADE) * SR)
    rng = np.random.default_rng(20261208)
    hiss = shaped_noise(rng, total, 380, 7000, 0.55)
    body = shaped_noise(rng, total, 40, 190, 1.4)
    rain = hiss * 0.55 + body * 0.22 + droplets(rng, total, 14)
    # Slow swell so the bed is not perfectly static.
    t = np.arange(total) / SR
    swell = 0.86 + 0.14 * np.sin(2 * np.pi * t / 11.0)
    rain = rain * swell
    # Cross-fade the tail into the head for a gapless loop.
    fade = int(FADE * SR)
    loop = rain[:total - fade].copy()
    loop[:fade] = loop[:fade] * np.linspace(0, 1, fade) + rain[total - fade:] * np.linspace(1, 0, fade)
    loop -= loop.mean()
    peak = np.max(np.abs(loop))
    loop = loop / peak * 0.62
    loop = np.tanh(loop * 1.1) * 0.55
    return loop


def write_wav(samples, path):
    import wave

    data = (np.clip(samples, -1, 1) * 32767).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SR)
        handle.writeframes(data.tobytes())


if __name__ == "__main__":
    loop = build()
    write_wav(loop, OUT)
    print(f"{OUT}  {OUT.stat().st_size / 1024:.0f} KB  {len(loop) / SR:.2f}s")
