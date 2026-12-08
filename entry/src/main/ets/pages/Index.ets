import { common } from '@kit.AbilityKit';
import { ChoiceResult, choose, GameState, lastResponse, newGame } from '../game/Game';
import { SaveSlot } from '../game/SaveSlot';
import { Choice, sceneFor } from '../game/Story';

const INK: string = '#101D22';
const PAPER: string = '#F2E6D9';
const ACCENT: string = '#F0BB89';
const DIM: string = '#B5BCB7';
const PANEL: string = '#1B2C31';

@Component
struct ChapterButton {
  @Prop label: string = '';
  @Prop prominent: boolean = false;
  @Prop canTap: boolean = true;
  onActivate: () => void = (): void => {};

  build() {
    Button(this.label, { type: ButtonType.Normal })
      .fontSize(14).fontWeight(FontWeight.Medium)
      .fontColor(this.prominent ? '#231A15' : PAPER)
      .backgroundColor(this.prominent ? ACCENT : PANEL)
      .border({ width: 1, color: this.prominent ? ACCENT : '#435357' })
      .borderRadius(12).constraintSize({ minHeight: 45 })
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .width('100%').enabled(this.canTap)
      .onClick((): void => { this.onActivate(); })
  }
}

@Entry
@Component
struct Index {
  @State private progress: GameState = newGame();
  @State private playing: boolean = false;
  @State private hasSave: boolean = false;
  @State private busy: boolean = true;
  @State private slotReady: boolean = false;
  @State private notice: string = '';
  @State private visualNode: string = 'recording';
  @State private expression: string = 'neutral';
  @State private response: string = '';
  @State private responseSpeaker: string = '';
  @State private showingReaction: boolean = false;
  private slot?: SaveSlot;
  private storyScroll: Scroller = new Scroller();

  aboutToAppear(): void {
    this.openSlot();
  }

  private async openSlot(): Promise<void> {
    this.busy = true;
    this.notice = '';
    try {
      this.slot = await SaveSlot.open(this.getUIContext().getHostContext() as common.UIAbilityContext);
      this.slotReady = true;
    } catch (error) {
      this.notice = '暂时无法访问本地存档。';
      this.busy = false;
      return;
    }
    try {
      const saved = await this.slot.load();
      if (saved !== undefined) {
        this.progress = saved;
        this.hasSave = true;
      }
    } catch (error) {
      this.notice = '存档无法读取。你可以开始新游戏。';
      this.hasSave = false;
    } finally {
      this.busy = false;
    }
  }

  private async begin(): Promise<void> {
    const slot = this.slot;
    if (slot === undefined || this.busy) {
      return;
    }
    this.busy = true;
    try {
      const fresh = newGame();
      await slot.save(fresh);
      this.progress = fresh;
      this.hasSave = true;
      this.enterChapter();
    } catch (error) {
      this.notice = '进度保存失败，请重试。';
    } finally {
      this.busy = false;
    }
  }

  private enterChapter(): void {
    this.notice = '';
    this.switchScene();
    this.playing = true;
  }

  private switchScene(): void {
    this.showingReaction = false;
    this.visualNode = this.progress.node;
    const previous = lastResponse(this.progress);
    this.response = previous?.text ?? '';
    this.responseSpeaker = previous?.speaker ?? '';
    this.expression = previous?.speaker === sceneFor(this.visualNode).portrait ? previous.expression : 'neutral';
    this.storyScroll.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  private confirmNewGame(): void {
    if (!this.hasSave) {
      this.begin();
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '重新开始？',
      message: '新游戏会覆盖当前进度。',
      primaryButton: { value: '取消', action: (): void => {} },
      secondaryButton: { value: '重新开始', action: (): void => { this.begin(); } }
    });
  }

  private async submit(id: string): Promise<void> {
    const slot = this.slot;
    if (slot === undefined || this.busy || this.showingReaction || this.visualNode !== this.progress.node) {
      return;
    }
    this.busy = true;
    this.notice = '';
    try {
      const result: ChoiceResult = choose(this.progress, id);
      await slot.save(result.state);
      this.progress = result.state;
      this.response = result.text;
      this.responseSpeaker = result.speaker;
      this.expression = result.expression;
      this.showingReaction = true;
      this.storyScroll.scrollTo({ xOffset: 0, yOffset: 0 });
    } catch (error) {
      this.notice = '这次选择未保存，请重试。';
    } finally {
      this.busy = false;
    }
  }

  onBackPress(): boolean {
    if (this.playing && !this.busy) {
      this.playing = false;
      return true;
    }
    return this.busy;
  }

  private chapterMarker(node: string): string {
    if (node === 'recording') {
      return '第一幕 · 录音室';
    }
    if (node === 'hall') {
      return '第二幕 · 走廊';
    }
    if (node === 'studio') {
      return '第三幕 · 直播前';
    }
    return '本章结局';
  }

