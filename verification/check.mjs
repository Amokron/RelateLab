import { strict as assert } from 'node:assert';
import { existsSync, readFileSync } from 'node:fs';
import { registerHooks, stripTypeScriptTypes } from 'node:module';

// Run the same pure ArkTS modules used by the HAP. DevEco compiles the ArkUI and Ability modules.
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

const { initialRelation, isUnit, RESERVED, updateRelation, WARM } =
  await import('../entry/src/main/ets/game/Relationship.ets');
const {
  advance, allowsVoice, canChoose, choose, currentLine, decodeSave, endingId,
  isLastLine, linesFor, logFor, newGame, nextNode, voiceKey
} = await import('../entry/src/main/ets/game/Game.ets');
const { ASIDES, asideAt, sceneFor, choiceFor, isEnding } = await import('../entry/src/main/ets/game/Story.ets');
const { actorPresent, emotionSymbol, expressionAsset, notesFor } =
  await import('../entry/src/main/ets/game/Performance.ets');
const reference = JSON.parse(readFileSync(new URL('./python-reference.json', import.meta.url), 'utf8'));

for (const { personality, event, expected } of reference) {
  const initial = initialRelation();
  const { next, delta } = updateRelation(initial, personality === 'warm' ? WARM : RESERVED, event);
  for (const field of ['trust', 'disclosure', 'boundary']) {
    assert.ok(Math.abs(next[field] - expected[field]) < 1e-12, field);
    assert.ok(Math.abs(initial[field] + delta[field] - next[field]) < 1e-12, field);
  }
  console.log('Python', personality.padEnd(8), event.kind.padEnd(18), event.intensity,
    'expected', JSON.stringify(expected), 'actual', JSON.stringify(next));
}

function play(plan) {
  let state = newGame();
  const trace = [state];
  for (;;) {
    if (isEnding(state.node) && isLastLine(state)) {
      return { state, trace };
    }
    if (canChoose(state)) {
      const id = plan[state.node];
      assert.ok(id !== undefined, `no choice planned for ${state.node}`);
      assert.ok(choiceFor(state.node, id) !== undefined, `unknown choice ${id}`);
      state = choose(state, id);
      trace.push(state);
      continue;
    }
    const next = advance(state);
    if (next.node === state.node && next.line === state.line) {
      return { state, trace };
    }
    state = next;
    trace.push(state);
  }
}

const OPENINGS = ['listen', 'timeline', 'ask'];
const HALLWAYS = ['honest', 'scope', 'push'];
const FINALS = ['air', 'read', 'invite'];
const portraits = new Map([
  ['neutral', 'neutral'], ['guarded', 'guarded'], ['relieved', 'relieved'],
  ['surprised', 'guarded'], ['hurt', 'guarded'], ['thinking', 'neutral'],
  ['warm', 'relieved'], ['downcast', 'guarded']
]);
const asideLines = new Set();
for (const node of ['recording', 'hall', 'studio']) {
  for (const speaker of ['xu', 'ning']) {
    assert.equal(ASIDES.filter((entry) => entry.node === node && entry.speaker === speaker).length, 1);
    for (const index of [0, 1]) {
      const text = asideAt(node, speaker, index);
      assert.notEqual(text, '……');
      asideLines.add(text);
    }
    assert.equal(asideAt(node, speaker, 2), '……');
  }
}
assert.equal(asideLines.size, 12);
assert.equal(asideAt('voice', 'xu', 0), '……');
assert.equal(actorPresent('recording', 1, 'xu'), false);
assert.equal(actorPresent('recording', 2, 'xu'), true);
assert.equal(actorPresent('recording', 2, 'ning'), false);
assert.equal(actorPresent('hall', 0, 'xu'), false);
assert.equal(actorPresent('hall', 0, 'ning'), true);
assert.equal(actorPresent('studio', 0, 'xu'), true);
assert.equal(actorPresent('studio', 0, 'ning'), true);
assert.ok(!notesFor('hall', 0, 'ning').boundary.includes('后半段'));
assert.ok(notesFor('hall', 3, 'ning').boundary.includes('后半段'));
for (const speaker of ['xu', 'ning']) {
  for (const [expression, fallback] of portraits) {
    const expected = speaker + '_' + fallback + '.png';
    assert.equal(expressionAsset(speaker, expression, []), expected);
    assert.ok(existsSync(new URL('../entry/src/main/resources/rawfile/' + expected, import.meta.url)));
    const added = speaker + '_' + expression + '.png';
    assert.equal(expressionAsset(speaker, expression, [added]), added);
  }
}
assert.deepEqual(['surprised', 'hurt', 'thinking', 'downcast', 'warm'].map(emotionSymbol),
  ['!', '?', '…', '↓', '']);
