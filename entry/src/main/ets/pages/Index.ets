import { common } from '@kit.AbilityKit';
import { AudioDirector } from '../game/Audio';
import type { GameState, LogEntry } from '../game/Game';
import {
  advance, canChoose, choose, currentLine, isLastLine, logFor, newGame, voiceKey
} from '../game/Game';
import { SaveSlot } from '../game/SaveSlot';
import type { Choice, Line } from '../game/Story';
import { endingTitle, isEnding, sceneFor } from '../game/Story';

const INK: string = '#0D191E';
const PAPER: string = '#F4EADE';
const ACCENT: string = '#E7B27C';
const DIM: string = '#9FACA8';
const PANEL: string = '#1A2B31';
const PANEL_DEEP: string = '#122026';

@Entry
@Component
struct Index {
  @State private progress: GameState = newGame();
  @State private screen: string = 'home';
  @State private ready: boolean = false;
  @State private hasSave: boolean = false;
  @State private busy: boolean = true;
  @State private notice: string = '';
  @State private revealed: number = 0;
  @State private auto: boolean = false;
  @State private muted: boolean = false;
  @State private showLog: boolean = false;
  @State private showEnding: boolean = false;
  @State private xuExpr: string = 'neutral';
  @State private ningExpr: string = 'neutral';
  @State private speaking: string = '';
  @State private bgFront: string = 'studio';
  @State private bgBack: string = 'studio';
  @State private bgOpacity: number = 1;
  @State private endings: string[] = [];
  @State private unlocked: string = '';
  @State private logItems: LogEntry[] = [];
  private slot?: SaveSlot;
  private audio?: AudioDirector;
  private typeTimer: number = -1;
  private autoTimer: number = -1;
  private logScroll: Scroller = new Scroller();

  aboutToAppear(): void {
    this.boot();
  }

  onPageShow(): void {
    if (this.screen === 'chapter' && this.audio !== undefined) {
      this.audio.resumeAmbience();
    }
  }

  onPageHide(): void {
    this.clearTimers();
    if (this.audio !== undefined) {
      this.audio.pauseAmbience();
    }
  }

  aboutToDisappear(): void {
    this.clearTimers();
    if (this.audio !== undefined) {
      this.audio.stopAll();
    }
  }

  private async boot(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.audio = new AudioDirector(context);
    try {
      this.slot = await SaveSlot.open(context);
      this.ready = true;
      const saved = await this.slot.load();
      if (saved !== undefined) {
        this.progress = saved;
        this.hasSave = true;
      }
      this.endings = await this.slot.endings();
    } catch (error) {
      this.notice = '本地存档暂时不可用，本轮进度不会被保存。';
      this.ready = true;
    }
    this.busy = false;
  }

  private async persist(): Promise<void> {
    const slot = this.slot;
    if (slot === undefined) {
      return;
    }
    try {
      await slot.save(this.progress);
      this.hasSave = true;
    } catch (error) {
      this.notice = '这次进度没能保存。';
    }
  }

  private begin(): void {
    this.progress = newGame();
    this.hasSave = true;
    this.notice = '';
    this.enterChapter();
    this.persist();
  }

