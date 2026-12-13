import type { Relation } from './Relationship';
import { initialRelation, RESERVED, updateRelation, WARM } from './Relationship';
import type { Choice, Line, Scene } from './Story';
import {
  choiceFor, inviteDeclined, isEnding, reactionFor, sceneFor, studioRecall
} from './Story';

/**
 * Choices are the only input to the relationship model. Saves are rebuilt
 * from their history and checked against the stored values.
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

export const VERSION: number = 3;
export const CHAPTER_NODES: string[] = ['recording', 'hall', 'review', 'studio'];
const MAX_HISTORY: number = CHAPTER_NODES.length;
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

function sceneLines(node: string, history: string[]): Line[] {
  const lines: Line[] = sceneFor(node).lines;
  if (node !== 'studio') {
    return lines;
  }
  const final = lines.length - 1;
  return lines.slice(0, final).concat([studioRecall(history[2]), lines[final]]);
}

/** All lines reachable at the current node: scene lines plus any reaction. */
export function linesFor(state: GameState): Line[] {
  const scene: Scene = sceneFor(state.node);
  const lines = sceneLines(state.node, state.history);
  if (scene.choices.length === 0 || state.line < lines.length) {
    return lines;
  }
  const choice = lastChoice(state);
  const reaction: Line[] = reactionFor(state.node, choice);
  if (reaction.length === 0) {
    return lines;
  }
  if (state.node === 'studio' && choice === 'invite' && !allowsVoice(state.ning)) {
    return lines.concat(reaction, inviteDeclined());
  }
  return lines.concat(reaction);
}

export function currentLine(state: GameState): Line {
  const lines: Line[] = linesFor(state);
  const index: number = Math.min(state.line, lines.length - 1);
  return lines[Math.max(0, index)];
}

export function canChoose(state: GameState): boolean {
  const scene: Scene = sceneFor(state.node);
  return scene.choices.length > 0 && state.line === sceneLines(state.node, state.history).length - 1;
}

export function isLastLine(state: GameState): boolean {
  return state.line >= linesFor(state).length - 1;
}

export function nextNode(state: GameState): string {
  if (state.node === 'recording') {
    return 'hall';
  }
  if (state.node === 'hall') {
    return 'review';
  }
  if (state.node === 'review') {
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
  if (state.line >= sceneLines(state.node, state.history).length) {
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
  const choice: Choice | undefined = choiceFor(state.node, id);
  if (choice === undefined) {
    throw new Error('This choice is unavailable');
  }
  let ning: Relation = state.ning;
  let xu: Relation = state.xu;
  const event = choice.event;
  if (event !== undefined && choice.target === 'ning') {
    ning = updateRelation(state.ning, RESERVED, event).next;
  } else if (event !== undefined && choice.target === 'xu') {
    xu = updateRelation(state.xu, WARM, event).next;
  }
  const history: string[] = state.history.slice();
  history.push(id);
  return {
    version: VERSION,
    node: state.node,
    line: sceneLines(state.node, state.history).length,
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
 * Preserve audio IDs even when new material is inserted between old lines.
 */
export function voiceKey(state: GameState): string {
  const baseLength = sceneLines(state.node, state.history).length;
  const inReaction = state.line >= baseLength;
  const start = inReaction ? baseLength : 0;
  const prefix = inReaction ? state.node + '_' + lastChoice(state) : state.node;
  const lines = linesFor(state);
  const cue = lines[state.line].cue;
  if (cue !== undefined) {
    return prefix + '_new_' + cue;
  }
  return prefix + '_' + originalIndex(lines, start, state.line);
}

function originalIndex(lines: Line[], start: number, end: number): number {
  let ordinal = 0;
  for (let index = start; index < end; index++) {
    if (lines[index].cue === undefined) {
      ordinal++;
    }
  }
  return ordinal;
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
    const base = sceneLines(node, state.history);
    for (let i = 0; i < base.length; i++) {
      entries.push({ scene: scene.title, speaker: base[i].speaker, text: base[i].text });
    }
    if (index < state.history.length) {
      const id = state.history[index];
      let reaction: Line[] = reactionFor(node, id);
      if (node === 'studio' && id === 'invite' && !allowsVoice(state.ning)) {
        reaction = reaction.concat(inviteDeclined());
      }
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
  const legacy = candidate.version === 1 || candidate.version === 2;
  if ((!legacy && candidate.version !== VERSION) || !Array.isArray(candidate.history) ||
    candidate.history.length > (legacy ? 3 : MAX_HISTORY)) {
    throw new Error('Invalid save format');
  }
  const history = saveHistory(candidate, legacy);
  if (candidate.version === 1) {
    return migrateV1(candidate, history);
  }
  if (typeof candidate.line !== 'number' || candidate.line < 0 ||
    Math.floor(candidate.line) !== candidate.line) {
    throw new Error('Invalid save position');
  }
  let state: GameState = replayToChoiceEnd(history);
  let guard: number = 0;
  while (state.node !== candidate.node || !sameSaveLine(state, candidate.line, legacy)) {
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

function saveHistory(candidate: GameState, legacy: boolean): string[] {
  if (!legacy) {
    return candidate.history;
  }
  const legacyNodes: string[] = ['recording', 'hall', 'studio'];
  for (let index = 0; index < candidate.history.length; index++) {
    if (choiceFor(legacyNodes[index], candidate.history[index]) === undefined) {
      throw new Error('Invalid legacy choice');
    }
  }
  if (candidate.node !== 'studio' && !isOldEnding(candidate.node)) {
    return candidate.history;
  }
  if (candidate.history.length < 2) {
    throw new Error('Incomplete legacy save history');
  }
  // The internal memo does not introduce a relationship event into a v1/v2 route.
  return candidate.history.slice(0, 2).concat(['keep'], candidate.history.slice(2));
}

function isOldEnding(node: string): boolean {
  return node === 'voice' || node === 'statement' || node === 'aired';
}

function sameSaveLine(state: GameState, line: number, legacy: boolean): boolean {
  if (!legacy) {
    return state.line === line;
  }
  const lines = linesFor(state);
  return lines[state.line].cue === undefined && originalIndex(lines, 0, state.line) === line;
}

/** Accept v1 saves (scene only) by replaying them to the start of their scene. */
function migrateV1(candidate: GameState, history: string[]): GameState {
  const state: GameState = replayToChoiceEnd(history);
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
