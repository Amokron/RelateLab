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
const { ASIDES, EVIDENCE, INTRO_DOCS, asideAt, sceneFor, choiceFor, isEnding } = await import('../entry/src/main/ets/game/Story.ets');
const { FACTS, minutesBetween } = await import('../entry/src/main/ets/game/Facts.ets');
const { evidencePaper, unlockedTape } = await import('../entry/src/main/ets/game/Props.ets');
const { actorPresent, emotionSymbol, expressionAsset, fallbackMotion, notesFor, spriteFor } =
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
const REVIEWS = ['agree', 'keep', 'index'];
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
assert.equal(actorPresent('recording', 2, 'xu'), false);
assert.equal(actorPresent('recording', 3, 'xu'), true);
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
assert.equal(spriteFor('xu', 'thinking', 'handOver', []).anchor, 'bust');
assert.deepEqual(spriteFor('xu', 'guarded', 'recoil', ['xu_knee_recoil_guarded.png']).canvas,
  { width: 1080, height: 1620 });
assert.equal(spriteFor('ning', 'downcast', 'steady', ['ning_knee_bow_guarded.png']).fit, 'contain');
assert.equal(fallbackMotion('handOver'), 'lean');

const byEnding = { voice: [], statement: [], aired: [] };
const seen = new Map();
const routeLengths = [];
let routes = 0;
let savePoints = 0;

for (const opening of OPENINGS) {
  for (const hallway of HALLWAYS) {
    for (const review of REVIEWS) {
      for (const final of FINALS) {
        routes++;
        const plan = { recording: opening, hall: hallway, review, studio: final };
        const { state, trace } = play(plan);
        assert.equal(state.history.length, 4);
        assert.equal(endingId(state), state.node);
        assert.equal(state.node, nextNode({ ...state, node: 'studio', line: 0 }));
        byEnding[state.node].push([opening, hallway, review, final].join('/'));
        routeLengths.push(trace.length);

        for (const step of trace) {
          const line = currentLine(step);
          const key = voiceKey(step);
          assert.ok(Array.from(line.text).length <= (line.speaker === 'narration' ? 30 : 24),
            key + ' exceeds the dialogue limit: ' + line.text);
          assert.ok(portraits.has(line.expression), 'Invalid expression at ' + key);
          if (line.speaker !== 'narration') {
            assert.ok(actorPresent(step.node, step.line, line.speaker), 'Speaker missing at ' + key);
          }
          assert.equal(seen.get(key) ?? line.text, line.text, 'Voice id reused for different text: ' + key);
          seen.set(key, line.text);
          const restored = decodeSave(JSON.stringify(step));
          assert.deepEqual(restored, step);
          assert.equal(voiceKey(restored), key);
          savePoints++;
        }
        const log = logFor(state);
        assert.equal(log.length, trace.length);
        assert.ok(log.every((entry) => entry.text.length > 0));
        assert.equal(trace.filter((step) => currentLine(step).prop === 'evidence').length, 1);
      }
    }
  }
}

for (const ending of ['voice', 'statement', 'aired']) {
  assert.ok(byEnding[ending].length > 0, `ending ${ending} is unreachable`);
  console.log('Reachable', ending, byEnding[ending].length, 'routes');
}
assert.equal(routes, 81);
assert.ok(Math.min(...routeLengths) > 100);
console.log(`All ${routes} routes and ${savePoints} save restore points passed. Length ${Math.min(...routeLengths)}–${Math.max(...routeLengths)} lines.`);
console.log(`Voice ids: ${seen.size} unique dialogue and narration lines.`);

assert.ok(byEnding.voice.includes('ask/scope/keep/invite'));
assert.ok(byEnding.statement.includes('ask/honest/keep/invite'));
assert.ok(byEnding.voice.includes('ask/honest/agree/invite'));
assert.ok(byEnding.aired.includes('listen/honest/keep/air'));
console.log('With the same opening and final choices, confirming the two-line draft can change the ending.');

// Choices are only accepted exactly where the script opens them.
const opening = play({ recording: 'ask', hall: 'scope', review: 'keep', studio: 'invite' }).trace[0];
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
const studioBase = sceneFor('studio').lines.length + 2;
const declinedTrace = play({ recording: 'timeline', hall: 'honest', review: 'keep', studio: 'invite' }).trace;
const declinedState = declinedTrace.filter((step) => step.node === 'studio' && step.line >= studioBase).pop();
const declinedLines = linesFor(declinedState).map((line) => line.text);
assert.ok(declinedLines.some((text) => text.includes('但不是今晚')));
const acceptedTrace = play({ recording: 'ask', hall: 'scope', review: 'keep', studio: 'invite' }).trace;
const acceptedState = acceptedTrace.filter((step) => step.node === 'studio' && step.line >= studioBase).pop();
assert.ok(!linesFor(acceptedState).some((line) => line.text.includes('但不是今晚')));
console.log('Invite reaction reflects whether she trusts the player enough to speak.');

