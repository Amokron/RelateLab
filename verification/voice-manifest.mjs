import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { registerHooks, stripTypeScriptTypes } from 'node:module';

// Reuse the exact modules the HAP runs, so audio ids cannot drift from Game.voiceKey.
registerHooks({
  resolve(specifier, context, next) {
    if (specifier.startsWith('.') && context.parentURL?.endsWith('.ets')) {
      return { url: new URL(specifier + '.ets', context.parentURL).href, shortCircuit: true };
    }
    return next(specifier, context);
  },
  load(url, context, next) {
    if (url.endsWith('.ets')) {
      return {
        format: 'module',
        source: stripTypeScriptTypes(readFileSync(new URL(url), 'utf8')),
        shortCircuit: true
      };
    }
    return next(url, context);
  }
});

const { sceneFor } = await import('../entry/src/main/ets/game/Story.ets');
const { newGame, currentLine, voiceKey, advance, canChoose, choose } =
  await import('../entry/src/main/ets/game/Game.ets');

const entries = new Map();
const routeTotals = [];

function collect(state, count = 0, chars = 0) {
  const line = currentLine(state);
  const key = voiceKey(state);
  const scene = sceneFor(state.node);
  const item = { key, speaker: line.speaker, text: line.text, expression: line.expression, scene: scene.title };
  const prior = entries.get(key);
  if (prior && (prior.text !== line.text || prior.speaker !== line.speaker)) {
    throw new Error('Audio key reused for different lines: ' + key);
  }
  entries.set(key, item);
  if (canChoose(state)) {
    for (const choice of scene.choices) {
      collect(choose(state, choice.id), count + 1, chars + line.text.length);
    }
    return;
  }
  const next = advance(state);
  if (next.node === state.node && next.line === state.line) {
    routeTotals.push({ count: count + 1, chars: chars + line.text.length });
  } else {
    collect(next, count + 1, chars + line.text.length);
  }
}

collect(newGame());
const all = [...entries.values()];
const spoken = all.filter((item) => item.speaker !== 'narration')
  .map(({ key, speaker, text }) => ({ key, speaker, text }))
  .sort((a, b) => a.key.localeCompare(b.key));
writeFileSync(new URL('./voice-lines.json', import.meta.url), JSON.stringify(spoken, null, 2) + '\n');
console.log(`${spoken.length} character lines and ${all.length - spoken.length} narration cues.`);
console.log(`Per route: ${Math.min(...routeTotals.map((r) => r.count))}–${Math.max(...routeTotals.map((r) => r.count))} lines, ${Math.min(...routeTotals.map((r) => r.chars))}–${Math.max(...routeTotals.map((r) => r.chars))} characters.`);

const output = process.argv[2];
if (output) {
  const roles = [
    { id: 'xu', label: '许舟', direction: '青年男声，熟悉录音设备。开口稍快，遇到反对意见时留一点停顿。',
      sample: '我把那两行留下，你们听听看够不够。' },
    { id: 'ning', label: '林宁', direction: '青年女声，句子有分寸。确认范围时句尾清楚，迟疑处留短停顿。',
      sample: '这里停一下。把三分钟读出来，听众才知道这是两件事。' },
    { id: 'narration', label: '旁白', direction: '平静、近距离。时间和设备术语读清楚，动作之间少量停顿。',
      sample: '节目单记的是话筒静音，值班记录记的是外送中止。' }
  ];
  const directions = {
    neutral: '平实', guarded: '压住情绪，句尾明确', relieved: '放松一点', surprised: '轻微意外',
    hurt: '声音收紧', thinking: '斟酌', warm: '温和', downcast: '低落'
  };
  const headers = [
    '# 《停播前一小时》MiniMax 配音清单', '',
    '每行单独生成。台词一栏可以直接复制，提示和文件名用于导出对照。先各试听一句，选定三种音色后按角色批量处理。', '',
    '如导出为 MP3，接入前可统一转换成单声道 24 kHz PCM WAV。WAV 放入 `entry/src/main/resources/rawfile/voice/`，沿用表内文件名。标为「停顿」的行可沿用静音节拍。统一音色时按全表重录。先补齐缺漏时只处理「待配」行。插话、角色卡和线索卡保持文字呈现。', ''
  ];
  for (const role of roles) {
    const lines = all.filter((item) => item.speaker === role.id);
    headers.push(`## ${role.label}（${lines.length} 项）`, '', role.direction, '',
      `试音句「${role.sample}」`, '', '| 文件名 | 场景 | 状态 | 提示 | 台词 |', '| --- | --- | --- | --- | --- |');
    for (const line of lines) {
      const pause = !/[\p{Letter}\p{Number}]/u.test(line.text);
      const direction = pause ? '停顿' : role.id === 'narration' ? '自然叙述' : directions[line.expression];
      const audio = new URL(`../entry/src/main/resources/rawfile/voice/${line.key}.wav`, import.meta.url);
      const status = existsSync(audio) ? '已有临时音频' : '待配';
      headers.push(`| \`${line.key}.wav\` | ${line.scene} | ${status} | ${direction} | ${line.text} |`);
    }
    headers.push('');
  }
  writeFileSync(output, headers.join('\n'));
  console.log(`MiniMax handoff written with ${all.length} cues.`);
}
