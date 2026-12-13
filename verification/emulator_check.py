"""Drive the installed RelateLab HAP on a HarmonyOS emulator.

Usage: python verification/emulator_check.py <hdc.exe> <emulator-target> [--screen WIDTHxHEIGHT]

Advance with the labelled dialogue control. The character targets are tested
separately, including a resume after the process is killed.
"""

import argparse
from pathlib import Path
import json
import re
import subprocess
import sys
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('hdc_path')
parser.add_argument('target')
parser.add_argument('--screen', choices=['360x780', '412x915'],
                    help='Capture a shorter layout check on a device configured to this size in vp.')
args = parser.parse_args()
hdc_path, target = args.hdc_path, args.target
out = Path(__file__).resolve().parent / 'local'
if args.screen:
    out = out / args.screen
out.mkdir(exist_ok=True)
report = []
bundle = 'com.amokron.relatelab'

HOME_TITLE = '停播前一小时'
CHOICE_TAG = '你的决定'


def hdc(*args):
    result = subprocess.run([hdc_path, '-t', target, *args], capture_output=True,
                            encoding='utf-8', errors='replace', timeout=20, check=True)
    return result.stdout.strip()


def nodes(node):
    yield node.get('attributes', {})
    for child in node.get('children', []):
        yield from nodes(child)


def layout():
    remote = '/data/local/tmp/relatelab-layout.json'
    hdc('shell', 'uitest', 'dumpLayout', '-p', remote)
    local = out / 'layout.json'
    hdc('file', 'recv', remote, str(local))
    return list(nodes(json.loads(local.read_text(encoding='utf-8'))))


def texts():
    return [node.get('text', '') for node in layout() if node.get('text')]


def bounds_of(node):
    points = [int(value) for value in re.findall(r'\d+', node['bounds'])]
    return points[0], points[1], points[2], points[3]


def find(label):
    for _ in range(6):
        for node in layout():
            if node.get('text') == label or node.get('key') == label:
                return node
        time.sleep(0.3)
    raise AssertionError(f'UI element not found: {label}')


def tap(label, gesture='click'):
    tap_node(find(label), gesture)


