import { readFileSync, writeFileSync } from 'node:fs';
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

const { sceneFor, reactionFor, inviteDeclined } = await import('../entry/src/main/ets/game/Story.ets');

const nodes = ['recording', 'hall', 'studio', 'voice', 'statement', 'aired'];
const lines = [];
const seen = new Set();

function push(key, speaker, text) {
  if (speaker === 'narration' || seen.has(key)) {
    return;
  }
  seen.add(key);
  lines.push({ key, speaker, text });
}

for (const node of nodes) {
  const scene = sceneFor(node);
  scene.lines.forEach((line, index) => push(`${node}_${index}`, line.speaker, line.text));
  for (const choice of scene.choices) {
    reactionFor(node, choice.id).forEach((line, index) =>
      push(`${node}_${choice.id}_${index}`, line.speaker, line.text));
    if (node === 'studio' && choice.id === 'invite') {
      const base = reactionFor(node, choice.id).length;
      inviteDeclined().forEach((line, index) =>
        push(`${node}_${choice.id}_${base + index}`, line.speaker, line.text));
    }
  }
}

lines.sort((a, b) => a.key.localeCompare(b.key));
writeFileSync(new URL('./voice-lines.json', import.meta.url), JSON.stringify(lines, null, 2) + '\n');
console.log(`${lines.length} spoken lines written to verification/voice-lines.json`);
for (const line of lines) {
  console.log(line.key.padEnd(22), line.speaker.padEnd(4), line.text.slice(0, 26));
}
