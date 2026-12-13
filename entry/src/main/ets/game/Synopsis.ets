import { clockText, FACTS } from './Facts';

export interface SynopsisCard {
  kicker: string;
  text: string;
  voiceKey: string;
}

export const SYNOPSIS: SynopsisCard[] = [
  { kicker: '六年前', text: '六年前，校园广播站在一次直播中途断了线。', voiceKey: 'synopsis_0' },
  { kicker: '六年前', text: '那晚之后，交接册上的「事故原因」一直空着。', voiceKey: 'synopsis_1' },
  { kicker: '两个人', text: '许舟留着那晚的原带，想趁最后一期把它播出去。', voiceKey: 'synopsis_2' },
  { kicker: '两个人', text: '林宁回到广播站，她只想知道哪些话会被公开。', voiceKey: 'synopsis_3' },
  { kicker: '今晚', text: '你是负责最后一晚交接的实习值班。', voiceKey: 'synopsis_4' },
  { kicker: '今晚', text: `${clockText(FACTS.powerCut)}，广播站断电；最后一期只剩一小时。`, voiceKey: 'synopsis_5' },
  { kicker: '今晚', text: '先听、先问，还是先替他们决定——留下谁的声音，由你来说。', voiceKey: 'synopsis_6' }
];