// Malformed and forged saves are rejected.
const forged = play({ recording: 'listen', hall: 'honest', review: 'keep', studio: 'air' }).state;
for (const raw of ['{', 'null', '{}',
  JSON.stringify({ ...forged, version: 99 }),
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
assert.equal(migrated.version, 4);
assert.equal(migrated.node, 'studio');
assert.equal(migrated.line, 0);
assert.deepEqual(migrated.history, ['ask', 'scope', 'keep']);
const studioStart = acceptedTrace.find((step) => step.node === 'studio');
assert.deepEqual(decodeSave(JSON.stringify({
  ...studioStart, version: 2, line: 3, history: ['ask', 'scope']
})), studioStart);
const oldReaction = acceptedTrace.find((step) => step.node === 'studio' && step.history.length === 4);
assert.deepEqual(decodeSave(JSON.stringify({
  ...oldReaction, version: 3, line: 14
})), studioStart);
const reviewStart = acceptedTrace.find((step) => step.node === 'review');
const hallStart = acceptedTrace.find((step) => step.node === 'hall');
assert.deepEqual(decodeSave(JSON.stringify({
  ...reviewStart, version: 3, line: 7
})), hallStart);
assert.throws(() => decodeSave(JSON.stringify({ ...oldReaction, version: 3, line: 99 })));
console.log('Legacy histories are validated and the current act restarts in v4.');

const prologue = sceneFor('prologue');
assert.ok(prologue.lines.length >= 10 && prologue.lines.length <= 14);
assert.equal(prologue.choices.length, 0);
assert.equal(prologue.lines.at(-1).prop, 'intro-doc');
assert.equal(newGame().node, prologue.id);
const declaredTimes = new Set(Object.values(FACTS));
for (const doc of EVIDENCE.concat(INTRO_DOCS)) {
  for (const time of doc.text.matchAll(/[0-9]{2}:[0-9]{2}/g)) {
    assert.ok(declaredTimes.has(time[0]));
  }
}
assert.equal(minutesBetween(FACTS.micPause, FACTS.micResume), 2);
assert.equal(minutesBetween(FACTS.micPause, FACTS.lineCut), 3);
assert.ok(EVIDENCE[0].text.includes(FACTS.micSigner));
assert.ok(EVIDENCE[1].text.includes(FACTS.lineSigner));
assert.ok(INTRO_DOCS[0].text.includes(FACTS.powerCut));
assert.deepEqual(evidencePaper('program').table.map((row) => [row.time, row.signer]),
  [[FACTS.micPause, FACTS.micSigner], [FACTS.micResume, FACTS.micSigner]]);
assert.deepEqual(evidencePaper('control').table.map((row) => [row.time, row.signer]),
  [[FACTS.lineCut, FACTS.lineSigner]]);
const tapeTrace = play({ recording: 'listen', hall: 'scope', review: 'keep', studio: 'invite' }).trace;
assert.equal(unlockedTape(newGame()), '');
assert.equal(unlockedTape(tapeTrace.find((state) => state.node === 'recording')), '');
assert.equal(unlockedTape(tapeTrace.find((state) => currentLine(state).cue === 'counter')), 'recording_listen_2');
assert.equal(unlockedTape(acceptedTrace.find((state) => state.node === 'studio')), 'voice_1');
console.log('Prologue, one-beat lengths and shared evidence facts verified.');

const voiceManifest = JSON.parse(readFileSync(new URL('./voice-lines.json', import.meta.url), 'utf8'));
const voiceKeys = new Set(voiceManifest.map((item) => item.key));
assert.equal(voiceKeys.size, voiceManifest.length);
assert.equal(voiceKeys.size, seen.size);
for (const item of voiceManifest) {
  assert.equal(seen.get(item.key), item.text, 'Manifest drift: ' + item.key);
}
const missingVoice = voiceManifest.filter((item) => !existsSync(
  new URL('../entry/src/main/resources/rawfile/voice/v4/' + item.key + '.wav', import.meta.url)));
console.log(`${missingVoice.length} of ${voiceManifest.length} production WAVs pending.`);
if (process.argv.includes('--audio-ready')) {
  assert.equal(missingVoice.length, 0, 'Run minimax.py --qa to see missing filenames');
}
