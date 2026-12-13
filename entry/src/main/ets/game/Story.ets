import type { RelationshipEvent } from './Relationship';
import type { Expression } from './Performance';

/**
 * One spoken line or one narration beat. `speaker` is 'narration', 'xu' or 'ning'.
 * `expression` only matters for the two characters: one of the eight stage expressions.
 */
export interface Line {
  speaker: string;
  text: string;
  expression: Expression;
  /** Optional stage direction, e.g. the prop the character is holding. */
  prop: string;
}

export interface Choice {
  id: string;
  label: string;
  hint: string;
  target: string;
  event: RelationshipEvent;
}

export interface Scene {
  id: string;
  act: string;
  title: string;
  place: string;
  clock: string;
  background: string;
  ending: boolean;
  lines: Line[];
  choices: Choice[];
}

export interface Reaction {
  node: string;
  choice: string;
  lines: Line[];
}

function nar(text: string): Line {
  return { speaker: 'narration', text: text, expression: 'neutral', prop: '' };
}

function narProp(text: string, prop: string): Line {
  return { speaker: 'narration', text: text, expression: 'neutral', prop: prop };
}

function xu(text: string, expression: Expression): Line {
  return { speaker: 'xu', text: text, expression: expression, prop: '' };
}

function ning(text: string, expression: Expression): Line {
  return { speaker: 'ning', text: text, expression: expression, prop: '' };
}

function endingLine(speaker: string, text: string, expression: Expression): Line {
  return { speaker: speaker, text: text, expression: expression, prop: '' };
}

const RECORDING: Scene = {
  id: 'recording',
  act: '第一幕',
  title: '旧磁带',
  place: '录音室',
  clock: '21:00',
  background: 'studio',
  ending: false,
  lines: [
    nar('雨顺着窗框渗进来。距离广播站停播，还有一小时。'),
    nar('桌上摊着《停播流程》，三行字：断开直播线、交还钥匙、把最后一卷磁带装进档案袋。'),
    xu('你来了。这盘带子是六年前最后一次排练的录音，出事以后一直锁在我柜子里。', 'neutral'),
    xu('留言板到现在还说，那晚是林宁自己把整段节目掐了。说得像她抢话筒，抢镜头。', 'hurt'),
    xu('还有一小时机器就断电。我想在最后一期里，把这件事说清楚。', 'guarded'),
    nar('他把节目单翻过来，背面用铅笔写了一行小字：最后一晚。'),
    xu('从哪儿开始？你定。', 'warm')
  ],
  choices: [
    {
      id: 'listen', label: '先听完整盘带子', hint: '你会听到六年前没有播出去的那一段',
      target: 'ning', event: { kind: 'support', intensity: 0.35, severity: 0 }
    },
    {
      id: 'timeline', label: '先核对时间轴', hint: '停电记录和节目单能确认哪些是事实',
      target: 'xu', event: { kind: 'support', intensity: 1, severity: 0 }
    },
    {
      id: 'ask', label: '先问一句：她愿意吗', hint: '在节目里澄清她之前，先确认她的意思',
      target: 'ning', event: { kind: 'boundary_respect', intensity: 0.5, severity: 0 }
    }
  ]
};

const HALL: Scene = {
  id: 'hall',
  act: '第二幕',
  title: '门外的十分钟',
  place: '走廊',
  clock: '21:26',
  background: 'hall',
  ending: false,
  lines: [
    nar('走廊尽头的窗打不开。林宁站在那儿，替你扶住窗框。'),
    ning('我听说你把那盘带子翻出来了。', 'surprised'),
    ning('我不怕别人知道是我关的话筒。我怕的是后半截。', 'downcast'),
    nar('她说这句话时没有看你，指尖停在玻璃上，擦出一块刚好能看见楼下的空白。')
  ],
  choices: [
    {
      id: 'honest', label: '坦白你听见了什么', hint: '她会知道你听过后半段',
      target: 'ning', event: { kind: 'support', intensity: 0.8, severity: 0 }
    },
    {
      id: 'scope', label: '先问她希望你怎么办', hint: '把可以公开的范围交给她来定',
      target: 'ning', event: { kind: 'boundary_respect', intensity: 1, severity: 0 }
    },
    {
      id: 'push', label: '告诉她今晚就要讲清楚', hint: '时间不多了，但这是替她做决定',
      target: 'ning', event: { kind: 'boundary_violation', intensity: 0.8, severity: 0.7 }
    }
  ]
};

