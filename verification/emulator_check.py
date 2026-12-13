"""Drive the installed RelateLab HAP on a HarmonyOS emulator.

Usage: python verification/emulator_check.py <hdc.exe> <emulator-target> [--screen WIDTHxHEIGHT | --stage | --content]

Use a disposable test install; this script starts new games and overwrites progress.
Pass --bundle for an isolated build with its own application ID.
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
parser.add_argument('--bundle', default='com.amokron.relatelab',
                    help='Bundle of the test build, e.g. com.amokron.relatelab.qa.')
mode = parser.add_mutually_exclusive_group()
mode.add_argument('--screen', choices=['360x780', '412x915'],
                  help='Capture a shorter layout check on a device configured to this size in vp.')
mode.add_argument('--stage', action='store_true', help='Check portrait and background transitions.')
mode.add_argument('--course', action='store_true', help='Compare the two invites, test recovery and unlock three endings.')
mode.add_argument('--content', action='store_true', help='Check the evidence gate and two contrasting endings.')
mode.add_argument('--opening', action='store_true', help='Check the prologue and tutorial document.')
mode.add_argument('--motion', action='store_true', help='Check the stage during rapid advances and overlays.')
mode.add_argument('--props', action='store_true', help='Check evidence paper and the reel-to-reel player.')
mode.add_argument('--orientation', action='store_true', help='Check the landscape layout and return.')
mode.add_argument('--synopsis', action='store_true', help='Check synopsis playback flow on a fresh test installation.')
args = parser.parse_args()
hdc_path, target = args.hdc_path, args.target
out = Path(__file__).resolve().parent / 'local'
if args.screen:
    out = out / args.screen
elif args.stage:
    out = out / 'stage'
elif args.course:
    out = out / 'course'
elif args.content:
    out = out / 'expanded'
elif args.opening:
    out = out / 'opening'
elif args.motion:
    out = out / 'motion'
elif args.props:
    out = out / 'props'
elif args.orientation:
    out = out / 'orientation'
elif args.synopsis:
    out = out / 'synopsis'
out.mkdir(parents=True, exist_ok=True)
report = []
bundle = args.bundle
if not re.fullmatch(r'com\.amokron\.relatelab(?:\.[a-zA-Z][a-zA-Z0-9_]*)?', bundle):
    parser.error('Expected a RelateLab test bundle')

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


def tap_node(node, gesture='click', vertical_fraction=0.5):
    left, top, right, bottom = bounds_of(node)
    hdc('shell', 'uitest', 'uiInput', gesture,
        str((left + right) // 2), str(top + round((bottom - top) * vertical_fraction)))
    time.sleep(0.35)


def advance_until(label, limit=90, prefix=False):
    for _ in range(limit):
        current = layout()
        if any(label == node.get('key') or label == node.get('text') or
               (prefix and node.get('text', '').startswith(label)) for node in current):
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
    if any(node.get('key') == 'opening-skip' for node in layout()):
        tap('opening-skip')
    if any(node.get('key') == 'synopsis-skip' for node in layout()):
        tap('synopsis-skip')
    find('opening-hook')
    assert any('22:00 断电' == text for text in texts())
    if args.opening:
        capture('briefing')
    tap('accept-briefing')
    if not args.opening and not args.orientation:
        finish_prologue()


def finish_prologue():
    advance_until('evidence-handover')
    tap('evidence-handover')
    tap('返回核对')
    advance_until('第一幕 · 录音室 21:00')


def check_synopsis():
    manifest = json.loads(Path(__file__).with_name('voice-lines.json').read_text(encoding='utf-8'))
    lines = [row['text'] for row in manifest if row['key'].startswith('synopsis_')]
    assert len(lines) == 7

    def read_all():
        for line in lines:
            assert find('synopsis-text')['text'] == line
            tap('synopsis')

    tap('进入广播站')
    find('opening-video')
    tap('opening-pause')
    find('播放')
    capture('film-paused')
    tap('opening-pause')
    find('暂停')
    tap('opening-skip')
    find('opening-briefing')
    tap('返回首页')
    tap('open-synopsis')
    assert find('synopsis-text')['text'] == lines[0]
    tap('synopsis')
    assert find('synopsis-text')['text'] == lines[1]
    hdc('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
    assert find('synopsis-text')['text'] == lines[0]
    capture('portrait-first')
    read_all()
    find(HOME_TITLE)
    hdc('shell', 'aa', 'force-stop', bundle)
    launch()
    tap('进入广播站')
    find('opening-briefing')
    tap('accept-briefing')
    finish_prologue()
    saved_line = next(row['text'] for row in manifest if row['key'] == 'recording_0')
    find(saved_line)
    hdc('shell', 'aa', 'force-stop', bundle)
    launch()
    tap('继续收听')
    find('第一幕 · 录音室 21:00')
    find(saved_line)
    assert not any(node.get('key') == 'synopsis' for node in layout())
    tap('‹  返回')
    tap('open-synopsis')
    hdc('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
    find(HOME_TITLE)
    tap('open-synopsis')
    read_all()
    find(HOME_TITLE)
    tap('切换横屏')
    find('切换竖屏')
    tap('open-opening')
    find('opening-video')
    capture('film-landscape')
    tap('opening-skip')
    find(HOME_TITLE)
    tap('open-synopsis')
    for line in lines[:-1]:
        assert find('synopsis-text')['text'] == line
        tap('synopsis')
    assert find('synopsis-text')['text'] == lines[-1]
    find('轻点继续')
    left, top, right, bottom = bounds_of(find('synopsis'))
    assert right - left > bottom - top
    capture('landscape-last')
    tap('synopsis-skip')
    find(HOME_TITLE)
    tap('切换竖屏')
    find('切换横屏')
    log('Synopsis: seven cards, back, persistent read state, direct resume and landscape replay passed.')
    (out / 'results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8')


def stage_slots(*actors):
    current = layout()
    keys = [node.get('key', '') for node in current]
    assert keys.count('scene-background') == 1
    assert sorted(key for key in keys if key.startswith('portrait-')) == [
        'portrait-' + actor for actor in sorted(actors)
    ]
    return {node['key']: bounds_of(node) for node in current
            if node.get('key', '').startswith('actor-')}


def capture_after_advance(filename, rapid_taps=1, delay=0):
    left, top, right, bottom = bounds_of(find('dialogue-next'))
    tap_command = f'uitest uiInput click {(left + right) // 2} {(top + bottom) // 2}'
    remote = f'/data/local/tmp/relatelab-{filename}.jpeg'
    commands = [tap_command] * rapid_taps
    if delay:
        commands.append(f'sleep {delay}')
    commands.append(f'snapshot_display -f {remote}')
    result = hdc('shell', '; '.join(commands))
    assert 'success' in result, result
    hdc('file', 'recv', remote, str(out / f'{filename}.jpeg'))


def check_stage():
    assert not stage_slots()
    advance_until('actor-xu')
    find('你来了。这盘带子是六年前最后一次排练的录音。')
    advance_until('每届都在交接册上', prefix=True)
    find('每届都在交接册上抄同一句话。')
    original = stage_slots('xu')
    capture('portrait-before')
    capture_after_advance('portrait-changing', delay=0.055)
    find('留言板到现在还说，那晚是林宁自己把整段节目掐了。')
    assert stage_slots('xu') == original
    capture('portrait-after')
    advance_until(CHOICE_TAG)
    tap('choice-ask')
    advance_until('手机亮了一下', prefix=True)
    find('手机亮了一下，回复只有五个字：到窗边来说。')
    capture_after_advance('scene-changing')
    find('走廊尽头的窗打不开。林宁站在那儿，替你扶住窗框。')
    hallway = stage_slots('ning')
    assert set(hallway) == {'actor-ning'}
    capture('scene-after')

    advance_until(CHOICE_TAG)
    tap('choice-scope')
    verify_evidence('keep')
    find('stage-cue-mark')
    capture('cue-mark')
    advance_until('能确认的都在这两行', prefix=True)
    find('能确认的都在这两行里了。')
    studio = stage_slots('xu', 'ning')
    assert studio['actor-xu'][2] == studio['actor-ning'][0]
    assert hallway['actor-ning'][0] < studio['actor-ning'][0] < hallway['actor-ning'][2]
    capture('xu-speaking')
    advance_until('我知道。我只想知道', prefix=True)
    find('我知道。我只想知道，剩下的空白谁来填。')
    assert stage_slots('xu', 'ning') == studio
    capture('ning-speaking')
    capture_after_advance('rapid-switch', rapid_taps=4)
    advance_until('stage-cue-fader')
    capture('cue-fader')
    advance_until(CHOICE_TAG)
    assert stage_slots('xu', 'ning') == studio
    # The bottom part of the actor's target sits behind the action cards at this point.
    tap_node(find('actor-ning'), vertical_fraction=0.2)
    assert '轻点返回对白' in texts()
    tap('dismiss-aside')
    assert CHOICE_TAG in texts()
    tap('choice-invite')
    advance_until('stage-cue-lamp-on')
    capture('cue-lamp-on')
    advance_until('stage-cue-lamp-off')
    capture('cue-lamp-off')
    advance_until('把自己的声音留下')
    log('Stage checks passed: single portrait per actor, single background, fixed slots, '
        'rapid advance, actor tap, four stage cues and reachable ending.')
    (out / 'results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8')


def verify_evidence(review, check_gate=False):
    advance_until('evidence-program')
    if check_gate:
        tap('dialogue-next')
        assert '先查看两份记录' in texts()
    tap('evidence-program')
    if check_gate:
        assert {'21:49', '21:51', '林宁'}.issubset(texts())
        capture('program')
    tap('返回核对')
    if check_gate:
        tap('dialogue-next')
        assert '先查看两份记录' in texts()
        hdc('shell', 'aa', 'force-stop', bundle)
        launch()
        tap('继续收听')
        advance_until('evidence-program')
        assert '先查看两份记录' in texts()
        tap('evidence-program')
        tap('返回核对')
    tap('evidence-control')
    if check_gate:
        assert {'21:52', '值班员', '外送中止，本地录音继续'}.issubset(texts())
        capture('control')
    tap('返回核对')
    advance_until('choice-' + review)
    if check_gate:
        capture('review-choices')
    tap('choice-' + review)


def play(opening, hallway, final, ending, capture_stage=False, review='keep', check_gate=False):
    start_new()
    advance_until(CHOICE_TAG)
    tap(opening)
    if capture_stage:
        advance_until('我听说你把那盘带子翻出来了。')
        capture('p0-right-speaker')
    advance_until(CHOICE_TAG)
    tap(hallway)
    verify_evidence(review, check_gate)
    if capture_stage:
        advance_until('actor-xu')
        advance_until(CHOICE_TAG)
        capture('p0-dual-stage')
    advance_until(CHOICE_TAG)
    tap(final)
    advance_until(ending)
    capture(f'ending-{ending[:2]}')
    log(f'{opening} → {hallway} → {review} → {final} → {ending}')


def course_check():
    """Show the same invite with only one earlier decision changed."""
    for review, ending in [('agree', '把自己的声音留下'), ('keep', '把余下的事留在档案袋里')]:
        start_new()
        advance_until('choice-ask', limit=90)
        tap('choice-ask')
        advance_until('choice-honest', limit=90)
        tap('choice-honest')
        verify_evidence(review, check_gate=review == 'keep')
        advance_until('choice-invite', limit=90)
        stage_slots('xu', 'ning')
        capture(review + '-invite')
        tap('choice-invite')
        line = '如果我讲到一半，停下来呢？'
        find(line)
        if review == 'agree':
            capture('before')
            old = hdc('shell', 'pidof', bundle)
            assert old
            hdc('shell', 'aa', 'force-stop', bundle)
            assert not hdc('shell', 'pidof', bundle)
            launch()
            find('继续收听')
            new = hdc('shell', 'pidof', bundle)
            assert new and old != new
            capture('continue')
            tap('继续收听')
            find(line)  # No advance after restore.
            capture('after')
            log(f'{old} -> {new}: restored {line} without advancing.')
        else:
            advance_until('但不是今晚。')
            capture('decline')
        advance_until(ending, limit=90)
        capture(review + '-ending')
        log(f'ask/honest/{review}/invite -> {ending}')
    start_new()
    advance_until('choice-listen', limit=90)
    tap('choice-listen')
    advance_until('choice-honest', limit=90)
    tap('choice-honest')
    verify_evidence('keep')
    advance_until('choice-air', limit=90)
    tap('choice-air')
    advance_until('所有人都听见了', limit=90)
    capture('aired')
    tap('回到首页')
    find('结局 3 / 3')
    capture('collected')
    log('listen/honest/keep/air -> 所有人都听见了. Collection 3/3.')
    (out / 'results.txt').write_text(chr(10).join(report) + chr(10), encoding='utf-8')


hdc('shell', 'aa', 'force-stop', bundle)
launch()
advance_until(HOME_TITLE)
assert '本地存档暂时不可用，本轮进度不会被保存。' not in texts()
if not args.stage:
    capture('home')
if args.course:
    course_check()
    sys.exit(0)
if args.synopsis:
    check_synopsis()
    sys.exit(0)
start_new()
if args.orientation:
    find('序章 · 广播站门口 20:47')
    tap('设置')
    tap('切换横屏')
    for _ in range(8):
        left, top, right, bottom = bounds_of(find('scene-background'))
        if right - left > bottom - top:
            break
        time.sleep(0.3)
    else:
        raise AssertionError('Stage did not rotate to landscape')
    find('序章 · 广播站门口 20:47')
    capture('wide-prologue')
    finish_prologue()
    advance_until('wide-choices')
    bubble = bounds_of(find('dialogue-bubble'))
    actions = [bounds_of(find('choice-' + key)) for key in ('listen', 'timeline', 'ask')]
    assert all(bubble[2] <= item[0] and item[3] <= bottom for item in actions)
    capture('wide-choices')
    tap('tape-open')
    find('tape-deck')
    capture('wide-tape')
    tap('tape-close')
    tap('设置')
    tap('返回竖屏')
    find('第一幕 · 录音室 21:00')
    find('从哪儿开始？你定。')
    assert not any(node.get('key') == 'wide-choices' for node in layout())
    capture('portrait-restored')
    log('Landscape prologue, choice layout, tape controls and return to the same line in portrait passed.')
    (out / 'results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8')
    sys.exit(0)
if args.props:
    tap('tape-open')
    find('还没有可回听的片段')
    find('atmosphere-paused')
    tap('tape-close')
    advance_until('choice-listen')
    tap('choice-listen')
    advance_until('你记下计数器', prefix=True)
    tap('tape-open')
    tap('tape-play')
    find('暂停')
    time.sleep(1.6)
    assert find('tape-counter')['text'] != '00:00'
    capture('playing')
    tap('tape-stop')
    stopped = find('tape-counter')['text']
    time.sleep(0.5)
    assert find('tape-counter')['text'] == stopped
    tap('tape-rewind')
    find('00:00')
    tap('tape-close')
    assert 'tape-deck' not in [node.get('key') for node in layout()]
    find('atmosphere-running')
    advance_until('choice-scope')
    tap('choice-scope')
    verify_evidence('keep', check_gate=True)
    log('Tape unlock, playback, counter, stop and rewind passed. Both papers, overlay pause and restart gate passed.')
    (out / 'results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8')
    sys.exit(0)
if args.motion:
    advance_until('actor-xu')
    original = stage_slots('xu')
    capture('stage')
    capture_after_advance('five-taps', rapid_taps=5)
    assert stage_slots('xu') == original
    tap('设置')
    find('atmosphere-paused')
    capture('settings')
    tap('关闭')
    find('atmosphere-running')
    time.sleep(30)
    assert stage_slots('xu') == original
    tap('记录')
    find('atmosphere-paused')
    tap('关闭')
    find('atmosphere-running')
    log('Stage stayed responsive after 30 seconds; five taps and overlay pause/resume passed.')
    (out / 'results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8')
    sys.exit(0)
if args.opening:
    find('序章 · 广播站门口 20:47')
    capture('prologue')
    advance_until('actor-introduction')
    capture('introduction')
    advance_until('evidence-handover')
    tap('dialogue-next')
    assert '先翻开交接册' in texts()
    tap('evidence-handover')
    assert any('22:00' in text and '签名' in text for text in texts())
    capture('handover')
    tap('返回核对')
    advance_until('第一幕 · 录音室 21:00')
    capture('first-act')
    log('Opening checks passed: prologue, timed introduction, tutorial document and Act I.')
    (out / 'results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8')
    sys.exit(0)
if args.content:
    play('先问一句：她愿意吗', '坦白你听见了什么', '请林宁自己说', '把自己的声音留下',
         review='agree', check_gate=True)
    play('先问一句：她愿意吗', '坦白你听见了什么', '请林宁自己说', '把余下的事留在档案袋里')
    (out / 'results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8')
    sys.exit(0)
if args.stage:
    check_stage()
    sys.exit(0)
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
main_line = '你来了。这盘带子是六年前最后一次排练的录音。'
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
verify_evidence('keep')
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
# Do not advance: a restore to an earlier line must fail this check.
find('如果我讲到一半，停下来呢？')
capture('resume')
log(f'killed PID {before}, restarted into the same line, new PID {hdc("shell", "pidof", bundle)}')

play('先听完整盘带子', '坦白你听见了什么', '让许舟把录音放出去', '所有人都听见了')
tap('回到首页')
play('先核对时间轴', '坦白你听见了什么', '只播核对过的两行', '把余下的事留在档案袋里')

(out / 'emulator-results.txt').write_text('\n'.join(report) + '\n', encoding='utf-8', newline='\n')
