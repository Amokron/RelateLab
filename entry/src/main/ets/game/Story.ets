import type { RelationshipEvent } from './Relationship';
import type { ActorAction, Expression } from './Performance';
import { FACTS, clockText, MIC_MINUTES, GAP_MINUTES } from './Facts';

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
  action?: ActorAction;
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
  prop: string = '', action: ActorAction = 'steady'): Line {
  return { cue: cue, speaker: speaker, text: text, expression: expression, prop: prop, action: action };
}

export interface Evidence {
  id: string;
  label: string;
  text: string;
}

export const EVIDENCE: Evidence[] = [
  { id: 'program', label: '查看节目单',
    text: `六年前，${FACTS.micPause}，${FACTS.micChannel}暂停，${FACTS.micSigner}签字。${FACTS.micResume}，话筒恢复。\n节目单没写暂停原因。` },
  { id: 'control', label: '查看值班记录',
    text: `同一天，${FACTS.lineCut}，直播线路手动断开，${FACTS.lineSigner}签字。外送中止，本地录音继续。` }
];

export const INTRO_DOCS: Evidence[] = [
  { id: 'handover', label: '翻开《停播流程》与交接册',
    text: `${FACTS.powerCut} 物业断电，设备移交档案馆。末期节目与交接册需在停电前留档。\n钥匙交接人：本周实习值班。\n六年前事故原因：＿＿＿＿　签名：＿＿＿＿` }
];

const PROLOGUE: Scene = {
  id: 'prologue', act: '序章', title: '交钥匙之前', place: '广播站门口', clock: FACTS.prologue,
  background: 'hall', ending: false,
  lines: [
    nar(`${clockText(FACTS.prologue)}，广播站的灯还亮着。`),
    nar('你是刚接手一周的实习值班。'),
    nar('今夜以后，广播站归入学校档案馆。'),
    narProp('你口袋里的钥匙，今晚就要交回去。', 'thunder'),
    xu(`${clockText(FACTS.powerCut)}物业拉闸，记得在那之前交钥匙。`, 'neutral'),
    xu('最后一期节目和交接册，今晚都得落款。', 'guarded'),
    nar('许舟抱着一盘用纸绳捆好的磁带。'),
    xu('这是六年前最后一次排练的原带。', 'neutral'),
    xu('它一直锁在我柜子里。', 'thinking'),
    nar('交接册上，「事故原因」还空着。'),
    xu('填设备故障最省事。你也可以写别的。', 'guarded'),
    xu('可要是写别的，总得有一个人签字。', 'downcast'),
    narProp('先翻开停播流程和交接册，你再决定。', 'intro-doc')
  ], choices: []
};