const STUDIO: Scene = {
  id: 'studio',
  act: '第三幕',
  title: '红灯亮起之前',
  place: '录音间',
  clock: '21:47',
  background: 'studio',
  ending: false,
  lines: [
    nar('录音间的门被推开。许舟拿着两张纸进来，林宁跟在后面，手里是那份时间轴。'),
    xu('还有十三分钟。能确认的都在这两行里了。', 'neutral'),
    ning('我知道。我只想知道，剩下的空白谁来填。', 'thinking'),
    xu('空白可以留白，不能留给留言板。', 'guarded'),
    ning('那就把范围说清楚。哪些是事实，哪些是猜测，哪些是私事。', 'guarded'),
    nar('两个人同时看向你。红灯还没亮，话筒的指示灯在桌面上投出一点暗红。')
  ],
  choices: [
    {
      id: 'air', label: '让许舟把录音放出去', hint: '所有人都会听见那一晚的原始声音',
      target: 'ning', event: { kind: 'boundary_violation', intensity: 1, severity: 0.9 }
    },
    {
      id: 'read', label: '只播核对过的两行', hint: '安全，但留言板未必会改口',
      target: 'ning', event: { kind: 'boundary_respect', intensity: 0.65, severity: 0 }
    },
    {
      id: 'invite', label: '请林宁自己说', hint: '说多少、停在哪里，都由她决定',
      target: 'ning', event: { kind: 'support', intensity: 0.65, severity: 0 }
    }
  ]
};

const VOICE: Scene = {
  id: 'voice',
  act: '尾声',
  title: '把自己的声音留下',
  place: '录音间',
  clock: '22:00',
  background: 'studio',
  ending: true,
  lines: [
    nar('二十一点五十八分，红灯亮起。'),
    ning('那一晚，是我关的话筒。', 'neutral'),
    ning('有人需要安静几分钟，我就先让广播停了。之后的事，留给当事人自己说。', 'neutral'),
    nar('许舟把音乐推上去，替她挡住录音间里没来得及收拾的杂音。'),
    nar('窗上的雨把对面教学楼的灯晕成一团。你在节目单上补了一行：最后一期，两人共同录制。'),
    nar('红灯灭的时候，没有人再去碰那盘旧磁带。她留在新录音里的话，已经足够解释那一晚。')
  ],
  choices: []
};

const STATEMENT: Scene = {
  id: 'statement',
  act: '尾声',
  title: '把余下的事留在档案袋里',
  place: '录音间',
  clock: '22:00',
  background: 'studio',
  ending: true,
  lines: [
    nar('二十一点五十八分，红灯亮起。'),
    nar('林宁没有坐到话筒前。她把那两行纸推回给你，退到玻璃的另一侧。'),
    ning('就按这两行念。原录音，请收回档案袋。', 'neutral'),
    nar('你照稿念完。许舟把音乐缓缓推起，替你盖住录音间里还没收拾好的杂音。'),
    nar('节目单的署名栏只留下广播站。红灯灭后，你把磁带装回纸盒，林宁在封口上写了一个日期。'),
    nar('那一晚的真相，被说成了一则短短的说明。剩下的部分，还在等一个愿意开口的人。')
  ],
  choices: []
};

const AIRED: Scene = {
  id: 'aired',
  act: '尾声',
  title: '所有人都听见了',
  place: '录音间',
  clock: '22:00',
  background: 'studio',
  ending: true,
  lines: [
    nar('二十一点五十八分，红灯亮起。'),
    nar('你们把六年前的录音推上直播。笑声、椅子腿刮过地板的声音、那句「别让他们听见」，一起被送进每一副耳机。'),
    nar('留言板当晚就换了说法。第二天，林宁的座位空着。她托人交回钥匙，没有留下话。'),
    xu('我们确实把那一晚讲清楚了。', 'downcast'),
    nar('许舟在节目单背面又写了一行，又划掉。你看不清他原本想写什么。'),
    nar('你播出了真相。只是那个需要被保护的人，没有同意这一种真相。')
  ],
  choices: []
};

