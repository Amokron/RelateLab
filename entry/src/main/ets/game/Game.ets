import type { Relation } from './Relationship';
import { initialRelation, RESERVED, updateRelation, WARM } from './Relationship';
import { sceneFor } from './Story';

export interface GameState {
  version: number;
  node: string;
  ning: Relation;
  xu: Relation;
  history: string[];
}

export interface ChoiceResult {
  state: GameState;
  speaker: string;
  text: string;
  expression: string;
}

export function newGame(): GameState {
  return { version: 1, node: 'recording', ning: initialRelation(), xu: initialRelation(), history: [] };
}

export function allowsVoice(relation: Relation): boolean {
  return relation.trust >= 0.25 && relation.boundary >= 0.15;
}

export function choose(state: GameState, id: string): ChoiceResult {
  const scene = sceneFor(state.node);
  const choice = scene.choices.find((item) => item.id === id);
  if (choice === undefined) {
    throw new Error('This choice is unavailable');
  }
  const xu = choice.target === 'xu' ? updateRelation(state.xu, WARM, choice.event).next : state.xu;
  const ning = choice.target === 'ning' ? updateRelation(state.ning, RESERVED, choice.event).next : state.ning;
  const nextNode = state.node === 'recording' ? 'hall' : 'studio';
  let node = nextNode;
  let text = choice.response;
  let expression = choice.expression;
  if (state.node === 'studio') {
    const joins = allowsVoice(ning);
    node = joins ? 'voice' : 'statement';
    text = joins ? '林宁把椅子往话筒前拖近了一点。“这次我自己说。”' :
      '林宁合上旧录音盒。“我可以确认文字。今晚请你们代读。”';
    expression = joins ? 'relieved' : 'guarded';
  }
  return {
    state: { version: 1, node, ning, xu, history: [...state.history, id] },
    speaker: choice.target,
    text,
    expression
  };
}

function sameRelation(expected: Relation, value: Relation): boolean {
  return value !== null && typeof value === 'object' && value.trust === expected.trust &&
    value.disclosure === expected.disclosure && value.boundary === expected.boundary;
}

export function decodeSave(raw: string): GameState {
  if (raw.length > 2048) {
    throw new Error('Save exceeds expected size');
  }
  const candidate = JSON.parse(raw) as GameState;
  if (candidate === null || typeof candidate !== 'object' || candidate.version !== 1 ||
    !Array.isArray(candidate.history) || candidate.history.length > 3) {
    throw new Error('Invalid save format');
  }
  let replay = newGame();
  for (const option of candidate.history) {
    replay = choose(replay, option).state;
  }
  if (candidate.node !== replay.node ||
    !sameRelation(replay.ning, candidate.ning) || !sameRelation(replay.xu, candidate.xu)) {
    throw new Error('Save does not match its choice history');
  }
  return replay;
}

export function lastResponse(state: GameState): ChoiceResult | undefined {
  let replay = newGame();
  let result: ChoiceResult | undefined;
  for (const option of state.history) {
    result = choose(replay, option);
    replay = result.state;
  }
  return result;
}
