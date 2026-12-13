import type { Relation } from './Relationship';
import { initialRelation, RESERVED, updateRelation, WARM } from './Relationship';
import type { Choice, Line, Scene } from './Story';
import {
  choiceFor, inviteDeclined, isEnding, reactionFor, sceneFor
} from './Story';

/**
 * v2 saves the line the player is on, not just the scene. Choices are still the
 * only thing that changes the relationship, so a save can be rebuilt from its
 * history and checked against the stored values.
 */
export interface GameState {
  version: number;
  node: string;
  line: number;
  ning: Relation;
  xu: Relation;
  history: string[];
}

export interface LogEntry {
  scene: string;
  speaker: string;
  text: string;
}

export const VERSION: number = 2;
export const CHAPTER_NODES: string[] = ['recording', 'hall', 'studio'];
const MAX_HISTORY: number = 3;
const MAX_SAVE_LENGTH: number = 4096;

export function newGame(): GameState {
  return {
    version: VERSION,
    node: 'recording',
    line: 0,
    ning: initialRelation(),
    xu: initialRelation(),
    history: []
  };
}

export function allowsVoice(relation: Relation): boolean {
  return relation.trust >= 0.256 && relation.boundary >= 0.1535;
}

function withLine(state: GameState, line: number): GameState {
  return {
    version: VERSION,
    node: state.node,
    line: line,
    ning: state.ning,
    xu: state.xu,
    history: state.history.slice()
  };
}

function lastChoice(state: GameState): string {
  if (state.history.length === 0) {
    return '';
  }
  return state.history[state.history.length - 1];
}

export function isInReaction(state: GameState): boolean {
  return state.line >= sceneFor(state.node).lines.length;
}

/** All lines reachable at the current node: scene lines plus any reaction. */
export function linesFor(state: GameState): Line[] {
  const scene: Scene = sceneFor(state.node);
  if (scene.choices.length === 0 || state.line < scene.lines.length) {
    return scene.lines;
  }
  const choice = lastChoice(state);
  const reaction: Line[] = reactionFor(state.node, choice);
  if (reaction.length === 0) {
    return scene.lines;
  }
  if (state.node === 'studio' && choice === 'invite' && !allowsVoice(state.ning)) {
    return scene.lines.concat(reaction, inviteDeclined());
  }
  return scene.lines.concat(reaction);
}

export function currentLine(state: GameState): Line {
  const lines: Line[] = linesFor(state);
  const index: number = Math.min(state.line, lines.length - 1);
  return lines[Math.max(0, index)];
}

export function canChoose(state: GameState): boolean {
  const scene: Scene = sceneFor(state.node);
  return scene.choices.length > 0 && state.line === scene.lines.length - 1;
}

export function isLastLine(state: GameState): boolean {
  return state.line >= linesFor(state).length - 1;
}

export function nextNode(state: GameState): string {
  if (state.node === 'recording') {
    return 'hall';
  }
  if (state.node === 'hall') {
    return 'studio';
  }
  const choice: string = lastChoice(state);
  if (choice === 'air') {
    return 'aired';
  }
  if (choice === 'read') {
    return 'statement';
  }
  return allowsVoice(state.ning) ? 'voice' : 'statement';
}

export function advance(state: GameState): GameState {
  const scene: Scene = sceneFor(state.node);
  const all: Line[] = linesFor(state);
  if (state.line < all.length - 1) {
    return withLine(state, state.line + 1);
  }
  if (scene.ending || scene.choices.length === 0) {
    return state;
  }
  if (state.line >= scene.lines.length) {
    return {
      version: VERSION,
      node: nextNode(state),
      line: 0,
      ning: state.ning,
      xu: state.xu,
      history: state.history.slice()
    };
  }
  return state;
}

function applyChoice(state: GameState, id: string): GameState {
  const scene: Scene = sceneFor(state.node);
  const choice: Choice | undefined = choiceFor(state.node, id);
  if (choice === undefined) {
    throw new Error('This choice is unavailable');
  }
  let ning: Relation = state.ning;
  let xu: Relation = state.xu;
  if (choice.target === 'ning') {
    ning = updateRelation(state.ning, RESERVED, choice.event).next;
  } else if (choice.target === 'xu') {
    xu = updateRelation(state.xu, WARM, choice.event).next;
  }
  const history: string[] = state.history.slice();
  history.push(id);
  return {
    version: VERSION,
    node: state.node,
    line: scene.lines.length,
    ning: ning,
    xu: xu,
    history: history
  };
}

export function choose(state: GameState, id: string): GameState {
  if (!canChoose(state)) {
    throw new Error('Choices are not open here');
  }
  return applyChoice(state, id);
}

export function endingId(state: GameState): string {
  let node: string = state.node;
  if (!isEnding(node)) {
    node = nextNode(state);
  }
  return node;
}

