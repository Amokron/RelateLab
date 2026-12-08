import type { RelationshipEvent } from './Relationship';

export interface Choice {
  id: string;
  label: string;
  target: string;
  event: RelationshipEvent;
  response: string;
  expression: string;
}

export interface Scene {
  id: string;
  title: string;
  clock: string;
  speaker: string;
  portrait: string;
  background: string;
  passages: string[];
  choices: Choice[];
}

const RECORDING: Scene = {
  id: 'recording', title: '磁带倒回六年前', clock: '21:00', speaker: '许舟', portrait: 'xu',
  background: 'studio', passages: [
    '雨从窗框的缝隙渗进来。你把《停播流程》从湿掉的桌角挪开。纸上只有三行：断开直播线、归还钥匙、把最后一卷磁带装进档案袋。',
    '许舟拿着一只纸盒进来。他的眼镜上凝着水汽，手里还握着一张空白节目单。“这盘是上一届最后一次排练。后来有人说，那晚的事故是林宁自己把一整段节目掐了。”',
    '磁带转起来时，耳机里先是一阵短促的笑。接着有人说：“我来关话筒。”随后是椅子撞地的声音。那一刻你才听明白：林宁是在替当时慌得说不出话的同伴把失控的直播切掉。',
    '许舟把节目单翻过来，在背面写下“最后一晚”。“留言板下到现在还有那句话。我想今晚把事说明白。机器快收走了，你先帮我处理哪件事？”'
  ], choices: [
    { id: 'check', label: '和许舟一起核对录音时间', target: 'xu',
      event: { kind: 'support', intensity: 1, severity: 0 },
      response: '“对，这里还有停电记录。”许舟把两页纸压在一起，“谢谢你愿意先把时间对上。”', expression: 'relieved' },
    { id: 'prepare', label: '替许舟整理他愿意公开的记录', target: 'xu',
      event: { kind: 'boundary_respect', intensity: 1, severity: 0 },
      response: '许舟把写有同学姓名的那页收回去。“这一页就放我这里。其他两页都能用。”', expression: 'relieved' }
  ]
};

const HALL: Scene = {
  id: 'hall', title: '门外的十分钟', clock: '21:26', speaker: '林宁', portrait: 'ning',
  background: 'hall', passages: [
    '林宁站在走廊尽头，替你扶住一扇打不开的窗。她听完来意，把手从窗把上松开，在玻璃上擦出一块刚好能看到楼下的空白。',
    '“我不怕别人知道是我关的。”她说，“录音后半截还有一个人在哭。她当时让我答应，那些话不会被人从耳机里听见第二次。”',
    '你把时间轴停在那声椅子响之前。屏幕上，前面的排练和后面的私语挨得很近。许舟等着拿到用于核对的素材，林宁还没有决定愿不愿意参与最后一期节目。',
    '她把一只耳机摘下来放到窗台。“要核对的话，我希望你先让我听要发的那段。给我半分钟就好。”你看了眼时间，站内群已经有人在催节目单。'
  ], choices: [
    { id: 'review', label: '和林宁核对片段，只发她同意的内容', target: 'ning',
      event: { kind: 'boundary_respect', intensity: 1, severity: 0 },
      response: '林宁拖动播放头，指了指呼吸声开始之前的位置。“到这里就好。把这一段留给我再听一遍。”', expression: 'relieved' },
    { id: 'share', label: '先把原录音发到站内群，尽快请大家核对', target: 'ning',
      event: { kind: 'boundary_violation', intensity: 1, severity: 0.75 },
      response: '手机亮了一下。林宁看着群里的文件名，把耳机放回窗台。“麻烦先撤回。我刚刚已经说过，后半段不能发。”你立即撤回。', expression: 'guarded' }
  ]
};

const STUDIO: Scene = {
  id: 'studio', title: '红灯亮起之前', clock: '21:52', speaker: '林宁', portrait: 'ning',
  background: 'studio', passages: [
    '你们回到录音间。许舟把要用到的日期和节目单摊开，将磁带从机器里取了出来。他问：“如果我们今晚只说能确认的事，够不够？”',
    '你们一起写下两行：当晚由值班员中止节目，现场工作人员随后协助同伴离开。纸的空白处够写许多别的话。许舟把笔帽扣了回去。',
    '直播窗口只剩八分钟。林宁站在话筒旁边，低头看了一遍你写的开场。话筒还没打开，她的声音只有你们两个人能听到。',
    '她轻轻碰了一下桌上的录音键。“你们想怎么说？”'
  ], choices: [
    { id: 'invite', label: '邀请林宁亲自说明当晚发生了什么', target: 'ning',
      event: { kind: 'support', intensity: 0.65, severity: 0 },
      response: '', expression: 'neutral' },
    { id: 'offer', label: '把核对过的说明交给林宁，由她决定是否出声', target: 'ning',
      event: { kind: 'boundary_respect', intensity: 0.65, severity: 0 },
      response: '', expression: 'neutral' }
  ]
};

const VOICE: Scene = {
  id: 'voice', title: '把自己的声音留下', clock: '22:00', speaker: '林宁', portrait: 'ning',
  background: 'studio', choices: [], passages: [
    '林宁把稿子推回去一点。“那一晚，是我关的话筒。有人需要安静几分钟，我就先让广播停了。之后的事，留给当事人自己说。”',
    '许舟给她留了两秒空白，再把停播音乐送进推子。窗上的雨把对面教学楼的灯晕成一团。你在节目单上补上一行：最后一期，两人共同录制。',
    '最后的几秒里，没有人再去碰那盘旧磁带。林宁留在新录音里的话，已经足够解释当晚发生的事。'
  ]
};

const STATEMENT: Scene = {
  id: 'statement', title: '把余下的事留在档案袋里', clock: '22:00', speaker: '林宁', portrait: 'ning',
  background: 'studio', choices: [], passages: [
    '林宁把纸递回来，没有坐到话筒前。“这两行已经核对过，可以代读。原录音请收回档案袋。”她留在玻璃另一侧，看着你把标有日期的一页夹上谱架。',
    '你读出最后一期节目说明。许舟缓缓推起音乐，替你盖住录音间里没来得及收拾的杂音。节目单的署名栏只留下广播站。',
    '红灯灭后，你把未经公开的磁带装回纸盒。林宁在封口上签了一个日期，把盒子送进柜子最里面。'
  ]
};

export function sceneFor(id: string): Scene {
  switch (id) {
    case 'recording': return RECORDING;
    case 'hall': return HALL;
    case 'studio': return STUDIO;
    case 'voice': return VOICE;
    case 'statement': return STATEMENT;
    default: throw new Error('Unknown scene');
  }
}
