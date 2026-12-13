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
const { FACTS } = await import('../entry/src/main/ets/game/Facts.ets');
const { SYNOPSIS } = await import('../entry/src/main/ets/game/Synopsis.ets');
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
const emotions = {
  neutral: '平静', guarded: '压住', relieved: '松开', surprised: '迟疑',
  hurt: '受伤', thinking: '迟疑', warm: '松开', downcast: '退让'
};
const stressWords = ['设备故障', '交接册', '原带', FACTS.micChannel, '直播线路', '停播',
  '节目单', '值班记录', '确认', '签字', '暂停', '钥匙'];
const synopsisLines = SYNOPSIS.map(({ voiceKey, text }) => ({
  key: voiceKey, speaker: 'narration', text, expression: 'neutral', scene: '故事梗概'
}));
const all = [...entries.values(), ...synopsisLines].map((line) => ({
  ...line,
  emotion: emotions[line.expression],
  stress: stressWords.find((word) => line.text.includes(word)) ?? '',
  pause: !/[\p{Letter}\p{Number}]/u.test(line.text)
}));
writeFileSync(new URL('./voice-lines.json', import.meta.url), JSON.stringify(all, null, 2) + '\n');
const narrations = all.filter((item) => item.speaker === 'narration').length;
console.log(`${all.length - narrations} character lines and ${narrations} narration cues.`);
console.log(`Per route: ${Math.min(...routeTotals.map((r) => r.count))}–${Math.max(...routeTotals.map((r) => r.count))} lines, ${Math.min(...routeTotals.map((r) => r.chars))}–${Math.max(...routeTotals.map((r) => r.chars))} characters.`);

const output = process.argv[2] ?? new URL('../docs/VoiceDirection.md', import.meta.url);
{
  const roles = [
    { id: 'xu', label: '许舟', direction: '青年男声，清亮偏薄，语速 0.98。想把事情推进，遇到反对意见留半拍。' },
    { id: 'ning', label: '林宁', direction: '低稳女声，气声少，语速 0.94。先确认范围，决定之后句尾收住。' },
    { id: 'narration', label: '旁白', direction: '中性偏冷，语速 0.90，响度低 1.5 dB。报时间和术语时清楚平稳。' }
  ];
  const directions = {
    平静: '句尾收平', 迟疑: '关键词前短停', 压住: '句尾收住', 松开: '稍放松',
    受伤: '音量收紧', 退让: '句尾落低'
  };
  const headers = [
    '# 《停播前一小时》逐句配音节奏表', '',
    '每行单独生成。台词一栏可以直接复制，提示和文件名用于导出对照。先各试听一句，选定三种音色后按角色批量处理。', '',
    '每个音色用同样的两句试音。每个角色比较三个候选音色，共 18 个试听文件。选定以后再批量出正式文件。', '',
    '读法以逗号约 120 ms、句号约 300 ms、省略号约 500 ms、换行约 200 ms 为准，句间留约 350 ms。每句至多突出表里的一处重音。单句目标 1.2–6 秒。独立停顿为 0.5 秒静音。', '',
    '交付单声道 24 kHz PCM WAV，文件放入 `entry/src/main/resources/rawfile/voice/v4/`。如先导出 MP3，接入前再转换。插话、角色卡和线索卡保持文字呈现。', ''
  ];
  for (const role of roles) {
    const lines = all.filter((item) => item.speaker === role.id);
    const neutral = lines.find((line) => !line.pause && line.emotion === '平静');
    const expressive = role.id === 'narration' ? lines.find((line) => line.key.startsWith('aired_') && !line.pause) :
      lines.find((line) => !line.pause && line.emotion === '受伤');
    headers.push(`## ${role.label}（${lines.length} 项）`, '', role.direction, '',
      `试音一 \`${neutral.key}\`「${neutral.text}」`, '',
      `试音二 \`${expressive.key}\`「${expressive.text}」`, '',
      '| 文件名 | 场景 | 情绪 | 重音 | 备注 | 台词 |', '| --- | --- | --- | --- | --- | --- |');
    for (const line of lines) {
      const direction = line.pause ? '留半秒静音' : directions[line.emotion];
      const audio = new URL(`../entry/src/main/resources/rawfile/voice/v4/${line.key}.wav`, import.meta.url);
      const status = existsSync(audio) ? '已有临时音频' : '待配';
      headers.push(`| \`${line.key}.wav\` | ${line.scene} | ${line.emotion} | ${line.stress || '—'} | ${direction} · ${status} | ${line.text} |`);
    }
    headers.push('');
  }
  writeFileSync(output, headers.join('\n'));
  console.log(`MiniMax handoff written with ${all.length} cues.`);
}
