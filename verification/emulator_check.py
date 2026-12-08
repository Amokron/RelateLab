"""Drive the currently installed RelateLab HAP on a dedicated HarmonyOS emulator."""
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


def await_text(label, enabled=False):
    for _ in range(7):
        for node in layout():
            if node.get('text') == label and (not enabled or node.get('enabled') == 'true'):
                return node
        time.sleep(0.35)
    raise AssertionError(f'UI text not found: {label}')


def tap(label):
    node = await_text(label, enabled=True)
    points = [int(value) for value in re.findall(r'\d+', node['bounds'])]
    left, top, right, bottom = points
    hdc('shell', 'uitest', 'uiInput', 'click', str((left + right) // 2), str((top + bottom) // 2))
    time.sleep(0.33)


def capture(filename):
    time.sleep(0.5)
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
    await_text('停播前一小时')
    if any(node.get('text') == '继续游戏' for node in layout()):
        tap('开始新游戏')
        tap('重新开始')
    else:
        tap('进入广播站')
    await_text('磁带倒回六年前')


def chapter_route(hall_choice, ending, stop_midway=False):
    tap('和许舟一起核对录音时间')
    tap('继续')
    await_text('门外的十分钟')
    tap(hall_choice)
    if stop_midway:
        before = hdc('shell', 'pidof', bundle)
        assert before, 'Application process missing before stop'
        result = hdc('shell', 'aa', 'force-stop', bundle)
        after = hdc('shell', 'pidof', bundle)
        assert not after, f'Application process remained after stop: {after} ({result})'
        capture('stopped')
        log('确认结束旧进程 PID ' + before)
        launch()
        await_text('继续游戏', enabled=True)
        capture('resume-home')
        tap('继续游戏')
        await_text('红灯亮起之前')
        await_text('林宁的回应')
        capture('resume-scene')
        log('重启后恢复第三幕和上一轮人物回应，新进程 PID ' + hdc('shell', 'pidof', bundle))
    else:
        tap('继续')
        await_text('红灯亮起之前')
    tap('邀请林宁亲自说明当晚发生了什么')
    response = ['林宁把椅子往话筒前拖近了一点。“这次我自己说。”',
                '林宁合上旧录音盒。“我可以确认文字。今晚请你们代读。”']
    await_text(response[0 if stop_midway else 1])
    capture('reaction-voice' if stop_midway else 'reaction-statement')
    tap('继续')
    await_text(ending)
    capture('ending-voice' if stop_midway else 'ending-statement')
    log(f'{hall_choice} → 相同选项「邀请林宁亲自说明当晚发生了什么」 → {ending}')


hdc('shell', 'aa', 'force-stop', bundle)
launch()
await_text('停播前一小时')
capture('home-ready')
start_new()
capture('scene-recording')
chapter_route('和林宁核对片段，只发她同意的内容', '把自己的声音留下', stop_midway=True)
tap('返回首页')
start_new()
chapter_route('先把原录音发到站内群，尽快请大家核对', '把余下的事留在档案袋里')
(out.parent / 'emulator-results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8', newline='\n')