/**
 * Stable audio id for the current line. Scene lines use `<node>_<index>`,
 * reaction lines use `<node>_<choice>_<index>`. Narration has no voice.
 */
export function voiceKey(state: GameState): string {
  const scene: Scene = sceneFor(state.node);
  if (state.line < scene.lines.length) {
    return state.node + '_' + state.line;
  }
  return state.node + '_' + lastChoice(state) + '_' + (state.line - scene.lines.length);
}

/** Rebuild the reading log from the beginning of the chapter. */
export function logFor(state: GameState): LogEntry[] {
  const entries: LogEntry[] = [];
  for (let index = 0; index < CHAPTER_NODES.length; index++) {
    const node: string = CHAPTER_NODES[index];
    const scene: Scene = sceneFor(node);
    if (node === state.node) {
      const lines: Line[] = linesFor(state);
      const upto: number = Math.min(state.line + 1, lines.length);
      for (let i = 0; i < upto; i++) {
        entries.push({ scene: scene.title, speaker: lines[i].speaker, text: lines[i].text });
      }
      return entries;
    }
    for (let i = 0; i < scene.lines.length; i++) {
      entries.push({ scene: scene.title, speaker: scene.lines[i].speaker, text: scene.lines[i].text });
    }
    if (index < state.history.length) {
      const reaction: Line[] = reactionFor(node, state.history[index]);
      for (let i = 0; i < reaction.length; i++) {
        entries.push({ scene: scene.title, speaker: reaction[i].speaker, text: reaction[i].text });
      }
    }
  }
  if (isEnding(state.node)) {
    const scene: Scene = sceneFor(state.node);
    const lines: Line[] = linesFor(state);
    const upto: number = Math.min(state.line + 1, lines.length);
    for (let i = 0; i < upto; i++) {
      entries.push({ scene: scene.title, speaker: lines[i].speaker, text: lines[i].text });
    }
  }
  return entries;
}

function sameRelation(expected: Relation, value: Relation): boolean {
  return value !== null && typeof value === 'object' &&
    value.trust === expected.trust && value.disclosure === expected.disclosure &&
    value.boundary === expected.boundary;
}

/** Walk forward to the moment the script opens its choices. */
function seekChoice(state: GameState): GameState {
  let current: GameState = state;
  let guard: number = 0;
  while (!canChoose(current)) {
    const next: GameState = advance(current);
    if (next.line === current.line && next.node === current.node) {
      throw new Error('Save does not match its choice history');
    }
    current = next;
    guard = guard + 1;
    if (guard > 64) {
      throw new Error('Save does not match its choice history');
    }
  }
  return current;
}

function replayToChoiceEnd(history: string[]): GameState {
  let state: GameState = newGame();
  for (const id of history) {
    state = choose(seekChoice(state), id);
  }
  return state;
}

export function decodeSave(raw: string): GameState {
  if (raw.length > MAX_SAVE_LENGTH) {
    throw new Error('Save exceeds expected size');
  }
  const candidate: GameState = JSON.parse(raw) as GameState;
  if (candidate === null || typeof candidate !== 'object') {
    throw new Error('Invalid save format');
  }
  if (candidate.version === 1) {
    return migrateV1(candidate);
  }
  if (candidate.version !== VERSION || !Array.isArray(candidate.history) ||
    candidate.history.length > MAX_HISTORY) {
    throw new Error('Invalid save format');
  }
  if (typeof candidate.line !== 'number' || candidate.line < 0 ||
    Math.floor(candidate.line) !== candidate.line) {
    throw new Error('Invalid save position');
  }
  let state: GameState = replayToChoiceEnd(candidate.history);
  let guard: number = 0;
  while (state.node !== candidate.node || state.line !== candidate.line) {
    const next: GameState = advance(state);
    if (next.line === state.line && next.node === state.node) {
      throw new Error('Save position does not match its choice history');
    }
    state = next;
    guard = guard + 1;
    if (guard > 512) {
      throw new Error('Invalid save position');
    }
  }
  if (!sameRelation(state.ning, candidate.ning) || !sameRelation(state.xu, candidate.xu)) {
    throw new Error('Save does not match its choice history');
  }
  return state;
}

/** Accept v1 saves (scene only) by replaying them to the start of their scene. */
function migrateV1(candidate: GameState): GameState {
  if (!Array.isArray(candidate.history) || candidate.history.length > MAX_HISTORY) {
    throw new Error('Invalid save format');
  }
  const state: GameState = replayToChoiceEnd(candidate.history);
  const node: string = nextNode(state);
  if (candidate.node !== node) {
    throw new Error('Save does not match its choice history');
  }
  return {
    version: VERSION,
    node: node,
    line: 0,
    ning: state.ning,
    xu: state.xu,
    history: state.history.slice()
  };
}

export function encodeSave(state: GameState): string {
  return JSON.stringify(state);
}