console.log('Stage checks passed: 12 asides, actor availability, portrait fallback and emotion symbols.');

const byEnding = { voice: [], statement: [], aired: [] };
let routes = 0;
let savePoints = 0;

for (const opening of OPENINGS) {
  for (const hallway of HALLWAYS) {
    for (const final of FINALS) {
      routes++;
      const plan = { recording: opening, hall: hallway, studio: final };
      const { state, trace } = play(plan);
      assert.equal(state.history.length, 3);
      assert.equal(endingId(state), state.node);
      assert.equal(state.node, nextNode({ ...state, node: 'studio', line: 0 }));
      byEnding[state.node].push([opening, hallway, final].join('/'));

      for (const step of trace) {
        const line = currentLine(step);
        assert.ok(portraits.has(line.expression), 'Invalid expression at ' + voiceKey(step));
        if (line.speaker !== 'narration') {
          assert.ok(actorPresent(step.node, step.line, line.speaker), 'Speaker missing at ' + voiceKey(step));
        }
        const restored = decodeSave(JSON.stringify(step));
        assert.deepEqual(restored, step);
        assert.equal(voiceKey(restored), voiceKey(step));
        savePoints++;
      }
      const log = logFor(state);
      assert.ok(log.length > 20, `log too short: ${log.length}`);
      assert.ok(log.every((entry) => entry.text.length > 0));
    }
  }
}

for (const ending of ['voice', 'statement', 'aired']) {
  assert.ok(byEnding[ending].length > 0, `ending ${ending} is unreachable`);
  console.log('Reachable', ending.padEnd(10), byEnding[ending].length, 'routes:', byEnding[ending].join('  '));
}
assert.equal(routes, 27);
console.log(`All ${routes} routes and ${savePoints} save restore points passed.`);

// The best ending must require boundary respect, not just high trust.
assert.ok(byEnding.voice.includes('ask/scope/invite'));
assert.ok(byEnding.voice.includes('listen/scope/invite'));
assert.ok(!byEnding.voice.includes('timeline/honest/invite'));
assert.ok(byEnding.aired.includes('listen/honest/air'));
console.log('The voice ending needs boundary respect on top of trust.');

// Choices are only accepted exactly where the script opens them.
const opening = play({ recording: 'ask', hall: 'scope', studio: 'invite' }).trace[0];
assert.throws(() => choose(opening, 'ask'));
assert.equal(canChoose(opening), false);
let atFirstChoice = newGame();
while (!canChoose(atFirstChoice)) {
  atFirstChoice = advance(atFirstChoice);
}
assert.equal(currentLine(atFirstChoice).speaker, 'xu');
assert.equal(atFirstChoice.line, sceneFor('recording').lines.length - 1);
const unchanged = JSON.stringify(atFirstChoice);
assert.throws(() => choose(atFirstChoice, 'air'));
assert.equal(JSON.stringify(atFirstChoice), unchanged);

