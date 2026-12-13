import { FACTS } from './Facts';
import type { GameState } from './Game';
import { linesFor } from './Game';

export interface PropRow {
  time: string;
  action: string;
  signer: string;
  note: string;
}

export interface PropDoc {
  id: string;
  kind: 'paper' | 'recorder';
  title: string;
  subtitle: string;
  table: PropRow[];
  footer: string;
}

const PROGRAM: PropDoc = {
  id: 'program', kind: 'paper', title: '节目单', subtitle: '六年前 · 录音间操作记录',
  table: [
    { time: FACTS.micPause, action: FACTS.micChannel + '暂停', signer: FACTS.micSigner, note: '本地话筒' },
    { time: FACTS.micResume, action: FACTS.micChannel + '恢复', signer: FACTS.micSigner, note: '原节目继续' }
  ],
  footer: '最后一晚'
};

const CONTROL: PropDoc = {
  id: 'control', kind: 'paper', title: '值班记录', subtitle: '校园广播站 · 线路交接簿',
  table: [
    { time: FACTS.lineCut, action: '直播线路手动断开', signer: FACTS.lineSigner, note: '外送中止，本地录音继续' }
  ],
  footer: '存档联 · 请按实际操作登记'
};

export function evidencePaper(id: string): PropDoc {
  return id === 'control' ? CONTROL : PROGRAM;
}

export function unlockedTape(state: GameState): string {
  if (state.node === 'recording') {
    const heard = linesFor(state).slice(0, state.line + 1).some((line): boolean => line.cue === 'counter');
    return state.history[0] === 'listen' && heard ? 'recording_listen_2' : '';
  }
  if (state.node === 'studio' || state.node === 'voice' || state.node === 'statement' || state.node === 'aired') {
    return state.history[0] === 'listen' ? 'recording_listen_2' : 'voice_1';
  }
  return '';
}
