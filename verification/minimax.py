"""Build or audit the v4 voices. The normal invocation is a local dry run."""

import argparse
from array import array
import csv
from hashlib import sha256
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import time
from urllib import error, parse, request
import wave

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
RAW = ROOT / 'entry/src/main/resources/rawfile/voice/v4'
LOCAL = HERE / 'local'
CACHE = LOCAL / 'minimax-cache'
CONFIG = HERE / 'voice.config.json'
MANIFEST = HERE / 'voice-lines.json'
ROLE_NAMES = ('xu', 'ning', 'narration')
SYNOPSIS_KEYS = {f'synopsis_{index}' for index in range(7)}
ASSET_NAME = re.compile(r'^[a-z0-9_-]+$')
EMOTION = {'平静': 'neutral', '迟疑': 'neutral', '压住': 'neutral', '松开': 'happy', '受伤': 'sad', '退让': 'sad'}
NUANCE = {'迟疑': (-0.03, 0), '压住': (-0.02, -1), '松开': (0.02, 0), '退让': (-0.03, -1), '受伤': (-0.02, -1)}
HOST = {'international': 'https://api.minimax.io/v1/t2a_v2',
        'china': 'https://api.minimaxi.com/v1/t2a_v2'}
RATE_CODES = (1002, 1039)
RATE_DELAYS = (8, 24, 58)


def read_json(path):
    return json.loads(path.read_text(encoding='utf-8'))


def manifest():
    entries = read_json(MANIFEST)
    keys = set()
    for item in entries:
        key, speaker = item['key'], item['speaker']
        limit = 30 if speaker == 'narration' else 24
        if (not ASSET_NAME.fullmatch(key) or key in keys or speaker not in ROLE_NAMES or
                not item['text'] or len(item['text']) > limit or item['emotion'] not in EMOTION or
                (item['stress'] and item['stress'] not in item['text'])):
            raise SystemExit(f'Invalid manifest entry: {key}')
        keys.add(key)
    return entries


def casting(entries, config):
    jobs = []
    for role in ROLE_NAMES:
        lines = [line for line in entries if line['speaker'] == role and not line['pause']]
        neutral = next(line for line in lines if line['emotion'] == '平静')
        expressive = next(line for line in lines if line['key'].startswith('aired_')) if role == 'narration' else (
            next(line for line in lines if line['emotion'] == '受伤'))
        choices = config['voices'][role]['candidates']
        if not choices:
            choices = ['', '', '']
        if len(choices) != 3:
            raise SystemExit(f'{role} needs exactly three candidate IDs')
        for index, voice in enumerate(choices, start=1):
            for sample, line in enumerate((neutral, expressive), start=1):
                jobs.append((line, voice, LOCAL / 'casting' / f'{role}-{index}-{sample}.wav'))
    return jobs


def require_freeze():
    tracked = ['entry/src/main/ets/game/Story.ets', 'entry/src/main/ets/game/Facts.ets',
               'entry/src/main/ets/game/Game.ets']
    subprocess.run(['git', 'rev-parse', '--verify', 'refs/tags/story-freeze^{commit}'],
                   cwd=ROOT, check=True, capture_output=True)
    subprocess.run(['git', 'diff', '--quiet', 'story-freeze', '--', *tracked], cwd=ROOT, check=True)
    frozen = json.loads(subprocess.check_output(['git', 'show', 'story-freeze:verification/voice-lines.json'], cwd=ROOT))
    chapter = [item for item in manifest() if item['key'] not in SYNOPSIS_KEYS]
    if chapter != frozen:
        raise SystemExit('Chapter voice cues differ from story-freeze.')


def speech_text(text):
    # Only insert pause markers between speakable fragments.
    replacements = {'，': '0.12', '。': '0.30', '……': '0.50', '\n': '0.20'}
    return re.sub(r'(?<=\w)(……|[，。\n])(?=\w)',
                  lambda found: f'<#{replacements[found[0]]}#>', text)


def payload_for(item, voice, config, model):
    role = config['voices'][item['speaker']]
    speed, pitch = role['speed'], role['pitch']
    if not config['use_emotion']:
        pace, semitones = NUANCE.get(item['emotion'], (0, 0))
        speed, pitch = speed + pace, pitch + semitones
    setting = {'voice_id': voice, 'speed': round(speed, 2), 'pitch': pitch, 'vol': 1}
    if config['use_emotion']:
        setting['emotion'] = EMOTION[item['emotion']]
    return {'model': model, 'text': speech_text(item['text']), 'stream': False,
            'language_boost': 'Chinese', 'output_format': 'hex', 'voice_setting': setting,
            'audio_setting': {'sample_rate': 24000, 'format': 'mp3', 'channel': 1, 'bitrate': 128000}}


