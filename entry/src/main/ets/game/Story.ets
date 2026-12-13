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
  /** Stable suffix for a line added after the original voice assets. */
  cue?: string;
}

export interface Choice {
  id: string;
  label: string;
  hint: string;
  target: string;
  event?: RelationshipEvent;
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

function beat(cue: string, speaker: string, text: string, expression: Expression = 'neutral',
  prop: string = ''): Line {
  return { cue: cue, speaker: speaker, text: text, expression: expression, prop: prop };
}

export interface Evidence {
  id: string;
  label: string;
  text: string;
}

export const EVIDENCE: Evidence[] = [
  { id: 'program', label: '查看节目单',
    text: '六年前，21:49，三号话筒暂停，林宁签字。21:51，话筒恢复。\n节目单记录录音间的操作，没写暂停原因。' },
  { id: 'control', label: '查看值班记录',
    text: '同一天，21:52，直播线路手动断开，值班员签字。外送中止，本地录音继续。\n这张记录没有写是谁关的三号话筒。' }
];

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
    beat('label', 'narration', '他把磁带平放在你面前。纸盒上有两道日期，靠近盒口的那道被指腹磨得只剩一个「九」。'),
    beat('catalogue', 'xu', '实习生今天来收钥匙，问我档案该写谁的名字。我发现广播站每换一届，就把同一句话抄到下一本交接册里。'),
    xu('留言板到现在还说，那晚是林宁自己把整段节目掐了。说得像她抢话筒，抢镜头。', 'hurt'),
    beat('edited', 'narration', '许舟开了留言板的旧页面。最早那条帖子只剩半张截图，转发的人把「话筒」写成「直播」，再往下已经没有人问两处是不是同一个开关。'),
    beat('first-listen', 'xu', '我那晚在楼下搬音箱。后来他们把钥匙交给我，说原带里有答案。我听了好多遍，到现在还是会把听见的东西和别人后来告诉我的弄混。', 'thinking'),
    xu('还有一小时机器就断电。我想在最后一期里，把这件事说清楚。', 'guarded'),
    beat('clock', 'narration', '机柜上贴着今天的拆机表。二十二点一到，物业关总闸，最后一批节目和设备记录要在那之前存进学校的档案系统。'),
    beat('call', 'xu', '林宁今天也来了。我本来只约她还钥匙。要是现在把带子拿出去，我得先回答她一句：我请她来，究竟是想问她，还是想让她签字？', 'thinking'),
    beat('rewind', 'narration', '卷带机已经接了电。你可以把手伸向回放键，也可以先把节目单移到灯下。'),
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
    beat('hand', 'narration', '她把钥匙穿回钥匙圈，拇指在齿口上蹭了两下。录音室的门透出一线暖光，许舟没有跟到窗边。'),
    beat('why', 'ning', '那晚戴耳机的人听不到屋里的声音。我摘下耳机才发现她一直没说完。那声「等一下」很轻，隔着玻璃谁也没听见。', 'downcast'),
    beat('switch', 'ning', '我伸手按的是三号话筒。后来直播断了，两个时间隔得近，交接的时候被写成了一行。那行字我改过一次，第二天又有人改回去了。', 'guarded'),
    beat('copy', 'narration', '她从钥匙包里抽出一张折了两折的节目单。边角已经软了，背面有一串圆珠笔写的时间。'),
    beat('permission', 'ning', '你可以看看这张纸。我留它是为了记清我做过什么。至于我为什么按下去，我想先知道你准备用谁的名义说。', 'thinking'),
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

const REVIEW: Scene = {
  id: 'review', act: '第二幕', title: '三分钟的差别', place: '走廊', clock: '21:36',
  background: 'hall', ending: false,
  lines: [
    beat('folder', 'narration', '通往值班室的门没锁。许舟从半开的门里递出值班记录，在门口等你们。你把两张纸平铺在窗台上。'),
    beat('compare', 'ning', '你来对时间。我记得那天的事，可我不想让这张纸因为是我带来的，就比另一张更有分量。', 'neutral'),
    beat('evidence', 'narration', '展开两份记录，核对时间和签字人。先弄清三号话筒停过几分钟，和直播线路是怎么断的。', 'neutral', 'evidence'),
    beat('gap', 'narration', '节目单记的是话筒静音，值班记录记的是外送中止。前一个操作发生在二十一点四十九，后一个发生在五十二分，签字的人也不同。'),
    beat('recording', 'ning', '你看五十一分，话筒又开了。那天就算我没碰那个键，一分钟以后，值班员也会按他的流程断外送。磁带还会继续转。', 'relieved'),
    beat('source', 'narration', '麦克风重新打开的那一刻，磁带上的底噪突了一下。那之后的声音留在本地，直到今天才有人打算把它送到直播里。'),
    beat('limit', 'ning', '有人问为什么，我可以回答我的那一步。我没有替另一个人答应公开她说的话。纸上这一栏，你准备怎么写？', 'guarded'),
    beat('heading', 'narration', '便签很窄，刚好够两行。你可以把两个开关分开记和她确认，也可以只做内部备忘，或者把原带索引一起抄上去。')
  ],
  choices: [
    { id: 'agree', label: '把两处操作分开写，请她确认', hint: '公开稿保留时间和设备，由她确认语句',
      target: 'ning', event: { kind: 'boundary_respect', intensity: 0.45, severity: 0 } },
    { id: 'keep', label: '先做内部备忘，稿子回去再定', hint: '保留核对结果，暂时不扩大公开范围', target: 'ning' },
    { id: 'index', label: '把原带位置写进播出备稿', hint: '许舟更容易找到证据，她会担心后半段被追听',
      target: 'ning', event: { kind: 'boundary_violation', intensity: 0.35, severity: 0.35 } }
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
    beat('separate', 'narration', '他把节目单放在话筒左边，把值班记录放在右边。中间放着那张便签，手背一碰，两张薄纸就往不同的方向滑。'),
    ning('我知道。我只想知道，剩下的空白谁来填。', 'thinking'),
    xu('空白可以留白，不能留给留言板。', 'guarded'),
    beat('draft', 'xu', '我写了三次开场。第一遍写「当时因为」，往下接不上。第二遍写「有人说」，读出来跟留言板一样。我把那两行留下，你们听听看够不够。', 'thinking'),
    beat('practice', 'narration', '他关掉直播推子，只把监听送进屋里的扬声器。你听见纸响了一下。他从三号话筒读到直播线，中间有三分钟，却只用了半口气。'),
    beat('breath', 'ning', '这里停一下。把三分钟读出来，听众才知道这是两件事。我按话筒的时候，值班员的手还不在直播键上。', 'guarded'),
    ning('那就把范围说清楚。哪些是事实，哪些是猜测，哪些是私事。', 'guarded'),
    beat('stop', 'narration', '你把写好的两行朝她转过去，又摸到下面一张纸。第二张没有节目标题，只在最下面画了一个方框，许舟把它留给一句中止指令。'),
    beat('control', 'xu', '我们还来得及试一次。要是哪句话说到一半需要停，你们先抬手。我看见手就拉推子，让站标先顶上。', 'warm'),
    beat('fader', 'narration', '林宁没有立刻答。她抬手试了一次，监听里只剩衰下去的底噪。许舟等她把手放下来才推回去。', 'neutral', 'fader'),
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
    narProp('二十一点五十八分，红灯亮起。', 'lamp-on'),
    ning('那一晚，是我关的话筒。', 'neutral'),
    ning('有人需要安静几分钟，我就先让广播停了。之后的事，留给当事人自己说。', 'neutral'),
    beat('precision', 'ning', '准确一点，是三号话筒停了两分钟。直播线路是后来由值班员断开的。节目单和值班记录都在，想查的人可以去查这两处时间。', 'thinking'),
    beat('pause', 'narration', '她读完第一张纸，拿起第二张。你的注意力落在她指节上。她把手平放回桌面，停的那一拍里，许舟一直等着。'),
    beat('close', 'ning', '我想留下的是这几句话。今天说到这里就够了。谢谢你们把最后一段也留给我决定。', 'warm'),
    nar('许舟把音乐推上去，替她挡住录音间里没来得及收拾的杂音。'),
    beat('response', 'narration', '曲子播到一半，留言板上有人问原录音在哪里。紧接着有一个账号贴出了两条记录的时间，把自己昨天转发的那张截图撤了。'),
    beat('work', 'xu', '先存这期节目。旧带子的权限写回原盒，别跟公开稿放一起。之后有人来问，我就把这两条记录给他看。', 'relieved'),
    nar('窗上的雨把对面教学楼的灯晕成一团。你在节目单上补了一行：最后一期，两人共同录制。'),
    narProp('红灯灭的时候，没有人再去碰那盘旧磁带。她留在新录音里的话，已经足够解释那一晚。', 'lamp-off')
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
    narProp('二十一点五十八分，红灯亮起。', 'lamp-on'),
    nar('林宁没有坐到话筒前。她把那两行纸推回给你，退到玻璃的另一侧。'),
    ning('就按这两行念。原录音，请收回档案袋。', 'neutral'),
    beat('edit', 'narration', '她在「暂停」后面补上三号话筒，划掉草稿里「她决定停播」的那一句。你照她改的地方重读了一遍，连续两个时间点终于听得出区别。'),
    nar('你照稿念完。许舟把音乐缓缓推起，替你盖住录音间里还没收拾好的杂音。'),
    beat('responses', 'narration', '留言板的置顶帖添上了两个时间。底下还有人问当晚到底发生了什么，管理员只附了节目单和外送记录的索引。'),
    beat('handback', 'xu', '我把下一届要抄的交接册也改了。那帮人要是还追着问，我会让他们先把两条时间读完。', 'thinking'),
    nar('节目单的署名栏只留下广播站。红灯灭后，你把磁带装回纸盒，林宁在封口上写了一个日期。'),
    beat('lock', 'ning', '这盒我自己去还。交接单上是我的名字，借阅栏留空。今天这样，我能接受。', 'relieved'),
    narProp('那一晚的真相，被说成了一则短短的说明。剩下的部分，还在等一个愿意开口的人。', 'lamp-off')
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
    narProp('二十一点五十八分，红灯亮起。', 'lamp-on'),
    nar('你们把六年前的录音推上直播。笑声、椅子腿刮过地板的声音、那句「别让他们听见」，一起被送进每一副耳机。'),
    beat('signal', 'narration', '后半段刚开始，林宁在玻璃边抬了一下手。许舟看向你，迟了半拍才把推子拉下来。数字电平归零，已经发出去的那半句还留在网络回放里。', 'neutral', 'fader'),
    beat('leave', 'narration', '她把便签放在两份记录的中缝，转身穿过走廊。玻璃上映出她侧身关门的动作，屋里再没有人去碰那张中止指令。'),
    nar('留言板当晚就换了说法。第二天，林宁的座位空着。她托人交回钥匙，没有留下话。'),
    xu('我们确实把那一晚讲清楚了。', 'downcast'),
    beat('clip', 'narration', '次日上午，留言板把旧帖撤下。接替它的是一段十几秒的截录。有人在评论里猜后半段的声音是谁，转发的截图没有附节目单。'),
    beat('erase', 'xu', '我把站里的回放撤了。站里存的这份还能关，别人手机里的那几秒我不知道该找谁。原来我一直盯着一条旧帖子，没想过我们也会留下下一条。', 'downcast'),
    nar('许舟在节目单背面又写了一行，又划掉。你看不清他原本想写什么。'),
    narProp('你播出了真相。只是那个需要被保护的人，没有同意这一种真相。', 'lamp-off')
  ],
  choices: []
};

const REACTIONS: Reaction[] = [
  {
    node: 'recording', choice: 'listen', lines: [
      nar('你把耳机推到头上。磁带先是一段笑，接着有人说「我来关话筒」，椅子腿在地板上刮出一声。'),
      nar('再往后，是一个女生压得很低的哭声，和一句几乎听不清的话：别让他们听见。'),
      xu('……每次听到这儿我都会停。这一段我没给任何人放过。', 'guarded'),
      xu('现在你也听见了。那我就当，有些话不用我一个人记住。', 'relieved'),
      beat('counter', 'narration', '你记下计数器上跳动的数字，把耳机从插孔里拔下来。这一段可以帮你核对顺序，也可以被剪到一条全新的误解里。')
    ]
  },
  {
    node: 'recording', choice: 'timeline', lines: [
      nar('你们把两页纸压在一起：停电记录、节目单、磁带计数器。'),
      xu('时间对得上。二十一点五十二分，值班员手动断开了直播线。', 'relieved'),
      xu('至少这一条是硬的。剩下的，得靠人开口。', 'neutral'),
      beat('detail', 'narration', '你沿着复写纸的刻痕对了一次签字。末尾那个「断」写得很重，前面几个字刚好被订书钉盖住。要确认对象，还得找到未装订的那份记录。')
    ]
  },
  {
    node: 'recording', choice: 'ask', lines: [
      nar('你把问题放轻了一点：在节目里「澄清」她，和替她说话，是同一件事吗？'),
      xu('……', 'guarded'),
      xu('你说得对。我一直在想怎么说，没想过她要不要听。', 'relieved'),
      beat('message', 'narration', '许舟把准备好的长消息删到只剩一句，问林宁能不能先见一面。手机亮了一下，回复只有五个字：到窗边来说。')
    ]
  },
  {
    node: 'hall', choice: 'honest', lines: [
      beat('playback', 'narration', '你把一只耳机递给她，说明你可以把播放停在这里。她自己按了一下，听见那句很轻的话，随后拔掉了耳机。'),
      ning('你听过了。', 'guarded'),
      ning('那我至少不用装作你还不知道。', 'neutral'),
      ning('那句话是我说的。她不希望被从耳机里听见第二次。', 'neutral'),
      ning('发出去之前，让我先听一遍。就一遍。', 'hurt'),
      beat('listen-first', 'ning', '我还想分清两件事：有人听过，和我同意再放一遍。听到过的人可以问我怎么记这件事，放之前请再问过我。', 'guarded')
    ]
  },
  {
    node: 'hall', choice: 'scope', lines: [
      ning('那你自己怎么想？', 'thinking'),
      nar('她把问题原样推回来，等你先回答。'),
      ning('……好。那我说我要什么：发之前，先让我听。', 'relieved'),
      ning('我不需要你替我说。我需要你先让我知道。', 'neutral'),
      beat('offer', 'ning', '我只认我签的那张。另一张在走廊尽头值班室。要是上面还写着我没碰过的开关，今晚就得把两个时间分开。', 'thinking')
    ]
  },
  {
    node: 'hall', choice: 'push', lines: [
      ning('讲清楚。', 'guarded'),
      ning('用谁的话讲？你的，还是她的？', 'guarded'),
      beat('space', 'narration', '你往后让了半步。窗沿上那张节目单从她手边挪到你们中间，她才把手放开。'),
      narProp('她把窗推开一条缝。雨声一下子大了，盖住了两个人的呼吸。', 'window'),
      beat('minimum', 'ning', '我只跟你核对签过的字。说完这两张纸，我先回去还钥匙。剩下的你们自己决定。', 'guarded')
    ]
  },
  {
    node: 'review', choice: 'agree', lines: [
      beat('readback', 'narration', '你把便签转过来，请她从头读一遍。她在第一个时间点边上补上「暂停两分钟」，又把自己的名字写在修改处。', 'neutral', 'mark'),
      beat('space', 'ning', '行。这两行可以读。被我按掉的那段话，让它留在原来那盘带子里。到了桌上我再听一次开场。', 'relieved'),
      beat('copy', 'narration', '你撕掉便签上划坏的下半截，只把她确认过的两行带回录音间。')
    ]
  },
  {
    node: 'review', choice: 'keep', lines: [
      beat('fold', 'narration', '你把两处时间写进一张内部备忘。节目单与值班记录分别夹回袋里，播出稿上的改动栏先空着。', 'neutral', 'mark'),
      beat('carry', 'ning', '把备忘带上。要播的话，我们在话筒跟前再读一遍。我想亲耳听你们怎么断句。', 'thinking'),
      beat('return', 'narration', '林宁把钥匙顺进袋子里，跟着你往录音间走。走廊刚换上廊灯，窗沿上两块湿痕很快失去了边界。')
    ]
  },
  {
    node: 'review', choice: 'index', lines: [
      beat('trace', 'narration', '你把原带位置加到备稿背面。那个索引只占几笔，沿着它却可以直接找到本地录音还在继续的部分。', 'neutral', 'mark'),
      beat('hold', 'ning', '你需要的是两条时间。把位置写进去，拿到备稿的人就能跳过两条时间，直接去听我不想放的那一段。', 'hurt'),
      beat('distance', 'narration', '她把便签推回给你。回录音间的一路上，纸一直在你手上，她没再接过去。')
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

export function studioRecall(review: string): Line {
  switch (review) {
    case 'agree':
      return beat('agreed', 'ning', '这就是我在窗边念过的两行。我先确认播到哪里。等会儿许舟读到第二个时间，我会把后面那张纸收起来。', 'warm');
    case 'index':
      return beat('indexed', 'ning', '我看见备稿上多了原带的位置。现在我得先确认它会不会被念出去。你们要是想我开口，就把这件事算进去。', 'guarded');
    default:
      return beat('pending', 'ning', '走廊那张只是备忘。我会听完开场再同意。还有几分钟，先看看这两行读出来到底是什么意思。', 'thinking');
  }
}

export function sceneFor(id: string): Scene {
  switch (id) {
    case 'recording': return RECORDING;
    case 'hall': return HALL;
    case 'review': return REVIEW;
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
