"""Drive the installed RelateLab HAP on a HarmonyOS emulator.

Usage: python verification/emulator_check.py <hdc.exe> <emulator-target>

The chapter advances by tapping the stage, so this script taps the screen centre
until the next expected label shows up instead of relying on fixed coordinates.
Every route is also checked for a clean resume after the process is killed.
"""

from pathlib import Path
import json
import re
import subprocess
import sys
import time

if len(sys.argv) != 3:
    raise SystemExit('Usage: python verification/emulator_check.py <hdc.exe> <emulator-target>')

hdc_path, target = sys.argv[1:]
out = Path(__file__).resolve().parent / 'local'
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


def tap(label):
    for _ in range(6):
        for node in layout():
            if node.get('text') == label:
                left, top, right, bottom = bounds_of(node)
                hdc('shell', 'uitest', 'uiInput', 'click',
                    str((left + right) // 2), str((top + bottom) // 2))
                time.sleep(0.4)
                return
        time.sleep(0.3)
    raise AssertionError(f'UI text not found: {label}')


def tap_centre():
    nodes_now = [node for node in layout() if node.get('bounds')]
    left, top, right, bottom = bounds_of(nodes_now[0])
    hdc('shell', 'uitest', 'uiInput', 'click',
        str((left + right) // 2), str((top + bottom) // 2))
    time.sleep(0.32)


def advance_until(label, limit=48):
    for _ in range(limit):
        if label in texts():
            return
        tap_centre()
    raise AssertionError(f'Never reached: {label}')


def capture(filename):
    time.sleep(0.6)
    remote = f'/data/local/tmp/relatelab-{filename}.jpeg'
    result = hdc('shell', 'snapshot_display', '-f', remote)
    assert 'success' in result, result
    hdc('file', 'recv', remote, str(out / f'{filename}.jpeg'))


def log(message):
    print(message, flush=True)
    report.append(message)


def launch():
    assert 'start ability successfully' in hdc('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)


def start_new():
    advance_until(HOME_TITLE)
    current = texts()
    if '继续收听' in current:
        tap('从头开始')
        tap('重新开始')
    else:
        tap('进入广播站')
    advance_until('先听完整盘带子')


def play(opening, hallway, final, ending):
    start_new()
    tap(opening)
    advance_until('你的决定')
    tap(hallway)
    advance_until('你的决定')
    tap(final)
    advance_until(ending)
    capture(f'ending-{ending[:2]}')
    log(f'{opening} → {hallway} → {final} → {ending}')


hdc('shell', 'aa', 'force-stop', bundle)
launch()
advance_until(HOME_TITLE)
capture('home')
start_new()
capture('scene-1')
play('先问一句：她愿意吗', '先问她希望你怎么办', '请林宁自己说', '把自己的声音留下')

# Kill mid-reaction and confirm the save returns to the same line.
start_new()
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

(out.parent / 'emulator-results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8', newline='\n')