class ServiceError(RuntimeError):
    def __init__(self, code, unsupported_model=False):
        super().__init__(f'MiniMax returned status {code}')
        self.unsupported_model = unsupported_model
        self.rate_limited = code in RATE_CODES


def cache_path(payload, config):
    signature = sha256(json.dumps({'region': config['region'], 'request': payload},
                                  sort_keys=True, ensure_ascii=False).encode('utf-8')).hexdigest()
    return CACHE / f'{signature}.mp3'


def existing_source(item, voice, config):
    for model in (config['model'], config.get('fallback_model')):
        if model:
            path = cache_path(payload_for(item, voice, config, model), config)
            if path.is_file() and path.stat().st_size > 0:
                return path
    return None


def request_audio(payload, config, key, group):
    url = HOST[config['region']]
    if group:
        url += '?' + parse.urlencode({'GroupId': group})
    call = request.Request(url, json.dumps(payload, ensure_ascii=False).encode('utf-8'),
                           {'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'})
    try:
        with request.urlopen(call, timeout=50) as result:
            body = json.load(result)
    except error.HTTPError as failure:
        if failure.code == 429:
            raise ServiceError(1002) from None
        raise RuntimeError(f'MiniMax HTTP {failure.code}') from None
    except (error.URLError, TimeoutError):
        raise RuntimeError('MiniMax connection or response timed out') from None
    base = body.get('base_resp', {})
    code = base.get('status_code', -1)
    if code != 0:
        message = str(base.get('status_msg', '')).lower()
        unsupported = ('model' in message or '模型' in message) and any(
            word in message for word in ('unsupported', 'not supported', 'not found', '不存在', '不支持'))
        if not isinstance(code, int):
            code = -1
        raise ServiceError(code, unsupported)
    data = bytes.fromhex(body.get('data', {}).get('audio', ''))
    if not data:
        raise RuntimeError('MiniMax returned no audio')
    return data


def fetch_audio(payload, config, key, group):
    cached = cache_path(payload, config)
    if cached.is_file() and cached.stat().st_size > 0:
        return cached
    for delay in (*RATE_DELAYS, None):
        try:
            data = request_audio(payload, config, key, group)
            break
        except ServiceError as failure:
            # Retry explicit rejections only. Connection failures can have been accepted upstream.
            if not failure.rate_limited or delay is None:
                raise
            print(f'{failure}. Waiting {delay}s before retrying this line.', flush=True)
            time.sleep(delay)
    CACHE.mkdir(parents=True, exist_ok=True)
    temporary = cached.with_suffix('.tmp')
    temporary.write_bytes(data)
    temporary.replace(cached)
    return cached


def normalize(item, source, destination, ffmpeg, local_tempo=1.0):
    destination.parent.mkdir(parents=True, exist_ok=True)
    staging = destination.with_suffix('.partial.wav')
    if item['pause']:
        with wave.open(str(staging), 'wb') as wav:
            wav.setparams((1, 2, 24000, 0, 'NONE', 'not compressed'))
            wav.writeframes(bytes(24000))
    else:
        loudness = -19.5 if item['speaker'] == 'narration' else -18
        effects = f'loudnorm=I={loudness}:TP=-2:LRA=7'
        if local_tempo != 1.0:
            if not 0.5 <= local_tempo <= 2.0:
                raise ValueError('local_tempo must be between 0.5 and 2.0')
            effects = f'atempo={local_tempo},' + effects
        subprocess.run([ffmpeg, '-nostdin', '-v', 'error', '-y', '-i', str(source), '-af', effects,
                        '-ar', '24000', '-ac', '1', '-c:a', 'pcm_s16le', str(staging)], check=True)
        trim_edges(staging)
    staging.replace(destination)


def render(item, voice, destination, config, key, group, ffmpeg):
    source = None if item['pause'] else existing_source(item, voice, config)
    if not item['pause'] and source is None:
        model = config['model']
        try:
            source = fetch_audio(payload_for(item, voice, config, model), config, key, group)
        except ServiceError as failure:
            fallback = config.get('fallback_model')
            if not failure.unsupported_model or not fallback or fallback == model:
                raise
            source = fetch_audio(payload_for(item, voice, config, fallback), config, key, group)
    normalize(item, source, destination, ffmpeg, config['voices'][item['speaker']].get('local_tempo', 1.0))