  private confirmNewGame(): void {
    if (!this.hasSave) {
      this.begin();
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '重新开始？',
      message: '新的一轮会覆盖当前进度。已解锁的结局会保留。',
      primaryButton: { value: '取消', action: (): void => {} },
      secondaryButton: { value: '重新开始', action: (): void => { this.begin(); } }
    });
  }

  private enterChapter(): void {
    this.screen = 'chapter';
    this.showEnding = false;
    this.showLog = false;
    this.notice = '';
    this.syncBackground();
    this.syncLine();
    if (this.audio !== undefined) {
      this.audio.startAmbience();
    }
  }

  private goHome(): void {
    this.clearTimers();
    this.screen = 'home';
    this.showEnding = false;
    this.showLog = false;
    if (this.audio !== undefined) {
      this.audio.stopVoice();
      this.audio.pauseAmbience();
    }
    this.refreshCollection();
  }

  private async refreshCollection(): Promise<void> {
    const slot = this.slot;
    if (slot === undefined) {
      return;
    }
    try {
      this.endings = await slot.endings();
    } catch (error) {
      // Keep the last known collection if the store is unavailable.
    }
  }

  private syncBackground(): void {
    const background: string = sceneFor(this.progress.node).background;
    if (background === this.bgFront) {
      return;
    }
    this.bgBack = this.bgFront;
    this.bgFront = background;
    this.bgOpacity = 0;
    animateTo({ duration: 420, curve: Curve.EaseOut }, (): void => {
      this.bgOpacity = 1;
    });
  }

  private syncLine(): void {
    const line: Line = currentLine(this.progress);
    this.syncBackground();
    if (line.speaker === 'xu') {
      this.xuExpr = line.expression;
    } else if (line.speaker === 'ning') {
      this.ningExpr = line.expression;
    }
    this.speaking = line.speaker === 'narration' ? '' : line.speaker;
    this.revealed = 0;
    this.startReveal(line.text.length);
    if (this.audio !== undefined) {
      if (line.speaker === 'narration') {
        this.audio.stopVoice();
      } else {
        this.audio.playVoice(voiceKey(this.progress));
      }
    }
    if (isEnding(this.progress.node) && this.unlocked !== this.progress.node) {
      this.unlockEnding(this.progress.node);
    }
  }

  private async unlockEnding(id: string): Promise<void> {
    this.unlocked = id;
    const slot = this.slot;
    if (slot === undefined) {
      return;
    }
    try {
      await slot.unlock(id);
      this.endings = await slot.endings();
    } catch (error) {
      // An unlock that cannot be stored still counts for this run.
      this.endings = this.endings.slice();
    }
  }

  private startReveal(length: number): void {
    this.clearTypeTimer();
    this.typeTimer = setInterval((): void => {
      if (this.revealed < length) {
        this.revealed = this.revealed + 1;
      } else {
        this.clearTypeTimer();
        this.scheduleAuto();
      }
    }, 28);
  }

  private clearTypeTimer(): void {
    if (this.typeTimer !== -1) {
      clearInterval(this.typeTimer);
      this.typeTimer = -1;
    }
  }

  private clearAutoTimer(): void {
    if (this.autoTimer !== -1) {
      clearTimeout(this.autoTimer);
      this.autoTimer = -1;
    }
  }

  private clearTimers(): void {
    this.clearTypeTimer();
    this.clearAutoTimer();
  }

  private scheduleAuto(): void {
    this.clearAutoTimer();
    if (!this.auto || this.showLog || this.showEnding) {
      return;
    }
    this.autoTimer = setTimeout((): void => {
      this.autoTimer = -1;
      this.tapNext();
    }, 1500);
  }

  private tapNext(): void {
    if (this.screen !== 'chapter' || this.showLog || this.showEnding) {
      return;
    }
    if (this.busy) {
      return;
    }
    const line: Line = currentLine(this.progress);
    if (this.revealed < line.text.length) {
      this.revealed = line.text.length;
      this.clearTypeTimer();
      this.scheduleAuto();
      return;
    }
    if (canChoose(this.progress)) {
      return;
    }
    if (isEnding(this.progress.node) && isLastLine(this.progress)) {
      this.openEnding();
      return;
    }
    const next: GameState = advance(this.progress);
    if (next.line === this.progress.line && next.node === this.progress.node) {
      return;
    }
    const moved: boolean = next.node !== this.progress.node;
    this.progress = next;
    if (moved) {
      this.unlocked = '';
    }
    this.syncLine();
    this.persist();
  }

  private pick(id: string): void {
    if (!canChoose(this.progress)) {
      return;
    }
    this.clearAutoTimer();
    try {
      const next: GameState = choose(this.progress, id);
      this.progress = next;
      this.syncLine();
      this.persist();
    } catch (error) {
      this.notice = '这个选项现在不可用。';
    }
  }

  private openEnding(): void {
    this.clearTimers();
    this.showEnding = true;
    if (this.audio !== undefined) {
      this.audio.stopVoice();
    }
  }

  private speakerName(speaker: string): string {
    if (speaker === 'xu') {
      return '许舟';
    }
    if (speaker === 'ning') {
      return '林宁';
    }
    return '';
  }

  private chapterCaption(): string {
    const scene = sceneFor(this.progress.node);
    if (scene.ending) {
      return '尾声 · ' + scene.clock;
    }
    return scene.act + ' · ' + scene.place + ' ' + scene.clock;
  }

  private visibleText(line: Line): string {
    if (this.revealed >= line.text.length) {
      return line.text;
    }
    return line.text.substring(0, this.revealed);
  }

  private actIndex(): number {
    const node: string = this.progress.node;
    if (node === 'recording') {
      return 0;
    }
    if (node === 'hall') {
      return 1;
    }
    if (node === 'studio') {
      return 2;
    }
    return 3;
  }

  @Builder
  private Dots() {
    Row({ space: 6 }) {
      ForEach([0, 1, 2], (item: number) => {
        Circle()
          .width(this.actIndex() === item ? 7 : 5)
          .height(this.actIndex() === item ? 7 : 5)
          .fill(this.actIndex() >= item ? ACCENT : '#4A5B60')
          .opacity(this.actIndex() === item ? 1 : 0.7)
      }, (item: number) => item.toString())
    }
  }

  @Builder
  private TopBar() {
    Row() {
      Text('‹  返回')
        .fontSize(14).fontColor(PAPER).opacity(0.9)
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .borderRadius(10).backgroundColor('#6612262B')
        .onClick((): void => { this.goHome(); })
      Blank()
      Column({ space: 4 }) {
        this.Dots()
        Text(this.chapterCaption()).fontSize(11).fontColor(DIM)
      }
      Blank()
      Row({ space: 8 }) {
        Text(this.muted ? '静音' : '声音')
          .fontSize(13).fontColor(this.muted ? ACCENT : PAPER).opacity(0.9)
          .padding({ left: 10, right: 10, top: 8, bottom: 8 })
          .borderRadius(10).backgroundColor('#6612262B')
          .onClick((): void => {
            this.muted = !this.muted;
            if (this.audio !== undefined) {
              this.audio.setMuted(this.muted);
            }
          })
        Text('记录')
          .fontSize(13).fontColor(PAPER).opacity(0.9)
          .padding({ left: 10, right: 10, top: 8, bottom: 8 })
          .borderRadius(10).backgroundColor('#6612262B')
          .onClick((): void => {
            this.logItems = logFor(this.progress);
            this.showLog = true;
            this.clearAutoTimer();
          })
      }
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 14, bottom: 6 })
  }

  @Builder
  private Stage() {
    Stack({ alignContent: Alignment.Bottom }) {
      Image($rawfile(this.bgBack + '.jpg'))
        .width('100%').height('100%').objectFit(ImageFit.Cover)
      Image($rawfile(this.bgFront + '.jpg'))
        .width('100%').height('100%').objectFit(ImageFit.Cover).opacity(this.bgOpacity)
      Column()
        .width('100%').height('100%')
        .linearGradient({ direction: GradientDirection.Bottom, colors: [
          ['#33101D22', 0], ['#55101D22', 0.34], ['#E6101D22', 0.72], ['#FF0D191E', 1]
        ] })
      Row() {
        Stack({ alignContent: Alignment.Bottom }) {
          Image($rawfile('xu_' + this.xuExpr + '.png'))
            .width('100%').height('100%').objectFit(ImageFit.Cover)
            .opacity(this.speaking === 'xu' || this.speaking === '' ? 1 : 0.45)
            .translate({ y: this.speaking === 'xu' ? -10 : 0 })
            .animation({ duration: 220, curve: Curve.EaseOut })
            .transition(TransitionEffect.OPACITY.animation({ duration: 180 }))
        }
        .width('50%').height('100%').clip(true)

        Stack({ alignContent: Alignment.Bottom }) {
          Image($rawfile('ning_' + this.ningExpr + '.png'))
            .width('100%').height('100%').objectFit(ImageFit.Cover)
            .opacity(this.speaking === 'ning' || this.speaking === '' ? 1 : 0.45)
            .translate({ y: this.speaking === 'ning' ? -10 : 0 })
            .animation({ duration: 220, curve: Curve.EaseOut })
            .transition(TransitionEffect.OPACITY.animation({ duration: 180 }))
        }
        .width('50%').height('100%').clip(true)
      }
      .width('100%').height('82%').alignItems(VerticalAlign.Bottom)
    }
    .width('100%').height('100%')
  }

  @Builder
  private DialogueCard() {
    Column({ space: 0 }) {
      if (canChoose(this.progress)) {
        Row({ space: 7 }) {
          Column().width(3).height(13).borderRadius(2).backgroundColor(ACCENT)
          Text('你的决定').fontSize(14).fontColor(ACCENT).letterSpacing(1)
        }
        .width('100%').height(20)

        Column({ space: 8 }) {
          ForEach(sceneFor(this.progress.node).choices, (choice: Choice, index: number) => {
            Row({ space: 12 }) {
              Text(index < 9 ? '0' + (index + 1).toString() : (index + 1).toString())
                .fontSize(11).fontColor(ACCENT).opacity(0.85).width(18)
              Column({ space: 2 }) {
                Text(choice.label).fontSize(15).fontColor(PAPER).width('100%')
                Text(choice.hint).fontSize(11).fontColor(DIM).width('100%')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text('›').fontSize(18).fontColor(ACCENT).opacity(0.8)
            }
            .width('100%')
            .padding({ left: 14, right: 12, top: 9, bottom: 9 })
            .backgroundColor('#1B2F35')
            .borderRadius(13)
            .border({ width: 1, color: '#2E4B555A' })
            .onClick((): void => { this.pick(choice.id); })
          }, (choice: Choice) => choice.id)
        }
        .width('100%').margin({ top: 6 })
      } else {
        Row() {
          if (currentLine(this.progress).speaker === 'narration') {
            Text('旁白').fontSize(11).fontColor(DIM).letterSpacing(2)
          } else {
            Row({ space: 7 }) {
              Column().width(3).height(13).borderRadius(2).backgroundColor(ACCENT)
              Text(this.speakerName(currentLine(this.progress).speaker))
                .fontSize(14).fontColor(ACCENT).letterSpacing(1)
            }
          }
          Blank()
          if (this.auto) {
            Text('自动').fontSize(10).fontColor(ACCENT).opacity(0.85)
          }
        }
        .width('100%').height(20)

        Scroll() {
          Text(this.visibleText(currentLine(this.progress)))
            .fontSize(17).lineHeight(30).fontColor(PAPER)
            .letterSpacing(0.4)
            .width('100%')
            .textAlign(TextAlign.Start)
        }
        .width('100%').height(140)
        .scrollBar(BarState.Off)
        .align(Alignment.TopStart)
        .margin({ top: 8 })

        Row() {
          Text(this.auto ? '自动播放中' : '轻点空白处继续')
            .fontSize(11).fontColor(DIM).opacity(0.85)
          Blank()
          if (this.auto) {
            Text('停止').fontSize(11).fontColor(ACCENT)
              .onClick((): void => {
                this.auto = false;
                this.clearAutoTimer();
              })
          } else {
            Text('自动').fontSize(11).fontColor(ACCENT)
              .onClick((): void => {
                this.auto = true;
                if (this.revealed >= currentLine(this.progress).text.length) {
                  this.scheduleAuto();
                }
              })
          }
        }
        .width('100%').margin({ top: 4 })
      }
    }
    .width('100%').height(236)
    .padding({ left: 22, right: 22, top: 14, bottom: 14 })
    .backgroundColor('#F715252B')
    .borderRadius({ topLeft: 24, topRight: 24 })
    .border({ width: { top: 1 }, color: '#33E7B27C' })
    .shadow({ radius: 22, color: '#66000000', offsetY: -6 })
  }

  @Builder
  private Chapter() {
    Stack({ alignContent: Alignment.Bottom }) {
      this.Stage()
      Column() {
        this.TopBar()
        Blank()
        if (this.notice.length > 0) {
          Text(this.notice).fontSize(12).fontColor(ACCENT)
            .padding({ left: 18, right: 18, bottom: 8 })
        }
        this.DialogueCard()
      }
      .width('100%').height('100%')
    }
    .width('100%').height('100%').backgroundColor(INK)
    .constraintSize({ maxWidth: 560 })
    .onClick((): void => { this.tapNext(); })
  }

  @Builder
  private LogSheet() {
    Column({ space: 0 }) {
      Row() {
        Text('对白记录').fontSize(16).fontColor(PAPER).letterSpacing(1)
        Blank()
        Text('关闭').fontSize(13).fontColor(ACCENT)
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .onClick((): void => { this.showLog = false; })
      }
      .width('100%').padding({ left: 20, right: 12, top: 16, bottom: 10 })

      Scroll(this.logScroll) {
        Column({ space: 14 }) {
          ForEach(this.logItems, (entry: LogEntry, index: number) => {
            Column({ space: 4 }) {
              if (index === 0 || this.logItems[index - 1].scene !== entry.scene) {
                Row({ space: 8 }) {
                  Column().width(2).height(12).backgroundColor(ACCENT).borderRadius(1)
                  Text(entry.scene).fontSize(11).fontColor(ACCENT).letterSpacing(1)
                }.margin({ top: 6, bottom: 2 })
              }
              Text(entry.speaker === 'narration' ? '旁白' : this.speakerName(entry.speaker))
                .fontSize(10).fontColor(DIM)
              Text(entry.text).fontSize(14).lineHeight(24).fontColor(PAPER).opacity(0.92)
            }
            .width('100%').alignItems(HorizontalAlign.Start)
          }, (entry: LogEntry, index: number) => index.toString())
        }
        .width('100%').padding({ left: 20, right: 20, bottom: 28 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
    }
    .width('100%').height('100%')
    .backgroundColor('#FA0C171B')
    .transition(TransitionEffect.OPACITY.animation({ duration: 180 }))
  }

  @Builder
  private EndingCard() {
    Column({ space: 0 }) {
      Text('本章结束').fontSize(11).fontColor(DIM).letterSpacing(3)
      Text(endingTitle(this.progress.node))
        .fontSize(26).fontColor(PAPER).fontWeight(FontWeight.Bold)
        .margin({ top: 10 }).textAlign(TextAlign.Center)
      Column().width(28).height(1).backgroundColor('#66E7B27C').margin({ top: 14, bottom: 14 })
      Text('结局收集  ' + this.endings.length + ' / 3')
        .fontSize(12).fontColor(ACCENT)
      Text('同一晚的另一种选择，会留下另一段录音。')
        .fontSize(12).fontColor(DIM).margin({ top: 8 })
      Column({ space: 10 }) {
        Button('再走一遍', { type: ButtonType.Normal })
          .width('100%').height(46).borderRadius(14)
          .fontSize(15).fontColor('#241A12').backgroundColor(ACCENT)
          .onClick((): void => { this.begin(); })
        Button('回到首页', { type: ButtonType.Normal })
          .width('100%').height(46).borderRadius(14)
          .fontSize(15).fontColor(PAPER).backgroundColor('#00000000')
          .border({ width: 1, color: '#4A5B60' })
          .onClick((): void => { this.goHome(); })
      }
      .width('100%').margin({ top: 26 })
    }
    .width('86%').constraintSize({ maxWidth: 460 })
    .padding({ left: 24, right: 24, top: 28, bottom: 24 })
    .backgroundColor('#F214242A')
    .borderRadius(22)
    .border({ width: 1, color: '#33E7B27C' })
    .onClick((): void => {})
  }

  @Builder
  private HomeArt() {
    Stack({ alignContent: Alignment.Bottom }) {
      Image($rawfile('studio.jpg')).width('100%').height('100%').objectFit(ImageFit.Cover)
      Column()
        .width('100%').height('100%')
        .linearGradient({ direction: GradientDirection.Bottom, colors: [
          ['#66101D22', 0], ['#CC0D191E', 0.45], ['#FF0D191E', 0.78]
        ] })
      Column({ space: 0 }) {
        Text('RELATELAB').fontSize(11).fontColor(ACCENT).letterSpacing(5)
        Text('停播前一小时').fontSize(40).fontWeight(FontWeight.Bold).fontColor(PAPER)
          .margin({ top: 12 })
        Column().width(34).height(1).backgroundColor('#88E7B27C').margin({ top: 18, bottom: 18 })
        Text('最后一次直播还没开始。一盘旧录音，让你重新决定今晚该留下些什么。')
          .fontSize(14).lineHeight(24).fontColor(DIM)
      }
      .width('100%').padding({ left: 26, right: 26 })
      .margin({ bottom: 34 })
    }
    .width('100%').height('100%')
    .backgroundColor(INK)
  }

  @Builder
  private Home() {
    Stack({ alignContent: Alignment.Bottom }) {
      this.HomeArt()
      Column({ space: 10 }) {
        if (this.hasSave) {
          Button('继续收听', { type: ButtonType.Normal })
            .width('100%').height(50).borderRadius(15)
            .fontSize(16).fontColor('#241A12').backgroundColor(ACCENT)
            .onClick((): void => { this.enterChapter(); })
          Button('从头开始', { type: ButtonType.Normal })
            .width('100%').height(50).borderRadius(15)
            .fontSize(15).fontColor(PAPER).backgroundColor('#331A2B31')
            .border({ width: 1, color: '#4A5B60' })
            .onClick((): void => { this.confirmNewGame(); })
        } else {
          Button('进入广播站', { type: ButtonType.Normal })
            .width('100%').height(50).borderRadius(15)
            .fontSize(16).fontColor('#241A12').backgroundColor(ACCENT)
            .enabled(this.ready && !this.busy)
            .onClick((): void => { this.confirmNewGame(); })
        }
        Row({ space: 6 }) {
          Text('结局收集').fontSize(11).fontColor(DIM).letterSpacing(1)
          Text(this.endings.length + ' / 3').fontSize(11).fontColor(ACCENT)
        }.margin({ top: 6 })
        if (this.notice.length > 0) {
          Text(this.notice).fontSize(12).fontColor(ACCENT).textAlign(TextAlign.Center)
        }
      }
      .width('100%').constraintSize({ maxWidth: 460 })
      .padding({ left: 24, right: 24, bottom: 30 })
    }
    .width('100%').height('100%').backgroundColor(INK)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.screen === 'chapter') {
        this.Chapter()
      } else {
        this.Home()
      }
      if (this.showLog) {
        this.LogSheet()
      }
      if (this.showEnding) {
        Column() {
          this.EndingCard()
        }
        .width('100%').height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#B30A1418')
      }
    }
    .width('100%').height('100%').backgroundColor(INK)
  }
}