// Voice ids are unique per spoken line, and narration never asks for audio.
const keys = new Set();
const seen = new Map();
for (const opening of OPENINGS) {
  for (const hallway of HALLWAYS) {
    for (const final of FINALS) {
      const { trace } = play({ recording: opening, hall: hallway, studio: final });
      for (const step of trace) {
        const line = currentLine(step);
        if (line.speaker === 'narration') {
          continue;
        }
        const key = voiceKey(step);
        const prior = seen.get(key);
        if (prior !== undefined) {
          assert.equal(prior, line.text, `voice id ${key} used for two different lines`);
        }
        seen.set(key, line.text);
        keys.add(key);
      }
    }
  }
}
assert.equal(keys.size, seen.size);
console.log(`Voice ids: ${keys.size} unique lines across every route.`);

// Thresholds must be exact: the voice ending sits one epsilon above the reserved starting point.
assert.equal(allowsVoice({ trust: 0.256, disclosure: 0, boundary: 0.1535 }), true);
assert.equal(allowsVoice({ trust: 0.2559, disclosure: 0, boundary: 0.1535 }), false);
assert.equal(allowsVoice({ trust: 0.256, disclosure: 0, boundary: 0.1534 }), false);
for (const start of [0, Number.EPSILON, 1 - Number.EPSILON, 1]) {
  const state = { trust: start, disclosure: start, boundary: start };
  for (const kind of ['support', 'boundary_respect', 'boundary_violation']) {
    assert.ok(Object.values(updateRelation(state, RESERVED, { kind, intensity: 1, severity: 1 }).next)
      .every(isUnit));
  }
}
console.log('Bounds at 0 / 1 and exact branch thresholds passed.');

// Declining the invite keeps the same reaction but adds two honest lines.
const studioBase = sceneFor('studio').lines.length;
const declinedTrace = play({ recording: 'timeline', hall: 'honest', studio: 'invite' }).trace;
const declinedState = declinedTrace.filter((step) => step.node === 'studio' && step.line >= studioBase).pop();
const declinedLines = linesFor(declinedState).map((line) => line.text);
assert.ok(declinedLines.some((text) => text.includes('但不是今晚')));
const acceptedTrace = play({ recording: 'ask', hall: 'scope', studio: 'invite' }).trace;
const acceptedState = acceptedTrace.filter((step) => step.node === 'studio' && step.line >= studioBase).pop();
assert.ok(!linesFor(acceptedState).some((line) => line.text.includes('但不是今晚')));
console.log('Invite reaction reflects whether she trusts the player enough to speak.');

// Malformed and forged saves are rejected.
const forged = play({ recording: 'listen', hall: 'honest', studio: 'air' }).state;
for (const raw of ['{', 'null', '{}',
  JSON.stringify({ ...forged, version: 3 }),
  JSON.stringify({ ...forged, node: 'voice' }),
  JSON.stringify({ ...forged, line: 999 }),
  JSON.stringify({ ...forged, ning: { trust: 1, disclosure: 0, boundary: 1 } }),
  JSON.stringify({ ...forged, history: ['listen', 'air'] }),
  JSON.stringify({ ...forged, history: ['listen', 'scope', 'invite', 'air'] }),
  'x'.repeat(5000)]) {
  assert.throws(() => decodeSave(raw));
}
assert.throws(() => updateRelation(initialRelation(), WARM, { kind: 'invalid', intensity: 1, severity: 0 }));
assert.throws(() => updateRelation(initialRelation(), WARM, { kind: 'support', intensity: NaN, severity: 0 }));
console.log('Invalid options, events and malformed/forged saves rejected.');

// v1 saves (scene only) migrate to the start of their scene.
const legacy = JSON.stringify({
  version: 1, node: 'studio',
  ning: { trust: 0.2554, disclosure: 0.12, boundary: 0.1541 },
  xu: { trust: 0.2884, disclosure: 0.12, boundary: 0.15 },
  history: ['ask', 'scope']
});
const migrated = decodeSave(legacy);
assert.equal(migrated.version, 2);
assert.equal(migrated.node, 'studio');
assert.equal(migrated.line, 0);
console.log('v1 save migrated to v2 at', migrated.node, 'line', migrated.line);
