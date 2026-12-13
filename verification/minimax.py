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
from urllib import parse, request
import wave

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
RAW = ROOT / 'entry/src/main/resources/rawfile/voice/v4'
LOCAL = HERE / 'local'
CACHE = LOCAL / 'minimax-cache'
CONFIG = HERE / 'voice.config.json'
MANIFEST = HERE / 'voice-lines.json'
ROLE_NAMES = ('xu', 'ning', 'narration')
ASSET_NAME = re.compile(r'^[a-z0-9_-]+$')
EMOTION = {'平静': 'neutral', '迟疑': 'neutral', '压住': 'neutral', '松开': 'happy', '受伤': 'sad', '退让': 'sad'}
NUANCE = {'迟疑': (-0.03, 0), '压住': (-0.02, -1), '松开': (0.02, 0), '退让': (-0.03, -1), '受伤': (-0.02, -1)}
HOST = {'international': 'https://api.minimax.io/v1/t2a_v2',
        'china': 'https://api.minimaxi.com/v1/t2a_v2'}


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
               'entry/src/main/ets/game/Game.ets', 'verification/voice-lines.json']
    subprocess.run(['git', 'rev-parse', '--verify', 'refs/tags/story-freeze^{commit}'],
                   cwd=ROOT, check=True, capture_output=True)
    subprocess.run(['git', 'diff', '--quiet', 'story-freeze', '--', *tracked], cwd=ROOT, check=True)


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
    def __init__(self, code, unsupported_model):
        super().__init__(f'MiniMax returned status {code}')
        self.unsupported_model = unsupported_model


def fetch_audio(payload, config, key, group):
    signature = sha256(json.dumps({'region': config['region'], 'request': payload},
                                  sort_keys=True, ensure_ascii=False).encode('utf-8')).hexdigest()
    cached = CACHE / f'{signature}.mp3'
    if cached.is_file() and cached.stat().st_size > 0:
        return cached
    url = HOST[config['region']]
    if group:
        url += '?' + parse.urlencode({'GroupId': group})
    call = request.Request(url, json.dumps(payload, ensure_ascii=False).encode('utf-8'),
                           {'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'})
    with request.urlopen(call, timeout=50) as result:
        body = json.load(result)
    base = body.get('base_resp', {})
    code = base.get('status_code', -1)
    if code:
        message = str(base.get('status_msg', '')).lower()
        unsupported = ('model' in message or '模型' in message) and any(
            word in message for word in ('unsupported', 'not supported', 'not found', '不存在', '不支持'))
        raise ServiceError(code, unsupported)
    data = bytes.fromhex(body.get('data', {}).get('audio', ''))
    if not data:
        raise RuntimeError('MiniMax returned no audio')
    CACHE.mkdir(parents=True, exist_ok=True)
    temporary = cached.with_suffix('.tmp')
    temporary.write_bytes(data)
    temporary.replace(cached)
    return cached


def render(item, voice, destination, config, key, group, ffmpeg):
    destination.parent.mkdir(parents=True, exist_ok=True)
    staging = destination.with_suffix('.partial.wav')
    if item['pause']:
        with wave.open(str(staging), 'wb') as wav:
            wav.setparams((1, 2, 24000, 0, 'NONE', 'not compressed'))
            wav.writeframes(bytes(24000))
    else:
        model = config['model']
        try:
            cached = fetch_audio(payload_for(item, voice, config, model), config, key, group)
        except ServiceError as error:
            fallback = config.get('fallback_model')
            if not error.unsupported_model or not fallback or fallback == model:
                raise
            cached = fetch_audio(payload_for(item, voice, config, fallback), config, key, group)
        loudness = -19.5 if item['speaker'] == 'narration' else -18
        effects = (f'loudnorm=I={loudness}:TP=-2:LRA=7,afade=t=in:d=0.02,'
                   'areverse,afade=t=in:d=0.02,areverse')
        subprocess.run([ffmpeg, '-nostdin', '-v', 'error', '-y', '-i', str(cached), '-af', effects,
                        '-ar', '24000', '-ac', '1', '-c:a', 'pcm_s16le', str(staging)], check=True)
    staging.replace(destination)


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