def tap_node(node, gesture='click'):
    left, top, right, bottom = bounds_of(node)
    hdc('shell', 'uitest', 'uiInput', gesture,
        str((left + right) // 2), str((top + bottom) // 2))
    time.sleep(0.35)


def advance_until(label, limit=48):
    for _ in range(limit):
        current = layout()
        if any(label in (node.get('text'), node.get('key')) for node in current):
            return
        next_button = next((node for node in current if node.get('key') == 'dialogue-next'), None)
        if next_button is not None:
            tap_node(next_button)
        else:
            time.sleep(0.3)
    raise AssertionError(f'Never reached: {label}')


def capture(filename):
    time.sleep(0.6)
    remote = f'/data/local/tmp/relatelab-{filename}.jpeg'
    result = hdc('shell', 'snapshot_display', '-f', remote)
    assert 'success' in result, result
    if args.screen:
        # The custom API 17 profiles use 520 dpi, or 3.25 pixels per vp.
        width, height = (round(int(value) * 3.25) for value in args.screen.split('x'))
        assert f'width {width}, height {height}' in result, result
    hdc('file', 'recv', remote, str(out / f'{filename}.jpeg'))


def log(message):
    print(message, flush=True)
    report.append(message)


def launch():
    assert 'start ability successfully' in hdc('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)


def start_new():
    current = texts()
    if '回到首页' in current:
        tap('回到首页')
    elif '‹  返回' in current:
        tap('‹  返回')
    advance_until(HOME_TITLE)
    current = texts()
    if '继续收听' in current:
        tap('从头开始')
        tap('重新开始')
    else:
        tap('进入广播站')


def play(opening, hallway, final, ending, capture_stage=False):
    start_new()
    advance_until(CHOICE_TAG)
    tap(opening)
    if capture_stage:
        advance_until('我听说你把那盘带子翻出来了。')
        capture('p0-right-speaker')
    advance_until(CHOICE_TAG)
    tap(hallway)
    if capture_stage:
        advance_until('actor-xu')
        advance_until(CHOICE_TAG)
        capture('p0-dual-stage')
    advance_until(CHOICE_TAG)
    tap(final)
    advance_until(ending)
    capture(f'ending-{ending[:2]}')
    log(f'{opening} → {hallway} → {final} → {ending}')


hdc('shell', 'aa', 'force-stop', bundle)
launch()
advance_until(HOME_TITLE)
assert '本地存档暂时不可用，本轮进度不会被保存。' not in texts()
capture('home')
start_new()
if args.screen:
    capture('narration')
    advance_until(CHOICE_TAG)
    left, top, right, bottom = bounds_of(find('dialogue-bubble'))
    assert (left, right) == (52, round(int(args.screen.split('x')[0]) * 3.25) - 52)
    assert bottom - top <= 208 * 3.25
    cards = [bounds_of(find('choice-' + key)) for key in ['listen', 'timeline', 'ask']]
    assert all(previous[3] <= following[1] for previous, following in zip(cards, cards[1:]))
    assert cards[-1][3] <= top
    capture('actions')
    tap('choice-ask')
    advance_until('我听说你把那盘带子翻出来了。')
    capture('right-speaker')
    log(f'{args.screen}: home, narration, cards, dialogue bounds and both speaker sides passed')
    sys.exit(0)
assert not any(node.get('key', '').startswith('actor-') for node in layout())
assert '许舟' not in texts() and '林宁' not in texts()
capture('p0-narration')
advance_until('actor-xu')
main_line = '你来了。这盘带子是六年前最后一次排练的录音，出事以后一直锁在我柜子里。'
# Let the main line finish typing, then use the actor without advancing it.
time.sleep(2.2)
assert main_line in texts()
assert not any(node.get('key') == 'actor-ning' for node in layout())
capture('p0-speaker')
for aside in ['你先看节目单，我把卷带机的电重新接上。', '窗边那张纸有点湿，拿起来时别把角扯掉。', '……']:
    tap('actor-xu')
    assert aside in texts() and '轻点返回对白' in texts()
    if aside.startswith('你先看'):
        capture('p0-aside')
    tap('dismiss-aside')
    assert main_line in texts()
tap('actor-xu', 'longClick')
assert '何时会改变做法' in texts() and '轻点返回对白' not in texts()
capture('p0-role')
tap('关闭')
assert main_line in texts()
tap('设置')
assert '播放设置' in texts() and '开启自动播放' in texts()
tap('关闭')
assert main_line in texts()
tap('记录')
assert '对白记录' in texts() and '你先看节目单，我把卷带机的电重新接上。' not in texts()
tap('关闭')
assert main_line in texts()
# Restart immediately after the interactions. The saved line must be unchanged.
hdc('shell', 'aa', 'force-stop', bundle)
launch()
tap('继续收听')
time.sleep(2.2)
assert main_line in texts()
log('p0: narration, absent actor, two asides and fallback, long press, settings, log, and resume passed')
advance_until(CHOICE_TAG)
capture('p0-actions')
play('先问一句：她愿意吗', '先问她希望你怎么办', '请林宁自己说', '把自己的声音留下',
     capture_stage=True)

# Kill mid-reaction and confirm the save returns to the same line.
start_new()
advance_until(CHOICE_TAG)
tap('先核对时间轴')
advance_until('你的决定')
tap('先问她希望你怎么办')
advance_until('你的决定')
tap('请林宁自己说')
advance_until('如果我讲到一半，停下来呢？')
before = hdc('shell', 'pidof', bundle)
assert before, 'Application process missing before stop'
hdc('shell', 'aa', 'force-stop', bundle)
assert not hdc('shell', 'pidof', bundle), 'Application process remained after stop'
capture('stopped')
launch()
tap('继续收听')
advance_until('如果我讲到一半，停下来呢？')
capture('resume')
log(f'killed PID {before}, restarted into the same line, new PID {hdc("shell", "pidof", bundle)}')

play('先听完整盘带子', '坦白你听见了什么', '让许舟把录音放出去', '所有人都听见了')
tap('回到首页')
play('先核对时间轴', '坦白你听见了什么', '只播核对过的两行', '把余下的事留在档案袋里')

(out / 'emulator-results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8', newline='\n')
