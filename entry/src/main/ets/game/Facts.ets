interface BroadcastFacts {
  prologue: string;
  recording: string;
  hall: string;
  review: string;
  studio: string;
  broadcast: string;
  micPause: string;
  micResume: string;
  lineCut: string;
  powerCut: string;
  micChannel: string;
  micSigner: string;
  lineSigner: string;
}

export const FACTS: BroadcastFacts = {
  prologue: '20:47',
  recording: '21:00',
  hall: '21:26',
  review: '21:36',
  studio: '21:47',
  broadcast: '21:58',
  micPause: '21:49',
  micResume: '21:51',
  lineCut: '21:52',
  powerCut: '22:00',
  micChannel: '三号话筒',
  micSigner: '林宁',
  lineSigner: '值班员'
};

function chineseNumber(value: number): string {
  const digits = '零一二三四五六七八九';
  const tens = Math.floor(value / 10);
  const ones = value % 10;
  if (tens === 0) {
    return digits.charAt(ones);
  }
  return (tens === 1 ? '' : digits.charAt(tens)) + '十' + (ones === 0 ? '' : digits.charAt(ones));
}

export function clockText(time: string): string {
  const minutes = Number(time.slice(3));
  return chineseNumber(Number(time.slice(0, 2))) + '点' +
    (minutes === 0 ? '' : chineseNumber(minutes) + '分');
}

export function minutesBetween(first: string, last: string): number {
  return (Number(last.slice(0, 2)) - Number(first.slice(0, 2))) * 60 +
    Number(last.slice(3)) - Number(first.slice(3));
}

export const MIC_MINUTES: string = chineseNumber(minutesBetween(FACTS.micPause, FACTS.micResume));
export const GAP_MINUTES: string = chineseNumber(minutesBetween(FACTS.micPause, FACTS.lineCut));