def audit_item(item, path):
    if not path.is_file():
        return 'missing', ''
    try:
        with wave.open(str(path), 'rb') as wav:
            rate = wav.getframerate()
            if rate != 24000 or wav.getnchannels() != 1 or wav.getsampwidth() != 2:
                return 'format', ''
            frames = wav.getnframes()
            samples = array('h', wav.readframes(frames))
    except (wave.Error, EOFError):
        return 'format', ''
    if sys.byteorder != 'little':
        samples.byteswap()
    seconds = frames / rate
    if item['pause']:
        return ('ok' if 0.49 <= seconds <= 0.51 and not any(samples) else 'pause'), f'{seconds:.2f}'
    edges = boundaries(samples, rate)
    characters = sum(letter.isalnum() for letter in item['text'])
    speaking_rate = characters / seconds if seconds else 0
    if edges is None or edges[0] > 0.25 or edges[1] > 0.40:
        return 'silence', f'{seconds:.2f}'
    if not 1.2 <= seconds <= 6 or not 3.2 <= speaking_rate <= 5.6:
        return 'review timing', f'{seconds:.2f}'
    return 'ok', f'{seconds:.2f}'


def audit(entries, strict):
    LOCAL.mkdir(exist_ok=True)
    report = LOCAL / 'minimax-qc.csv'
    missing, review = 0, 0
    with report.open('w', encoding='utf-8-sig', newline='') as file:
        writer = csv.writer(file)
        writer.writerow(('file', 'speaker', 'result', 'seconds', 'text'))
        for item in entries:
            name = item['key'] + '.wav'
            result, seconds = audit_item(item, RAW / name)
            missing += result == 'missing'
            review += result not in ('ok', 'missing')
            writer.writerow((name, item['speaker'], result, seconds, item['text']))
    print(f'{len(entries)} cues: {missing} missing, {review} flagged; {report}')
    if strict and (missing or review):
        raise SystemExit(1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--yes', action='store_true', help='Enable billable calls after the story freeze.')
    parser.add_argument('--casting', action='store_true', help='Two lines for each of three voices per role.')
    parser.add_argument('--qa', action='store_true', help='Write the full WAV audit without network access.')
    parser.add_argument('--strict', action='store_true', help='Fail QA if any cue is missing or needs review.')
    args = parser.parse_args()
    entries = manifest()
    if args.qa or args.strict:
        audit(entries, args.strict)
        return
    config = read_json(CONFIG if CONFIG.is_file() else HERE / 'voice.config.example.json')
    jobs = casting(entries, config) if args.casting else [
        (item, config['voices'][item['speaker']]['voice_id'], RAW / f"{item['key']}.wav") for item in entries
    ]
    characters = sum(len(item['text']) for item, _, _ in jobs if not item['pause'])
    rate = config.get('unit_price_per_million')
    estimate = f"{config['currency']} {characters * rate / 1_000_000:.4f}" if rate is not None else 'set account rate in voice.config.json'
    print(f'{len(jobs)} files, {characters} source characters before pause markers, estimated cost: {estimate}')
    if not args.yes:
        return
    if not CONFIG.is_file() or rate is None or rate < 0 or any(not voice for _, voice, _ in jobs):
        raise SystemExit('Complete voice.config.json with real voice IDs and your account rate.')
    require_freeze()
    key = os.environ.get('MINIMAX_API_KEY')
    group = os.environ.get('MINIMAX_GROUP_ID', '')
    ffmpeg = os.environ.get('FFMPEG') or shutil.which('ffmpeg')
    if not key or not ffmpeg:
        raise SystemExit('Set MINIMAX_API_KEY and FFMPEG before generating audio.')
    for item, voice, destination in jobs:
        render(item, voice, destination, config, key, group, ffmpeg)
        print(destination.name)
    if not args.casting:
        audit(entries, strict=False)


if __name__ == '__main__':
    main()