  @Builder
  private Home() {
    Stack({ alignContent: Alignment.Bottom }) {
      Image($rawfile('studio.jpg')).width('100%').height('100%').objectFit(ImageFit.Cover)
      Column()
        .width('100%').height('100%')
        .linearGradient({ direction: GradientDirection.Bottom, colors: [
          ['#22101D22', 0], ['#B0101D22', 0.43], ['#FF101D22', 0.83]
        ] })
      Column({ space: 12 }) {
        Text('RelateLab  ·  互动短篇')
          .fontSize(13).fontColor(ACCENT).letterSpacing(1.8).width('100%')
        Text('停播前一小时').fontSize(38).fontWeight(FontWeight.Bold).fontColor(PAPER).width('100%')
        Text('最后一次直播还没开始。一盘旧录音，让你重新决定今晚该留下些什么。')
          .fontSize(15).lineHeight(24).fontColor(DIM).width('100%').margin({ bottom: 14 })
        if (this.hasSave) {
          ChapterButton({ label: '继续游戏', onActivate: () => this.enterChapter(), prominent: true, canTap: !this.busy })
        }
        ChapterButton({ label: this.hasSave ? '开始新游戏' : '进入广播站',
          onActivate: () => this.confirmNewGame(), prominent: !this.hasSave, canTap: !this.busy && this.slotReady })
        if (this.notice.length > 0) {
          Text(this.notice).fontSize(13).fontColor(ACCENT).width('100%')
        }
        if (!this.slotReady && !this.busy) {
          ChapterButton({ label: '重试读取存档', onActivate: () => { this.openSlot(); } })
        }
      }
      .width('100%').constraintSize({ maxWidth: 540 }).padding({ left: 26, right: 26, top: 24, bottom: 40 })
    }
    .width('100%').height('100%').backgroundColor(INK)
  }

  @Builder
  private Portrait() {
    Stack({ alignContent: Alignment.Bottom }) {
      ForEach([sceneFor(this.visualNode).background], (background: string) => {
        Image($rawfile(background + '.jpg'))
          .objectFit(ImageFit.Cover).width('100%').height('100%')
          .transition(TransitionEffect.OPACITY.animation({ duration: 270 }))
      }, (name: string) => name)
      Column().width('100%').height('100%').backgroundColor('#26101D22')
      ForEach([sceneFor(this.visualNode).portrait + '_' + this.expression], (name: string) => {
        Image($rawfile(name + '.png'))
          .objectFit(ImageFit.Contain).width('100%').height('96%')
          .transition(TransitionEffect.OPACITY.animation({ duration: 180 }))
      }, (name: string) => name)
      Row() {
        Text(sceneFor(this.visualNode).speaker).fontSize(13).fontWeight(FontWeight.Medium).fontColor(PAPER)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 }).borderRadius(8).backgroundColor('#D0101D22')
      }.width('100%').padding(10)
    }
    .width('100%').height('33%').backgroundColor(PANEL).borderRadius(14).clip(true)
  }

  @Builder
  private Chapter() {
    Column({ space: 8 }) {
      Row() {
        Button('首页', { type: ButtonType.Normal })
          .backgroundColor(PANEL).borderRadius(10).fontColor(PAPER).fontSize(13)
          .height(36).enabled(!this.busy).onClick((): void => { this.playing = false; })
        Blank()
        Text(this.chapterMarker(sceneFor(this.visualNode).id) + '   /   ' + sceneFor(this.visualNode).clock).fontSize(12).fontColor(ACCENT)
      }.width('100%')
      this.Portrait()
      Text(sceneFor(this.visualNode).title).fontSize(22).fontWeight(FontWeight.Bold).fontColor(PAPER).width('100%')
      Scroll(this.storyScroll) {
        Column({ space: 10 }) {
          if (this.response.length > 0) {
            Column({ space: 4 }) {
              Text(this.responseSpeaker === 'ning' ? '林宁的回应' : '许舟的回应')
                .fontSize(12).fontColor(ACCENT).width('100%')
              Text(this.response).fontSize(15).lineHeight(22).fontColor(PAPER).width('100%')
            }
            .backgroundColor(PANEL).borderRadius(10).padding(12).width('100%')
          }
          if (!this.showingReaction) {
            ForEach(sceneFor(this.visualNode).passages, (passage: string) => {
              Text(passage).fontSize(15).lineHeight(23).fontColor(PAPER).width('100%')
            }, (passage: string) => passage)
          }
        }.width('100%').padding({ top: 4, bottom: 8 })
      }.width('100%').layoutWeight(1).scrollBar(BarState.Auto)
      if (this.notice.length > 0) {
        Text(this.notice).fontSize(13).fontColor(ACCENT).width('100%')
      }
      if (this.showingReaction) {
        ChapterButton({ label: '继续', onActivate: () => this.switchScene(), prominent: true, canTap: !this.busy })
      } else if (sceneFor(this.visualNode).choices.length > 0) {
        ForEach(sceneFor(this.visualNode).choices, (choice: Choice) => {
          ChapterButton({ label: choice.label, onActivate: () => { this.submit(choice.id); }, canTap: !this.busy })
        }, (choice: Choice) => choice.id)
      } else {
        ChapterButton({ label: '返回首页', onActivate: () => { this.playing = false; }, prominent: true, canTap: !this.busy })
      }
    }
    .height('100%').width('100%').constraintSize({ maxWidth: 650 })
    .padding({ left: 16, right: 16, top: 12, bottom: 14 })
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.playing) {
        this.Chapter()
      } else {
        this.Home()
      }
    }.width('100%').height('100%').backgroundColor(INK)
  }
}
