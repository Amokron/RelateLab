export type Expression =
  'neutral' | 'guarded' | 'relieved' | 'surprised' | 'hurt' | 'thinking' | 'warm' | 'downcast';

export type ActorAction =
  'steady' | 'lean' | 'recoil' | 'turnAway' | 'handOver' | 'pressKey' | 'withdraw';

export interface SpriteCanvas {
  width: number;
  height: number;
}

export interface ActorSprite {
  asset: string;
  canvas: SpriteCanvas;
  anchor: 'bust' | 'waist' | 'knee';
  fit: 'cover' | 'contain';
}

export function spriteFor(speaker: string, expression: Expression, action: ActorAction, available: string[]): ActorSprite {
  const pose = action === 'steady' || action === 'lean' ? (expression === 'downcast' ? 'bow' : 'front') :
    (action === 'withdraw' ? 'recoil' : action);
  const guarded = expression === 'guarded' || expression === 'hurt' || expression === 'downcast';
  const variant = guarded ? 'guarded' : 'neutral';
  const exact = speaker + '_knee_' + pose + '_' + variant + '.png';
  const front = speaker + '_knee_front_' + variant + '.png';
  if (available.includes(exact) || available.includes(front)) {
    return { asset: available.includes(exact) ? exact : front, canvas: { width: 1080, height: 1620 },
      anchor: 'knee', fit: 'contain' };
  }
  return { asset: expressionAsset(speaker, expression, available), canvas: { width: 480, height: 480 },
    anchor: 'bust', fit: 'cover' };
}

export function fallbackMotion(action: ActorAction): ActorAction {
  return action === 'handOver' || action === 'pressKey' || action === 'withdraw' ? 'lean' : action;
}

export interface CharacterNotes {
  goal: string;
  boundary: string;
  reconsider: string;
}

export function expressionAsset(speaker: string, expression: Expression, available: string[]): string {
  const requested = speaker + '_' + expression + '.png';
  if (available.includes(requested)) {
    return requested;
  }
  let fallback: string = expression;
  switch (expression) {
    case 'surprised':
    case 'hurt':
    case 'downcast':
      fallback = 'guarded';
      break;
    case 'thinking':
      fallback = 'neutral';
      break;
    case 'warm':
      fallback = 'relieved';
      break;
  }
  return speaker + '_' + fallback + '.png';
}

export function emotionSymbol(expression: Expression): string {
  switch (expression) {
    case 'surprised': return '!';
    case 'hurt': return '?';
    case 'thinking': return '…';
    case 'downcast': return '↓';
    default: return '';
  }
}

export function actorPresent(node: string, line: number, actor: string): boolean {
  if (actor !== 'xu' && actor !== 'ning') {
    return false;
  }
  if (node === 'prologue') {
    return actor === 'xu' && line >= 4;
  }
  if (node === 'recording') {
    return actor === 'xu' && line >= 3;
  }
  if (node === 'hall' || node === 'review') {
    return actor === 'ning';
  }
  if (node === 'aired') {
    return line < 8 || actor === 'xu';
  }
  return node === 'studio' || node === 'voice' || node === 'statement';
}

export function notesFor(node: string, line: number, actor: string): CharacterNotes {
  if (actor === 'xu') {
    if (node === 'prologue' || node === 'recording') {
      return {
        goal: '在停播前核对旧录音，弄清那晚到底发生了什么。',
        boundary: '不能把留言板上的说法当成事实。',
        reconsider: '有人拿出更可靠的记录时，他愿意调整顺序。'
      };
    }
    return {
      goal: '给最后一期节目定下可执行的内容。',
      boundary: '想让话说得清楚，也得能指出依据。',
      reconsider: '有能立刻采用的替代办法时，他愿意重新分工。'
    };
  }
  if (node === 'hall' || node === 'review') {
    return {
      goal: '听清你们准备怎样处理那盘带子。',
      boundary: line > 2 ? '谈到录音后半段时，她希望先确认能公开的范围。' : '带子该怎样处理，她希望有机会先确认。',
      reconsider: '如果可以先一起核对，她愿意继续谈。'
    };
  }
  return {
    goal: '看清哪些事实可以说明，以及由谁来说明。',
    boundary: '愿意核对材料，不等于允许别人扩大公开范围。',
    reconsider: '有人实际遵守已商定的范围，她更愿意一起完成下一步。'
  };
}