const RECORDING: Scene = {
  id: 'recording',
  act: '第一幕',
  title: '旧磁带',
  place: '录音室',
  clock: FACTS.recording,
  background: 'studio',
  ending: false,
  lines: [
    nar('雨顺着窗框渗进来。距离广播站停播，还有一小时。'),
    nar('桌上摊着《停播流程》，三行字。'),
    nar('断开直播线、交还钥匙、把最后一卷磁带装进档案袋。'),
    xu('你来了。这盘带子是六年前最后一次排练的录音。', 'neutral'),
    xu('出事以后一直锁在我柜子里。', 'neutral'),
    beat('label', 'narration', '他把磁带平放在你面前。纸盒上有两道日期。', 'neutral', 'thunder'),
    beat('label-2', 'narration', '靠近盒口的那道被指腹磨得只剩一个「九」。'),
    beat('catalogue', 'xu', '你来收钥匙时，问过我档案该写谁的名字。'),
    beat('catalogue-2', 'xu', '广播站已经换了好几届。'),
    beat('catalogue-3', 'xu', '每届都在交接册上抄同一句话。'),
    xu('留言板到现在还说，那晚是林宁自己把整段节目掐了。', 'hurt'),
    xu('说得像她抢话筒，抢镜头。', 'hurt'),
    beat('edited', 'narration', '许舟开了留言板的旧页面。最早那条帖子只剩半张截图。'),
    beat('edited-2', 'narration', '转发的人把「话筒」写成「直播」'),
    beat('edited-3', 'narration', '往后翻，没人再问那是不是同一个开关。'),
    beat('first-listen', 'xu', '我那晚在楼下搬音箱，没看见她按开关。', 'thinking', '', 'turnAway'),
    beat('first-listen-2', 'xu', '他们把钥匙给我，说原带里有答案。', 'thinking'),
    beat('first-listen-3', 'xu', '最先听到的，究竟是录音还是传言？', 'thinking'),
    xu('机器只剩一小时。我想用最后一期澄清。', 'guarded'),
    xu('这次，能不能把证据也摆出来？', 'guarded'),
    beat('clock', 'narration', `拆机表写着，${clockText(FACTS.powerCut)}关闭总闸。`),
    beat('archive', 'narration', '最后一期节目与设备记录，要赶在断电前入档。'),
    beat('call', 'xu', '林宁今天也来了。我本来只约她还钥匙。', 'thinking'),
    beat('call-2', 'xu', '要是现在把带子拿出去，我得先回答她一句。', 'thinking'),
    beat('call-3', 'xu', '我请她来，究竟是想问她，还是想让她签字？', 'thinking'),
    beat('rewind', 'narration', '卷带机已经接了电。你可以把手伸向回放键。'),
    beat('rewind-2', 'narration', '节目单就在旁边，移到灯下就能看清。'),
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
  clock: FACTS.hall,
  background: 'hall',
  ending: false,
  lines: [
    nar('走廊尽头的窗打不开。林宁站在那儿，替你扶住窗框。'),
    ning('我听说你把那盘带子翻出来了。', 'surprised'),
    ning('我能承认是我关的话筒。我怕的是后半截。', 'downcast'),
    beat('hand', 'narration', '她把钥匙穿回钥匙圈，拇指在齿口上蹭了两下。', 'neutral', 'thunder'),
    beat('hand-2', 'narration', '录音室的门透出一线暖光，许舟没有跟到窗边。'),
    beat('why', 'ning', '那晚戴耳机的人听不到屋里的声音。', 'downcast'),
    beat('why-2', 'ning', '我摘下耳机才发现她一直没说完。', 'downcast'),
    beat('why-3', 'ning', '那声「等一下」很轻，隔着玻璃谁也没听见。', 'downcast'),
    beat('switch', 'ning', `我伸手按的是${FACTS.micChannel}。`, 'guarded'),
    beat('switch-merged', 'ning', '两次操作隔得近，交接册把它们写成了一行。', 'guarded'),
    beat('switch-returned', 'ning', '我改过一次。隔天就有人把那行字改回去了。', 'hurt', '', 'recoil'),
    beat('copy', 'narration', '她从钥匙包里抽出一张折了两折的节目单。边角已经软了。'),
    beat('copy-2', 'narration', '背面有一串圆珠笔写的时间。'),
    beat('permission', 'ning', '你可以看这张纸。我留它来记清自己做过什么。', 'thinking', '', 'handOver'),
    beat('permission-2', 'ning', '我可以说为什么按下去。', 'thinking'),
    beat('permission-3', 'ning', '我想先知道你准备用谁的名义说。', 'thinking'),
    nar('她说这句话时没有看你，指尖停在玻璃上。'),
    nar('她擦出一块刚好能看见楼下的空白。')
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
  id: 'review', act: '第二幕', title: `${GAP_MINUTES}分钟的差别`, place: '走廊', clock: FACTS.review,
  background: 'hall', ending: false,
  lines: [
    beat('folder', 'narration', '通往值班室的门没锁。许舟从半开的门里递出值班记录。'),
    beat('folder-2', 'narration', '他在门口等，你把两张纸铺在窗台上。'),
    beat('compare', 'ning', '你来核对时间，别光听我说。', 'neutral'),
    beat('compare-2', 'ning', '这张纸是我带来的。', 'neutral'),
    beat('compare-3', 'ning', '也得和另一张并排核对，对吗？', 'neutral'),
    beat('evidence', 'narration', '展开两份记录，核对时间和签字人。', 'neutral', 'evidence'),
    beat('gap', 'narration', `节目单写着${clockText(FACTS.micPause)}暂停话筒。`),
    beat('gap-cut', 'narration', `值班记录在${clockText(FACTS.lineCut)}才写下外送中止。`),
    beat('gap-sign', 'narration', '两处操作由不同的人签字。'),
    beat('recording', 'ning', `你看，${clockText(FACTS.micResume)}话筒又开了。`, 'relieved'),
    beat('recording-local', 'ning', '值班员断开外送以后，磁带还在继续转。', 'thinking'),
    beat('source', 'narration', '麦克风重新打开的那一刻，磁带上的底噪突了一下。'),
    beat('source-2', 'narration', '那之后的声音留在本地，直到今天才有人打算把它送到直播里。'),
    beat('limit', 'ning', '有人问为什么，我可以回答我的那一步。', 'guarded'),
    beat('limit-2', 'ning', '我没替别人答应公开她的话。', 'guarded'),
    beat('limit-3', 'ning', '纸上这一栏，你准备怎么写？', 'guarded'),
    beat('heading', 'narration', '便签刚好够两行。你把笔放在两份记录之间。'),
    beat('heading-2', 'narration', '两份记录已经对过，怎么留下由你决定。')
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
  clock: FACTS.studio,
  background: 'studio',
  ending: false,
  lines: [
    nar('录音间的门被推开。许舟拿着两张纸进来，林宁跟在后面。'),
    nar('林宁手里拿着刚核过的时间轴。'),
    xu('能确认的都在这两行里了。', 'neutral'),
    beat('separate', 'narration', '他把节目单放在话筒左边，把值班记录放在右边。', 'neutral', 'thunder'),
    beat('separate-2', 'narration', '中间放着那张便签，手背一碰，两张薄纸就往不同的方向滑。'),
    ning('我知道。我只想知道，剩下的空白谁来填。', 'thinking'),
    xu('空白可以留白，不能留给留言板。', 'guarded'),
    beat('draft', 'xu', '我写了三次开场。第一遍从「当时」写起。', 'thinking'),
    beat('draft-2', 'xu', '第二遍写「有人说」。', 'thinking'),
    beat('draft-3', 'xu', '一读就像留言板。现在只剩下两行。', 'thinking'),
    beat('draft-4', 'xu', '能先替我听一遍吗？', 'thinking'),
    beat('practice', 'narration', '他关掉直播推子，只把监听送进屋里的扬声器。'),
    beat('practice-gap', 'narration', `两处记录相差${GAP_MINUTES}分钟，他读完只用了半口气。`),
    beat('breath', 'ning', `这里停一下。把这${GAP_MINUTES}分钟读出来。`, 'guarded', '', 'lean'),
    beat('breath-sign', 'ning', '我按话筒时，值班员还没碰直播键。', 'guarded'),
    ning('那就把范围说清楚。哪些是事实，哪些是猜测。', 'guarded'),
    ning('哪些是私事。', 'guarded'),
    beat('stop', 'narration', '你把写好的两行朝她转过去，又摸到下面一张纸。'),
    beat('stop-2', 'narration', '第二张没有节目标题，只在最下面画了一个方框。'),
    beat('stop-3', 'narration', '许舟把它留给一句中止指令。'),
    beat('control', 'xu', '还来得及做一次中止演练。', 'warm'),
    beat('control-2', 'xu', '你们抬手，我就拉推子，让站标先顶上。', 'warm', '', 'pressKey'),
    beat('fader', 'narration', '林宁没有立刻答。她抬手试了一次，监听里只剩衰下去的底噪。', 'neutral', 'fader'),
    beat('fader-2', 'narration', '许舟等她把手放下来才推回去。', 'neutral'),
    nar('两个人同时看向你。红灯还没亮。'),
    nar('话筒的指示灯在桌面上投出一点暗红。')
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
  clock: FACTS.powerCut,
  background: 'studio',
  ending: true,
  lines: [
    narProp(`${clockText(FACTS.broadcast)}，红灯亮起。`, 'lamp-on'),
    ning('那一晚，是我关的话筒。', 'neutral'),
    ning('有人需要一点安静，我就按了暂停。', 'neutral'),
    ning('之后的事，留给当事人自己说。', 'neutral'),
    beat('precision', 'ning', `准确一点，是${FACTS.micChannel}暂停了${MIC_MINUTES}分钟。`, 'thinking'),
    beat('precision-cut', 'ning', `直播线路是后来由${FACTS.lineSigner}断开的。`, 'neutral'),
    beat('precision-files', 'ning', '两处时间都可以查到，有记录。', 'warm'),
    beat('pause', 'narration', '她读完第一张纸，拿起第二张。你的注意力落在她指节上。'),
    beat('pause-2', 'narration', '她把手平放回桌面，停的那一拍里，许舟一直等着。'),
    beat('close', 'ning', '我想留下的就是这几句。', 'warm'),
    beat('close-2', 'ning', '谢谢你们把最后一段也留给我决定。', 'warm'),
    nar('许舟把音乐推上去，替她挡住录音间里没来得及收拾的杂音。'),
    beat('response', 'narration', '曲子播到一半，留言板上有人问原录音在哪里。'),
    beat('response-2', 'narration', '紧接着有一个账号贴出了两条记录的时间。'),
    beat('response-3', 'narration', '同一个账号撤掉了昨天转发的截图。'),
    beat('work', 'xu', '先存这期节目。旧带子的权限写回原盒。', 'relieved'),
    beat('work-2', 'xu', '原带和公开稿要分开。', 'relieved'),
    beat('work-3', 'xu', '有人问起来，我会把两条记录给他看。', 'relieved'),
    nar('窗上的雨把对面教学楼的灯晕成一团。你在节目单上补了一行。'),
    nar('最后一期，两人共同录制。'),
    narProp('红灯熄灭，旧磁带留在原来的盒子里。', 'lamp-off'),
    nar('这一晚留下的，是她自己同意说的那几句。')
  ],
  choices: []
};

const STATEMENT: Scene = {
  id: 'statement',
  act: '尾声',
  title: '把余下的事留在档案袋里',
  place: '录音间',
  clock: FACTS.powerCut,
  background: 'studio',
  ending: true,
  lines: [
    narProp(`${clockText(FACTS.broadcast)}，红灯亮起。`, 'lamp-on'),
    nar('林宁没有坐到话筒前。她把那两行纸推回给你，退到玻璃的另一侧。'),
    ning('就按这两行念。原录音，请收回档案袋。', 'neutral'),
    beat('edit', 'narration', `她在「暂停」后面补上${FACTS.micChannel}。`),
    beat('edit-strike', 'narration', '她划掉「她决定停播」，把纸推到话筒边。'),
    beat('edit-read', 'narration', '你按她改的地方读，两个时点终于听得出区别。'),
    nar('你照稿念完。许舟把音乐缓缓推起。'),
    nar('音乐盖住了录音间里还没收拾好的杂音。'),
    beat('responses', 'narration', '留言板的置顶帖添上了两个时间。'),
    beat('responses-2', 'narration', '底下还有人问当晚到底发生了什么。'),
    beat('responses-3', 'narration', '管理员只附了节目单和外送记录的索引。'),
    beat('handback', 'xu', '我把下一届要抄的交接册也改了。', 'thinking'),
    beat('handback-2', 'xu', '那帮人要是还追着问，我会让他们先把两条时间读完。', 'thinking'),
    nar('节目单的署名栏只留下广播站。红灯灭后，你把磁带装回纸盒。'),
    nar('林宁在封口上写了一个日期。'),
    beat('lock', 'ning', '这盒我自己去还。交接单上是我的名字，借阅栏留空。', 'relieved'),
    beat('lock-2', 'ning', '今天这样，我能接受。', 'relieved'),
    narProp('话筒前留下的，是两行核对过的说明。', 'lamp-off'),
    nar('剩下的事，还在等一个愿意开口的人。')
  ],
  choices: []
};

const AIRED: Scene = {
  id: 'aired',
  act: '尾声',
  title: '所有人都听见了',
  place: '录音间',
  clock: FACTS.powerCut,
  background: 'studio',
  ending: true,
  lines: [
    narProp(`${clockText(FACTS.broadcast)}，红灯亮起。`, 'lamp-on'),
    nar('你们把六年前的录音推上直播。'),
    nar('笑声、椅子腿刮过地板的声音、那句「别让他们听见」'),
    nar('剪辑前的原声，涌进每一副耳机。'),
    beat('signal', 'narration', '后半段刚开始，林宁在玻璃边抬了一下手。', 'neutral', 'fader'),
    beat('signal-2', 'narration', '许舟迟了半拍才拉下推子。数字电平归零。', 'neutral'),
    beat('signal-3', 'narration', '已经发出去的那半句还留在网络回放里。', 'neutral'),
    beat('leave', 'narration', '她把便签放在两份记录的中缝，转身穿过走廊。'),
    beat('leave-2', 'narration', '玻璃上映出她侧身关门的动作，屋里再没有人去碰那张中止指令。'),
    nar('留言板当晚就换了说法。第二天，林宁的座位空着。'),
    nar('她托人交回钥匙，没有留下话。'),
    xu('我们确实把那一晚讲清楚了。', 'downcast'),
    beat('clip', 'narration', '次日上午，留言板把旧帖撤下。接替它的是一段十几秒的截录。'),
    beat('clip-2', 'narration', '有人在评论里猜后半段的声音是谁，转发的截图没有附节目单。'),
    beat('erase', 'xu', '我把站里的回放撤了。站里存的这份还能关。', 'downcast'),
    beat('erase-2', 'xu', '别人手机里的那几秒我不知道该找谁。', 'downcast'),
    beat('erase-3', 'xu', '我一直想让他们删掉那条旧帖。', 'downcast'),
    beat('erase-4', 'xu', '谁知道下一条是我们自己留下的？', 'downcast'),
    nar('许舟在节目单背面又写了一行，又划掉。你看不清他原本想写什么。'),
    narProp('你播出了真相。只是那个需要被保护的人，没有同意这一种真相。', 'lamp-off')
  ],
  choices: []
};

const REACTIONS: Reaction[] = [
  {
    node: 'recording', choice: 'listen', lines: [
      nar('你把耳机推到头上。磁带先是一段笑，接着有人说「我来关话筒」'),
      nar('椅子腿在地板上刮出一声。'),
      nar('再往后，是一个女生压得很低的哭声，和一句几乎听不清的话。'),
      nar('别让他们听见。'),
      xu('每次听到这儿，我都会停。', 'guarded'),
      xu('这一段我没给任何人放过。', 'guarded'),
      xu('现在你也听见了。这段话有人记得了。', 'relieved'),
      xu('你会把它用在哪里？', 'relieved'),
      beat('counter', 'narration', '你记下计数器上跳动的数字，把耳机从插孔里拔下来。'),
      beat('counter-2', 'narration', '这一段可以帮你核对顺序，也可以被剪到一条全新的误解里。')
    ]
  },
  {
    node: 'recording', choice: 'timeline', lines: [
      nar('你们把两页纸压在一起：停电记录、节目单、磁带计数器。'),
      xu(`${clockText(FACTS.lineCut)}，${FACTS.lineSigner}手动断开直播线。`, 'relieved'),
      xu('至少这一条是硬的。剩下的，得靠人开口。', 'neutral'),
      beat('detail', 'narration', '你沿着复写纸的刻痕对了一次签字。末尾那个「断」写得很重。'),
      beat('detail-2', 'narration', '订书钉刚好盖住了开关的名字。'),
      beat('detail-3', 'narration', '你得找到未装订的那份记录才能核对。')
    ]
  },
  {
    node: 'recording', choice: 'ask', lines: [
      nar('你问许舟，在节目里替她澄清算替她发言吗？'),
      nar('许舟的手停在回放键上。'),
      xu('……', 'guarded'),
      xu('你说得对。我一直在想怎么说，没想过她要不要听。', 'relieved'),
      beat('message', 'narration', '许舟把准备好的长消息删到只剩一句，问林宁能不能先见一面。'),
      beat('message-2', 'narration', '手机亮了一下，回复只有五个字：到窗边来说。')
    ]
  },
  {
    node: 'hall', choice: 'honest', lines: [
      beat('playback', 'narration', '你把一只耳机递给她，说明你可以把播放停在这里。'),
      beat('playback-2', 'narration', '她自己按了一下，听见那句很轻的话，随后拔掉了耳机。'),
      ning('你听过了。', 'guarded'),
      ning('那我至少不用装作你还不知道。', 'neutral'),
      ning('那句话是我说的。她不希望被从耳机里听见第二次。', 'neutral'),
      ning('发出去之前，让我先听一遍。就一遍。', 'hurt'),
      beat('listen-first', 'ning', '我还想分清两件事：有人听过，和我同意再放一遍。', 'guarded'),
      beat('listen-first-2', 'ning', '听到过的人可以问我怎么记这件事。', 'guarded'),
      beat('listen-first-3', 'ning', '放之前请再问过我。', 'guarded')
    ]
  },
  {
    node: 'hall', choice: 'scope', lines: [
      ning('那你自己怎么想？', 'thinking'),
      nar('她把问题原样推回来，等你先回答。'),
      ning('……好。那我说我要什么：发之前，先让我听。', 'relieved'),
      ning('我不需要你替我说。我需要你先让我知道。', 'neutral'),
      beat('offer', 'ning', '我只认我签的那张。另一张在走廊尽头值班室。', 'thinking'),
      beat('offer-2', 'ning', '那张表上也许还写着我没碰过的开关。', 'thinking'),
      beat('offer-3', 'ning', '今晚就得把两个时间分开。', 'thinking')
    ]
  },
  {
    node: 'hall', choice: 'push', lines: [
      ning('讲清楚。', 'guarded'),
      ning('用谁的话讲？你的，还是她的？', 'guarded'),
      beat('space', 'narration', '你往后让了半步。窗沿上那张节目单从她手边挪到你们中间。'),
      beat('space-2', 'narration', '她才把手放开。'),
      narProp('她把窗推开一条缝。雨声一下子大了，盖住了两个人的呼吸。', 'window'),
      beat('minimum', 'ning', '我只跟你核对签过字的这两张纸。', 'guarded'),
      beat('minimum-2', 'ning', '我先回去还钥匙。剩下的你们自己决定。', 'guarded')
    ]
  },
  {
    node: 'review', choice: 'agree', lines: [
      beat('readback', 'narration', '你把便签转过来，请她从头读一遍。', 'neutral', 'mark'),
      beat('readback-sign', 'narration', `她补上「暂停${MIC_MINUTES}分钟」，在修改处签字。`),
      beat('space', 'ning', '行。这两行可以读。', 'relieved'),
      beat('space-2', 'ning', '其余内容留在原带里。我回去再听一次开场。', 'relieved'),
      beat('copy', 'narration', '你撕掉便签上划坏的下半截，只把她确认过的两行带回录音间。')
    ]
  },
  {
    node: 'review', choice: 'keep', lines: [
      beat('fold', 'narration', '你把两处时间写进一张内部备忘。节目单与值班记录分别夹回袋里。', 'neutral', 'mark'),
      beat('fold-2', 'narration', '播出稿上的改动栏先空着。', 'neutral'),
      beat('carry', 'ning', '把备忘带上。要播的话，我们在话筒跟前再读一遍。', 'thinking'),
      beat('carry-2', 'ning', '我想亲耳听你们怎么断句。', 'thinking'),
      beat('return', 'narration', '林宁把钥匙顺进袋子里，跟着你往录音间走。走廊刚换上廊灯。'),
      beat('return-2', 'narration', '窗沿上两块湿痕很快失去了边界。')
    ]
  },
  {
    node: 'review', choice: 'index', lines: [
      beat('trace', 'narration', '你把原带位置加到备稿背面。那个索引只占几笔。', 'neutral', 'mark'),
      beat('trace-2', 'narration', '沿着它却可以直接找到本地录音还在继续的部分。', 'neutral'),
      beat('hold', 'ning', '你需要的是两条时间。为什么要写原带位置？', 'hurt'),
      beat('hold-2', 'ning', '有备稿的人会跳过那两条时间。', 'hurt'),
      beat('hold-3', 'ning', '我不想让人直接找到那一段。', 'hurt'),
      beat('distance', 'narration', '她把便签推回给你。回录音间的一路上，纸一直在你手上。'),
      beat('distance-2', 'narration', '她没再接过去。')
    ]
  },
  {
    node: 'studio', choice: 'air', lines: [
      ning('……好。', 'guarded'),
      nar('她伸手去碰录音键，又在半空中收回来。'),
      ning('那今晚我留在这儿。', 'guarded'),
      ning('我得亲耳听见你们怎么用我的声音。', 'guarded'),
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

export function studioRecall(review: string): Line[] {
  switch (review) {
    case 'agree':
      return [
        beat('agreed', 'ning', '这就是我在窗边签过的两行。', 'warm'),
        beat('agreed-end', 'ning', '第二个时间一读完，我就收起后面那张纸。', 'warm')
      ];
    case 'index':
      return [
        beat('indexed', 'ning', '备稿上多了原带位置。', 'hurt'),
      beat('indexed-end', 'ning', '你想让我开口，就先确认这行不会被播出。', 'guarded', '', 'withdraw')
      ];
    default:
      return [
        beat('pending', 'ning', '走廊那张只是备忘。', 'thinking'),
        beat('pending-end', 'ning', '我想先听听你们怎么读开场。', 'thinking')
      ];
  }
}

export function sceneFor(id: string): Scene {
  switch (id) {
    case 'prologue': return PROLOGUE;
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