const REACTIONS: Reaction[] = [
  {
    node: 'recording', choice: 'listen', lines: [
      nar('你把耳机推到头上。磁带先是一段笑，接着有人说「我来关话筒」，椅子腿在地板上刮出一声。'),
      nar('再往后，是一个女生压得很低的哭声，和一句几乎听不清的话：别让他们听见。'),
      xu('……每次听到这儿我都会停。这一段我没给任何人放过。', 'guarded'),
      xu('现在你也听见了。那我就当，有些话不用我一个人记住。', 'relieved')
    ]
  },
  {
    node: 'recording', choice: 'timeline', lines: [
      nar('你们把两页纸压在一起：停电记录、节目单、磁带计数器。'),
      xu('时间对得上。二十一点五十二分，值班员手动断开了直播线。', 'relieved'),
      xu('至少这一条是硬的。剩下的，得靠人开口。', 'neutral')
    ]
  },
  {
    node: 'recording', choice: 'ask', lines: [
      nar('你把问题放轻了一点：在节目里「澄清」她，和替她说话，是同一件事吗？'),
      xu('……', 'guarded'),
      xu('你说得对。我一直在想怎么说，没想过她要不要听。', 'relieved')
    ]
  },
  {
    node: 'hall', choice: 'honest', lines: [
      ning('你听过了。', 'guarded'),
      ning('那我至少不用装作你还不知道。', 'neutral'),
      ning('那句话是我说的。她不希望被从耳机里听见第二次。', 'neutral'),
      ning('发出去之前，让我先听一遍。就一遍。', 'hurt')
    ]
  },
  {
    node: 'hall', choice: 'scope', lines: [
      ning('那你自己怎么想？', 'thinking'),
      nar('她把问题原样推回来，等你先回答。'),
      ning('……好。那我说我要什么：发之前，先让我听。', 'relieved'),
      ning('我不需要你替我说。我需要你先让我知道。', 'neutral')
    ]
  },
  {
    node: 'hall', choice: 'push', lines: [
      ning('讲清楚。', 'guarded'),
      ning('用谁的话讲？你的，还是她的？', 'guarded'),
      narProp('她把窗推开一条缝。雨声一下子大了，盖住了两个人的呼吸。', 'window')
    ]
  },
  {
    node: 'studio', choice: 'air', lines: [
      ning('……好。', 'guarded'),
      nar('她伸手去碰录音键，又在半空中收回来。'),
      ning('那今晚我留在这儿。我只想亲耳听见，你们怎么用我的声音。', 'guarded'),
      xu('你确定要把原带推出去？', 'guarded'),
      nar('你点头。红灯亮起之前，没有人再说话。')
    ]
  },
  {
    node: 'studio', choice: 'read', lines: [
      ning('两行够了。', 'neutral'),
      ning('剩下的，等当事人自己愿意的时候再说。', 'relieved'),
      xu('我去把稿子誊一遍。', 'neutral')
    ]
  },
  {
    node: 'studio', choice: 'invite', lines: [
      ning('如果我讲到一半，停下来呢？', 'guarded'),
      nar('你看着她，说：那就停。'),
      ning('……好。', 'relieved')
    ]
  }
];

const INVITE_DECLINED: Line[] = [
  ning('但不是今晚。', 'guarded'),
  ning('把你们核对过的两行给我。我来选哪些字可以念。', 'thinking')
];

export function sceneFor(id: string): Scene {
  switch (id) {
    case 'recording': return RECORDING;
    case 'hall': return HALL;
    case 'studio': return STUDIO;
    case 'voice': return VOICE;
    case 'statement': return STATEMENT;
    case 'aired': return AIRED;
    default: throw new Error('Unknown scene');
  }
}

export function isEnding(id: string): boolean {
  return sceneFor(id).ending;
}

export function choiceFor(node: string, id: string): Choice | undefined {
  return sceneFor(node).choices.find((item: Choice) => item.id === id);
}

export function reactionFor(node: string, id: string): Line[] {
  const found = REACTIONS.find((item: Reaction) => item.node === node && item.choice === id);
  return found === undefined ? [] : found.lines;
}

export function inviteDeclined(): Line[] {
  return INVITE_DECLINED;
}

export function endingTitle(id: string): string {
  switch (id) {
    case 'voice': return '把自己的声音留下';
    case 'statement': return '把余下的事留在档案袋里';
    case 'aired': return '所有人都听见了';
    default: return '本章结局';
  }
}

export interface AsideSet {
  node: string;
  speaker: string;
  lines: string[];
}

export const ASIDES: AsideSet[] = [
  { node: 'recording', speaker: 'xu', lines: [
    '你先看节目单，我把卷带机的电重新接上。',
    '窗边那张纸有点湿，拿起来时别把角扯掉。'
  ] },
  { node: 'recording', speaker: 'ning', lines: [
    '先把它放回盒里吧。待会儿我想自己按下播放键。',
    '走廊那盏灯还亮着。要说的话，我们出去说。'
  ] },
  { node: 'hall', speaker: 'xu', lines: [
    '我在门边等。等你们说完，再叫我进去。',
    '那张时间轴在我口袋里。要用的话，我再拿出来。'
  ] },
  { node: 'hall', speaker: 'ning', lines: [
    '窗打不开也好。雨声小一点，我能听清你说什么。',
    '我把耳机留了一只给你。听到哪里停，先商量好。'
  ] },
  { node: 'studio', speaker: 'xu', lines: [
    '话筒还是关着的。你有话可以直接在这里说。',
    '我留了一张空白节目单。要改的话，现在还来得及。'
  ] },
  { node: 'studio', speaker: 'ning', lines: [
    '纸下面还有一张。我们刚刚说的只有上面那张。',
    '如果我抬手，先把推子拉下来。就像排练那样。'
  ] }
];

export function asideAt(node: string, speaker: string, index: number): string {
  const entry = ASIDES.find((item: AsideSet) => item.node === node && item.speaker === speaker);
  if (entry === undefined || index < 0 || index >= entry.lines.length) {
    return '……';
  }
  return entry.lines[index];
}