def boundaries(samples, rate):
    stride = rate // 100
    threshold = 10 ** (-45 / 20) * 32768
    active = []
    for index in range(0, len(samples), stride):
        window = samples[index:index + stride]
        if window and math.sqrt(sum(value * value for value in window) / len(window)) >= threshold:
            active.append(index)
    if not active:
        return None
    return active[0] / rate, max(0, len(samples) - active[-1] - stride) / rate


def trim_edges(path):
    with wave.open(str(path), 'rb') as wav:
        params = wav.getparams()
        samples = array('h', wav.readframes(wav.getnframes()))
    if sys.byteorder != 'little':
        samples.byteswap()
    rate = params.framerate
    edges = boundaries(samples, rate)
    if edges is None:
        return
    # Keep a natural breath margin and leave all pauses inside the spoken line intact.
    cut_head = max(0, math.floor((edges[0] - 0.12) * rate))
    cut_tail = max(0, math.floor((edges[1] - 0.16) * rate))
    samples = samples[cut_head:len(samples) - cut_tail]
    fade = min(round(rate * 0.02), len(samples) // 2)
    for index in range(fade):
        gain = index / fade
        samples[index] = round(samples[index] * gain)
        samples[-1 - index] = round(samples[-1 - index] * gain)
    if sys.byteorder != 'little':
        samples.byteswap()
    with wave.open(str(path), 'wb') as wav:
        wav.setparams(params)
        wav.writeframes(samples.tobytes())


def audit_item(item, path):
    if not path.is_file():
        return 'missing', '', '', '缺少 WAV'
    try:
        with wave.open(str(path), 'rb') as wav:
            rate = wav.getframerate()
            if rate != 24000 or wav.getnchannels() != 1 or wav.getsampwidth() != 2:
                return 'format', '', '', '需要 24 kHz 单声道 16 位 PCM'
            frames = wav.getnframes()
            samples = array('h', wav.readframes(frames))
    except (wave.Error, EOFError):
        return 'format', '', '', 'WAV 无法读取'
    if sys.byteorder != 'little':
        samples.byteswap()
    seconds = frames / rate
    if item['pause']:
        valid = 0.49 <= seconds <= 0.51 and not any(samples)
        return ('ok' if valid else 'pause'), f'{seconds:.2f}', '', ('' if valid else '需要 0.5 秒纯静音')
    edges = boundaries(samples, rate)
    characters = sum(letter.isalnum() for letter in item['text'])
    speaking_rate = characters / seconds if seconds else 0
    if edges is None or edges[0] > 0.25 or edges[1] > 0.40:
        reason = '未检测到语音' if edges is None else f'句首留白 {edges[0]:.2f} 秒、句尾留白 {edges[1]:.2f} 秒'
        return 'silence', f'{seconds:.2f}', f'{speaking_rate:.2f}', reason
    reasons = []
    if seconds > 6:
        reasons.append('超过 6 秒')
    elif seconds < 1.2:
        reasons.append('短于 1.2 秒')
    if speaking_rate < 3.2:
        reasons.append('低于 3.2 字/秒')
    elif speaking_rate > 5.6:
        reasons.append('高于 5.6 字/秒')
    return ('review timing' if reasons else 'ok'), f'{seconds:.2f}', f'{speaking_rate:.2f}', '、'.join(reasons)


def audit(entries, strict, report_name='minimax-qc.csv'):
    LOCAL.mkdir(exist_ok=True)
    report = LOCAL / report_name
    missing, review = 0, 0
    with report.open('w', encoding='utf-8-sig', newline='') as file:
        writer = csv.writer(file)
        writer.writerow(('file', 'speaker', 'result', 'seconds', 'chars_per_second', 'reason', 'text'))
        for item in entries:
            name = item['key'] + '.wav'
            result, seconds, rate, reason = audit_item(item, RAW / name)
            missing += result == 'missing'
            review += result not in ('ok', 'missing')
            writer.writerow((name, item['speaker'], result, seconds, rate, reason, item['text']))
    print(f'{len(entries)} cues: {missing} missing, {review} flagged; {report}')
    if strict and (missing or review):
        raise SystemExit(1)


def find_ffmpeg():
    bundled = next((LOCAL / 'ffmpeg-deps' / 'imageio_ffmpeg' / 'binaries').glob('ffmpeg*.exe'), None)
    return os.environ.get('FFMPEG') or shutil.which('ffmpeg') or bundled


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--yes', action='store_true', help='Enable billable calls after the story freeze.')
    parser.add_argument('--casting', action='store_true', help='Two lines for each of three voices per role.')
    parser.add_argument('--qa', action='store_true', help='Write the full WAV audit without network access.')
    parser.add_argument('--strict', action='store_true', help='Fail QA if any cue is missing or needs review.')
    parser.add_argument('--repair-local', action='store_true', help='Rebuild cached WAVs without network access.')
    parser.add_argument('--role', action='append', choices=ROLE_NAMES, help='Limit generation or local repair to this role.')
    parser.add_argument('--synopsis', action='store_true', help='Process only the seven optional synopsis cues.')
    args = parser.parse_args()
    if args.role and (args.qa or args.strict or args.casting):
        parser.error('--role is for generation and local repair')
    if args.synopsis and (args.role or args.casting):
        parser.error('--synopsis cannot be combined with --role or --casting')
    entries = [item for item in manifest() if (item['key'] in SYNOPSIS_KEYS) == args.synopsis]
    report_name = 'minimax-synopsis-qc.csv' if args.synopsis else 'minimax-qc.csv'
    if args.synopsis and (len(entries) != len(SYNOPSIS_KEYS) or any(item['speaker'] != 'narration' for item in entries)):
        raise SystemExit('Regenerate the voice manifest with exactly seven synopsis narration cues.')
    if args.qa or args.strict:
        audit(entries, args.strict, report_name)
        return
    config = read_json(CONFIG if CONFIG.is_file() else HERE / 'voice.config.example.json')
    jobs = casting(entries, config) if args.casting else [
        (item, config['voices'][item['speaker']]['voice_id'], RAW / f"{item['key']}.wav") for item in entries
    ]
    if args.role:
        jobs = [job for job in jobs if job[0]['speaker'] in args.role]
    pending = [item for item, voice, _ in jobs if not item['pause'] and existing_source(item, voice, config) is None]
    characters = sum(len(item['text']) for item in pending)
    rate = config.get('unit_price_per_million')
    estimate = f"{config['currency']} {characters * rate / 1_000_000:.4f}" if rate is not None else 'set account rate in voice.config.json'
    print(f'{len(jobs)} files; {len(pending)} still need API calls, {characters} source characters, '
          f'estimated additional cost: {estimate}', flush=True)
    if args.repair_local:
        if args.yes or args.casting:
            raise SystemExit('Use --repair-local separately from --yes or --casting.')
        ffmpeg = find_ffmpeg()
        if not ffmpeg:
            raise SystemExit('Set FFMPEG before rebuilding files.')
        for item, voice, destination in jobs:
            source = None if item['pause'] else existing_source(item, voice, config)
            if source is not None or (item['pause'] and not destination.is_file()):
                normalize(item, source, destination, ffmpeg, config['voices'][item['speaker']].get('local_tempo', 1.0))
        audit(entries, strict=False, report_name=report_name)
        return
    if not args.yes:
        return
    if not CONFIG.is_file() or rate is None or rate < 0 or any(not voice for _, voice, _ in jobs):
        raise SystemExit('Complete voice.config.json with real voice IDs and your account rate.')
    require_freeze()
    key = os.environ.get('MINIMAX_API_KEY')
    group = os.environ.get('MINIMAX_GROUP_ID', '')
    ffmpeg = find_ffmpeg()
    if not key or not ffmpeg:
        raise SystemExit('Set MINIMAX_API_KEY and FFMPEG before generating audio.')
    if args.role or args.synopsis:
        LOCAL.mkdir(exist_ok=True)
        with TemporaryDirectory(prefix='voice-stage-', dir=LOCAL) as staging:
            stage = Path(staging)
            staged_jobs = [(item, voice, stage / destination.name) for item, voice, destination in jobs]
            render_jobs(staged_jobs, config, key, group, ffmpeg)
            RAW.mkdir(parents=True, exist_ok=True)
            for _, _, destination in jobs:
                (stage / destination.name).replace(destination)
    else:
        try:
            render_jobs(jobs, config, key, group, ffmpeg)
        except SystemExit:
            if not args.casting:
                audit(entries, strict=False)
            raise
    if not args.casting:
        audit(entries, strict=False, report_name=report_name)


def render_jobs(jobs, config, key, group, ffmpeg):
    for item, voice, destination in jobs:
        try:
            render(item, voice, destination, config, key, group, ffmpeg)
        except (RuntimeError, OSError, ValueError, wave.Error, subprocess.CalledProcessError) as failure:
            detail = str(failure) if isinstance(failure, RuntimeError) else type(failure).__name__
            message = f'Stopped at {destination.name}: {detail}'
            LOCAL.mkdir(exist_ok=True)
            (LOCAL / 'minimax-failure.txt').write_text(message + '\n', encoding='utf-8')
            print(message, file=sys.stderr, flush=True)
            raise SystemExit(1) from None
        print(destination.name, flush=True)


if __name__ == '__main__':
    main()
