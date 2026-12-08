import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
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
const { allowsVoice, choose, decodeSave, lastResponse, newGame } =
  await import('../entry/src/main/ets/game/Game.ets');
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

const first = choose(newGame(), 'check').state;
const yesPath = choose(first, 'review').state;
const noPath = choose(first, 'share').state;
const yes = choose(yesPath, 'invite');
const no = choose(noPath, 'invite');
assert.equal(yes.state.node, 'voice');
assert.equal(no.state.node, 'statement');
assert.notEqual(yes.text, no.text);
console.log('Same final choice', yes.state.history.join(' → '), '=>', yes.state.node);
console.log('Same final choice', no.state.history.join(' → '), '=>', no.state.node);

for (const opening of ['check', 'prepare']) {
  for (const hallway of ['review', 'share']) {
    for (const final of ['invite', 'offer']) {
      let state = newGame();
      for (const option of [opening, hallway, final]) {
        state = choose(state, option).state;
        const restored = decodeSave(JSON.stringify(state));
        assert.deepEqual(restored, state);
        assert.equal(lastResponse(restored).state.node, state.node);
      }
      assert.equal(state.node, hallway === 'review' ? 'voice' : 'statement');
    }
  }
}
console.log('All 8 routes and 24 save round trips passed.');

assert.equal(allowsVoice({ trust: 0.25, disclosure: 0, boundary: 0.15 }), true);
assert.equal(allowsVoice({ trust: 0.249999, disclosure: 0, boundary: 0.15 }), false);
assert.equal(allowsVoice({ trust: 0.25, disclosure: 0, boundary: 0.149999 }), false);
for (const start of [0, Number.EPSILON, 1 - Number.EPSILON, 1]) {
  const state = { trust: start, disclosure: start, boundary: start };
  for (const kind of ['support', 'boundary_respect', 'boundary_violation']) {
    assert.ok(Object.values(updateRelation(state, RESERVED, { kind, intensity: 1, severity: 1 }).next)
      .every(isUnit));
  }
}
console.log('Bounds at 0 / 1 and exact branch thresholds passed.');

const unchanged = JSON.stringify(first);
assert.throws(() => choose(first, 'invite'));
assert.equal(JSON.stringify(first), unchanged);
assert.throws(() => updateRelation(initialRelation(), WARM, { kind: 'invalid', intensity: 1, severity: 0 }));
assert.throws(() => updateRelation(initialRelation(), WARM, { kind: 'support', intensity: NaN, severity: 0 }));
for (const raw of ['{', 'null', '{}', JSON.stringify({ ...yesPath, node: 'voice' }),
  JSON.stringify({ ...yesPath, ning: { trust: 1, disclosure: 0, boundary: 1 } }),
  JSON.stringify({ ...yesPath, history: ['check', 'invite'] })]) {
  assert.throws(() => decodeSave(raw));
}
console.log('Invalid options, events and malformed/forged saves rejected.');
