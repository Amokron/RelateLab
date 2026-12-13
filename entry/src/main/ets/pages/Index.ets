import { common } from '@kit.AbilityKit';
import { mediaquery, window } from '@kit.ArkUI';
import { StageActor } from '../components/StageActor';
import { StageAtmosphere } from '../components/StageAtmosphere';
import { StageCue } from '../components/StageCue';
import { StageImage } from '../components/StageImage';
import { PropPaper } from '../components/PropPaper';
import { TapeDeck } from '../components/TapeDeck';
import { AudioDirector } from '../game/Audio';
import type { ActorAction, ActorSprite, CharacterNotes, Expression } from '../game/Performance';
import { actorPresent, notesFor, spriteFor } from '../game/Performance';
import type { GameState, LogEntry } from '../game/Game';
import {
  advance, canChoose, choose, currentLine, isLastLine, logFor, newGame, voiceKey
} from '../game/Game';
import { SaveSlot } from '../game/SaveSlot';
import { evidencePaper, unlockedTape } from '../game/Props';
import type { Choice, Evidence, Line } from '../game/Story';
import { asideAt, EVIDENCE, INTRO_DOCS, endingTitle, isEnding, sceneFor } from '../game/Story';

const INK: string = '#0D191E';
const PAPER: string = '#F4EADE';
const ACCENT: string = '#E7B27C';
const DIM: string = '#9FACA8';
const BUBBLE: string = '#F215252B';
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
  @State private xuExpr: Expression = 'neutral';
  @State private ningExpr: Expression = 'neutral';
  @State private speaking: string = '';
  @State private focusActor: string = '';
  @State private artFiles: string[] = [];
  @State private wideBackgrounds: boolean = false;
  @State private landscape: boolean = false;
  @State private foreground: boolean = true;
  @State private xuAction: ActorAction = 'steady';
  @State private ningAction: ActorAction = 'steady';
  private orientation?: mediaquery.MediaQueryListener;
  @State private asideActor: string = '';
  @State private asideText: string = '';
  @State private roleActor: string = '';
  @State private showSettings: boolean = false;
  @State private evidenceIndex: number = -1;
  @State private readEvidence: string[] = [];
  @State private tapeVisible: boolean = false;
  @State private unfoldPaper: boolean = false;
  private viewedPaper: Set<string> = new Set<string>();
  @State private introActor: string = '';
  private introduced: Set<string> = new Set<string>();
  private introTimer: number = -1;
  private focusTimer: number = -1;
  private asideCounts: Map<string, number> = new Map<string, number>();
  @State private endings: string[] = [];
  @State private unlocked: string = '';
  @State private logItems: LogEntry[] = [];
  private slot?: SaveSlot;
  private audio?: AudioDirector;
  private typeTimer: number = -1;
  private autoTimer: number = -1;
  private logScroll: Scroller = new Scroller();

  aboutToAppear(): void {
    this.orientation = this.getUIContext().getMediaQuery().matchMediaSync('(orientation: landscape)');
    this.landscape = this.orientation.matches;
    this.orientation.on('change', (result: mediaquery.MediaQueryResult): void => {
      this.landscape = result.matches;
      if (this.landscape && !this.wideBackgrounds) {
        this.clearTimers();
        this.audio?.stopVoice();
      } else {
        this.resumeReading();
      }
    });
    this.boot();
  }

  onPageShow(): void {
    this.foreground = true;
    if (this.screen === 'chapter' && this.audio !== undefined) {
      this.audio.resumeAmbience();
      this.resumeReading();
    }
  }

  onPageHide(): void {
    this.foreground = false;
    this.clearTimers();
    if (this.audio !== undefined) {
      this.audio.stopVoice();
      this.audio.pauseAmbience();
    }
  }

  aboutToDisappear(): void {
    this.orientation?.off('change');
    this.clearTimers();
    this.clearFocus();
    clearTimeout(this.introTimer);
    if (this.audio !== undefined) {
      this.audio.stopAll();
    }
  }

  private async boot(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.audio = new AudioDirector(context);
    this.readArtFiles(context);
    try {
      this.slot = await SaveSlot.open(context);
    } catch (error) {
      this.notice = '本地存档暂时不可用，本轮进度不会被保存。';
    }
    if (this.slot !== undefined) {
      await this.restoreHomeState(this.slot);
    }
    this.ready = true;
    this.busy = false;
  }

  private async restoreHomeState(slot: SaveSlot): Promise<void> {
    try {
      const saved = await slot.load();
      if (saved !== undefined) {
        this.progress = saved.state;
        this.hasSave = true;
        if (saved.rewrittenChapter) {
          this.notice = '台词已改为逐句版本，这一幕需要重读。';
        }
      }
    } catch (error) {
      this.notice = '上次存档无法读取，可以重新开始。';
    }
    await this.refreshCollection();
  }

  private async readArtFiles(context: common.UIAbilityContext): Promise<void> {
    try {
      this.artFiles = await context.resourceManager.getRawFileList('');
    } catch (error) {
      // Bundled neutral / guarded / relieved portraits remain the fallback.
    }
    try {
      const files = await context.resourceManager.getRawFileList('bg_wide');
      this.wideBackgrounds = files.includes('studio.jpg') && files.includes('hall.jpg');
    } catch (error) {
      this.wideBackgrounds = false;
    }
  }

  private async persist(): Promise<void> {
    const slot = this.slot;
    if (slot === undefined || this.progress.node === 'prologue') {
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
    this.asideCounts.clear();
    this.introduced.clear();
    this.viewedPaper.clear();
    this.progress = newGame();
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
    this.showSettings = false;
    this.roleActor = '';
    this.asideActor = '';
    this.asideText = '';
    this.xuExpr = 'neutral';
    this.ningExpr = 'neutral';
    this.clearFocus();
    this.notice = '';
    this.syncLine();
    if (this.audio !== undefined) {
      this.audio.startAmbience();
    }
  }

  private goHome(): void {
    this.clearTimers();
    clearTimeout(this.introTimer);
    this.introActor = '';
    this.tapeVisible = false;
    this.screen = 'home';
    this.showEnding = false;
    this.showLog = false;
    this.showSettings = false;
    this.roleActor = '';
    this.asideActor = '';
    this.asideText = '';
    this.clearFocus();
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

  private syncLine(): void {
    const line: Line = currentLine(this.progress);
    this.xuAction = line.speaker === 'xu' ? line.action ?? 'steady' : 'steady';
    this.ningAction = line.speaker === 'ning' ? line.action ?? 'steady' : 'steady';
    this.evidenceIndex = -1;
    this.readEvidence = [];
    if (line.speaker === 'xu') {
      this.xuExpr = line.expression;
    } else if (line.speaker === 'ning') {
      this.ningExpr = line.expression;
    }
    this.speaking = line.speaker === 'narration' ? '' : line.speaker;
    this.focusOn(this.speaking);
    this.revealed = 0;
    if (!this.introduce(line.speaker)) {
      this.startReveal(line.text.length);
    }
    if (this.audio !== undefined) {
      this.audio.playVoice(voiceKey(this.progress));
      if (line.prop === 'thunder') {
        this.audio.swellAmbience();
      }
    }
    if (isEnding(this.progress.node) && this.unlocked !== this.progress.node) {
      this.unlockEnding(this.progress.node);
    }
  }

  private introduce(speaker: string): boolean {
    if (speaker === 'narration' || this.introduced.has(speaker)) {
      return false;
    }
    this.introduced.add(speaker);
    this.introActor = speaker;
    this.introTimer = setTimeout((): void => { this.closeIntroduction(); }, 1200);
    return true;
  }

  private closeIntroduction(): void {
    clearTimeout(this.introTimer);
    this.introActor = '';
    this.resumeReading();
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
    if (!this.auto || this.showLog || this.showEnding || this.showSettings ||
      this.roleActor !== '' || this.asideActor !== '' || this.evidenceIndex !== -1 || this.introActor !== '' ||
      this.tapeVisible ||
      canChoose(this.progress) || this.awaitingEvidence()) {
      return;
    }
    this.autoTimer = setTimeout((): void => { this.advanceAutomatically(); }, 1500);
  }

  private advanceAutomatically(): void {
    this.autoTimer = -1;
    if (this.audio !== undefined && this.audio.isVoiceActive()) {
      this.autoTimer = setTimeout((): void => { this.advanceAutomatically(); }, 150);
      return;
    }
    this.tapNext();
  }

  private tapNext(): void {
    if (this.introActor !== '') {
      this.closeIntroduction();
      return;
    }
    if (this.asideActor !== '') {
      this.closeAside();
      return;
    }
    if (this.screen !== 'chapter' || this.showLog || this.showEnding || this.showSettings || this.roleActor !== '' ||
      this.evidenceIndex !== -1 || this.tapeVisible) {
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
    if (canChoose(this.progress) || this.awaitingEvidence()) {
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
    if (!this.showChoices() || this.busy || this.showLog || this.showSettings || this.roleActor !== '') {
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

  private clearFocusTimer(): void {
    if (this.focusTimer !== -1) {
      clearTimeout(this.focusTimer);
      this.focusTimer = -1;
    }
  }

  private clearFocus(): void {
    this.clearFocusTimer();
    this.focusActor = '';
  }

  private focusOn(actor: string): void {
    this.clearFocusTimer();
    if (actor === '' || actor === this.focusActor) {
      this.focusActor = actor;
      return;
    }
    this.focusActor = '';
    this.focusTimer = setTimeout((): void => {
      this.focusTimer = -1;
      this.focusActor = actor;
    }, 120);
  }

  private canInspect(actor: string): boolean {
    return this.screen === 'chapter' && !this.busy && !this.showLog && !this.showSettings &&
      this.roleActor === '' && !this.showEnding && this.evidenceIndex === -1 && this.introActor === '' && !this.tapeVisible &&
      actorPresent(this.progress.node, this.progress.line, actor);
  }

  private openAside(actor: string): boolean {
    if (!this.canInspect(actor) || this.asideActor !== '') {
      return false;
    }
    this.clearTimers();
    const id = this.progress.node + '/' + actor;
    const used = this.asideCounts.get(id) ?? 0;
    this.asideText = asideAt(this.progress.node, actor, used);
    this.asideActor = actor;
    if (this.asideText !== '……') {
      this.asideCounts.set(id, used + 1);
    }
    this.focusOn(actor);
    if (this.audio !== undefined) {
      this.audio.stopVoice();
    }
    return true;
  }

  private closeAside(): void {
    this.asideActor = '';
    this.asideText = '';
    this.focusOn(this.speaking);
    this.resumeReading();
  }

  private openRole(actor: string): void {
    if (!this.canInspect(actor) || this.asideActor !== '') {
      return;
    }
    this.clearTimers();
    this.roleActor = actor;
  }

  private openLog(): void {
    this.clearTimers();
    this.logItems = logFor(this.progress);
    this.showLog = true;
  }

  private openSettings(): void {
    this.clearTimers();
    this.showSettings = true;
  }

  private async adjustOrientation(wide: boolean): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      const mainWindow = await window.getLastWindow(context);
      this.closeDetail();
      await mainWindow.setPreferredOrientation(wide ? window.Orientation.LANDSCAPE : window.Orientation.PORTRAIT);
    } catch (error) {
      this.notice = '暂时无法更改屏幕方向。';
    }
  }

  private closeDetail(): void {
    this.roleActor = '';
    this.showSettings = false;
    this.resumeReading();
  }

  private awaitingEvidence(): boolean {
    return this.readEvidence.length < this.openableDocs().length;
  }

  private openableDocs(): Evidence[] {
    const prop = currentLine(this.progress).prop;
    if (prop === 'intro-doc') {
      return INTRO_DOCS;
    }
    return prop === 'evidence' ? EVIDENCE : [];
  }

  private openEvidence(index: number): void {
    const evidence = this.openableDocs()[index];
    this.clearTimers();
    const key = sceneFor(this.progress.node).act + '/' + evidence.id;
    this.unfoldPaper = !this.viewedPaper.has(key);
    this.viewedPaper.add(key);
    if (!this.readEvidence.includes(evidence.id)) {
      this.readEvidence = this.readEvidence.concat([evidence.id]);
    }
    this.evidenceIndex = index;
  }

  private closeEvidence(): void {
    this.evidenceIndex = -1;
    this.resumeReading();
  }

  private openTape(): void {
    this.clearTimers();
    this.audio?.stopVoice();
    this.tapeVisible = true;
  }

  private closeTape(): void {
    this.tapeVisible = false;
    this.resumeReading();
  }

  private resumeReading(): void {
    if (this.screen !== 'chapter' || this.showLog || this.showEnding ||
      this.showSettings || this.roleActor !== '' || this.asideActor !== '' || this.evidenceIndex !== -1 ||
      this.introActor !== '' || this.tapeVisible || (this.landscape && !this.wideBackgrounds)) {
      return;
    }
    const length = currentLine(this.progress).text.length;
    if (this.revealed < length && this.typeTimer === -1) {
      this.startReveal(length);
    } else if (this.revealed >= length) {
      this.scheduleAuto();
    }
  }

  private showChoices(): boolean {
    return this.asideActor === '' && canChoose(this.progress) &&
      this.revealed >= currentLine(this.progress).text.length;
  }

  onBackPress(): boolean {
    if (this.screen !== 'chapter') {
      return false;
    }
    if (this.introActor !== '') {
      this.closeIntroduction();
    } else if (this.asideActor !== '') {
      this.closeAside();
    } else if (this.tapeVisible) {
      this.closeTape();
    } else if (this.evidenceIndex !== -1) {
      this.closeEvidence();
    } else if (this.showSettings || this.roleActor !== '') {
      this.closeDetail();
    } else if (this.showLog) {
      this.showLog = false;
      this.resumeReading();
    } else {
      this.goHome();
    }
    return true;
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
    if (node === 'prologue') {
      return -1;
    }
    if (node === 'recording') {
      return 0;
    }
    if (node === 'hall' || node === 'review') {
      return 1;
    }
    if (node === 'studio') {
      return 2;
    }
    return 3;
  }

  private showStageCue(): boolean {
    const prop = currentLine(this.progress).prop;
    return prop === 'mark' || prop === 'fader' || prop === 'lamp-on' || prop === 'lamp-off';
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
      if (sceneFor(this.progress.node).background === 'studio') {
        Text('卷带机').fontSize(12).fontColor(ACCENT)
          .padding({ left: 8, right: 8, top: 9, bottom: 9 })
          .backgroundColor('#B512262B').borderRadius(9).id('tape-open')
          .onClick((): void => { this.openTape(); })
      } else {
        Blank().width(60)
      }
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 14, bottom: 6 })
  }

  @Builder
  private StagePortrait() {
    this.Stage(false)
  }

  @Builder
  private StageLandscape() {
    this.Stage(true)
  }

  private stageActive(): boolean {
    return this.foreground && !this.showLog && !this.showSettings && !this.showEnding && this.evidenceIndex === -1 &&
      this.roleActor === '' && this.introActor === '' && this.asideActor === '' && !this.tapeVisible;
  }

  private actorSprite(actor: string): ActorSprite {
    return actor === 'xu' ? spriteFor(actor, this.xuExpr, this.xuAction, this.artFiles) :
      spriteFor(actor, this.ningExpr, this.ningAction, this.artFiles);
  }

  @Builder
  private Stage(wide: boolean) {
    Stack({ alignContent: Alignment.Bottom }) {
      StageImage({
        source: (wide ? 'bg_wide/' : '') + sceneFor(this.progress.node).background + '.jpg',
        active: this.stageActive(), shot: this.progress.node, fadeOutMs: 150, fadeInMs: 270,
        dimBrightness: 0.18, testId: 'scene-background'
      })
      StageAtmosphere({
        shot: this.progress.node, room: sceneFor(this.progress.node).background, active: this.stageActive(),
        lightning: currentLine(this.progress).prop === 'thunder'
      })
      Column()
        .width('100%').height('100%')
        .linearGradient({ direction: GradientDirection.Bottom, colors: [
          ['#33101D22', 0], ['#55101D22', 0.34], ['#E6101D22', 0.72], ['#FF0D191E', 1]
        ] })
        .hitTestBehavior(HitTestMode.None)
      // A sibling below the actor hit regions. Actor gestures never bubble into the advance handler.
      Column()
        .width('100%').height('100%')
        .id('stage-advance')
        .onClick((): void => { this.tapNext(); })
      Row() {
        Stack() {
          if (actorPresent(this.progress.node, this.progress.line, 'xu')) {
            StageActor({
              actor: 'xu',
              label: '许舟',
              portrait: this.actorSprite('xu').asset, aligned: this.actorSprite('xu').fit === 'contain',
              action: this.xuAction, active: this.stageActive(),
              expression: this.xuExpr,
              focused: this.focusActor === 'xu',
              listening: (this.speaking !== '' || this.asideActor !== '') && this.focusActor !== 'xu',
              onTap: () => this.openAside('xu'),
              onHold: () => this.openRole('xu')
            })
          }
        }.width(wide ? '28%' : '50%').height('100%').clip(true).hitTestBehavior(HitTestMode.None)
        if (wide) {
          Blank().width('44%').hitTestBehavior(HitTestMode.None)
        }
        Stack() {
          if (actorPresent(this.progress.node, this.progress.line, 'ning')) {
            StageActor({
              actor: 'ning',
              label: '林宁',
              portrait: this.actorSprite('ning').asset, aligned: this.actorSprite('ning').fit === 'contain',
              action: this.ningAction, active: this.stageActive(),
              expression: this.ningExpr,
              focused: this.focusActor === 'ning',
              listening: (this.speaking !== '' || this.asideActor !== '') && this.focusActor !== 'ning',
              onTap: () => this.openAside('ning'),
              onHold: () => this.openRole('ning')
            })
          }
        }.width(wide ? '28%' : '50%').height('100%').clip(true).hitTestBehavior(HitTestMode.None)
      }
      .width('100%').height('82%').alignItems(VerticalAlign.Bottom)
      .hitTestBehavior(HitTestMode.None)
    }
    .width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  private bubbleSpeaker(): string {
    return this.asideActor !== '' ? this.asideActor : this.speaking;
  }

  @Builder
  private Bubble() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.bubbleSpeaker() !== '') {
        Row() {
          Column().width(16).height(16)
            .backgroundColor(BUBBLE)
            .border({ width: { left: 1, top: 1 }, color: '#33E7B27C' })
            .rotate({ angle: 45 })
        }
        .width('100%').height(16)
        .justifyContent(this.bubbleSpeaker() === 'ning' ? FlexAlign.End : FlexAlign.Start)
        .padding({ left: 44, right: 44 })
        .hitTestBehavior(HitTestMode.None)
      }

      Column() {
        Scroll() {
          Text(this.asideActor === '' ? this.visibleText(currentLine(this.progress)) : this.asideText)
            .fontSize(this.bubbleSpeaker() === '' ? 16 : 17)
            .lineHeight(this.bubbleSpeaker() === '' ? 27 : 30)
            .letterSpacing(0.4)
            .fontColor(this.bubbleSpeaker() === '' ? '#C9D2CE' : PAPER)
            .width('100%').textAlign(TextAlign.Start)
        }
        .width('100%').constraintSize({ maxHeight: this.bubbleSpeaker() === '' ? 81 : (this.landscape ? 90 : 120) })
        .scrollBar(BarState.Auto)
        .align(Alignment.TopStart)
      }
      .width('100%').constraintSize({ maxHeight: 208 })
      .padding({ top: 18, left: 22, right: 22, bottom: 16 })
      .backgroundColor(BUBBLE)
      .borderRadius(22)
      .border({ width: { top: 1 }, color: '#33E7B27C' })
      .margin({ top: 8 })
      .onClick((): void => { this.tapNext(); })

      if (this.bubbleSpeaker() !== '') {
        Row() {
          Text(this.speakerName(this.bubbleSpeaker()))
            .fontSize(13).fontWeight(FontWeight.Medium).fontColor('#261B14')
            .padding({ top: 4, bottom: 4, left: 10, right: 10 })
            .backgroundColor(ACCENT).borderRadius(13)
        }
        .width('100%')
        .justifyContent(this.bubbleSpeaker() === 'ning' ? FlexAlign.End : FlexAlign.Start)
        .padding({ left: 69, right: 69 }).margin({ top: -14 })
        .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .id('dialogue-bubble')
    .hitTestBehavior(HitTestMode.None)
    .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 }))
      .animation({ duration: 200, curve: Curve.EaseOut }))
  }

  @Builder
  private ActionCards() {
    Column({ space: 5 }) {
      Text('你的决定').fontSize(12).fontColor(ACCENT).width('100%').padding({ left: 3 })
      ForEach(sceneFor(this.progress.node).choices, (choice: Choice, index: number) => {
        Row({ space: 10 }) {
          Column().width(3).height(24).borderRadius(2).backgroundColor(ACCENT)
          Column({ space: 2 }) {
            Text(choice.label).fontSize(15).fontWeight(FontWeight.Medium).fontColor(PAPER).width('100%')
            Text(choice.hint).fontSize(11).fontColor('#B8C4BF').width('100%')
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text('›').fontSize(18).fontColor(ACCENT)
        }
        .width('100%').constraintSize({ minHeight: 45 })
        .padding({ left: 12, right: 11, top: 5, bottom: 5 })
        .backgroundColor('#F2203339')
        .borderRadius(12)
        .border({ width: 1, color: '#43817B6D' })
        .id('choice-' + choice.id)
        .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 10 }))
          .animation({ duration: 180, delay: index * 40, curve: Curve.EaseOut }))
        .onClick((): void => { this.pick(choice.id); })
      }, (choice: Choice) => choice.id)
    }
    .width('100%').padding({ bottom: 8 })
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private EvidenceCards() {
    Column({ space: 6 }) {
      ForEach(this.openableDocs(), (evidence: Evidence, index: number) => {
        Button(evidence.label + (this.readEvidence.includes(evidence.id) ? '  ✓' : ''), { type: ButtonType.Normal })
          .width('100%').height(46).borderRadius(12)
          .fontSize(15).fontColor(PAPER).backgroundColor('#F2203339')
          .border({ width: 1, color: '#43817B6D' })
          .id('evidence-' + evidence.id)
          .onClick((): void => { this.openEvidence(index); })
      }, (evidence: Evidence) => evidence.id)
    }.width('100%').padding({ bottom: 8 })
  }

  @Builder
  private EvidenceSheet(evidence: Evidence) {
    Column() {
      Blank().layoutWeight(1).width('100%')
        .onClick((): void => { this.closeEvidence(); })
      Column({ space: 14 }) {
        Text(evidence.label).fontSize(20).fontColor(ACCENT).width('100%')
        Text(evidence.text).fontSize(16).lineHeight(28).fontColor(PAPER).width('100%')
        this.SheetButton('返回核对', (): void => { this.closeEvidence(); })
      }
      .width('100%').constraintSize({ maxWidth: 560 })
      .padding({ left: 22, right: 22, top: 20, bottom: 24 })
      .backgroundColor(PANEL_DEEP).borderRadius({ topLeft: 22, topRight: 22 })
    }.width('100%').height('100%').backgroundColor('#99091519')
  }

  @Builder
  private TapeOverlay() {
    Column() {
      Blank().layoutWeight(1).width('100%').onClick((): void => { this.closeTape(); })
      Column() {
        TapeDeck({
          tapeKey: unlockedTape(this.progress), muted: this.muted, foreground: this.foreground,
          onClose: () => this.closeTape()
        })
      }
      .width(this.landscape ? '44%' : '62%').constraintSize({ minWidth: 268, maxWidth: 540 })
      .margin({ bottom: 18 })
    }
    .width('100%').height('100%')
    .backgroundColor('#66091519')
  }

  @Builder
  private DialogueControls() {
    Row({ space: 10 }) {
      Text(this.asideActor !== '' ? '轻点返回对白' :
        (this.showChoices() ? '选择一个行动' : (this.awaitingEvidence() ?
          (this.progress.node === 'prologue' ? '先翻开交接册' : '先查看两份记录') :
          (this.auto ? '自动播放中' : '轻点继续'))))
        .fontSize(11).fontColor('#BFCAC4')
        .height('100%').id('dialogue-next')
        .onClick((): void => { this.tapNext(); })
      Blank()
      Text('记录').fontSize(11).fontColor(ACCENT).height('100%')
        .padding({ left: 6, right: 6 }).onClick((): void => { this.openLog(); })
      Text('·').fontSize(11).fontColor(DIM).hitTestBehavior(HitTestMode.None)
      Text('设置').fontSize(11).fontColor(ACCENT).height('100%')
        .padding({ left: 6, right: 6 }).onClick((): void => { this.openSettings(); })
    }
    .width('100%').height(48).padding({ left: 4, right: 4 })
    .backgroundColor(INK)
  }

  @Builder
  private Chapter() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.landscape) {
        this.StageLandscape()
      } else {
        this.StagePortrait()
      }
      Column() {
        this.TopBar()
        if (this.showStageCue()) {
          ForEach([currentLine(this.progress).prop], (prop: string) => {
            StageCue({ cue: prop })
          }, (prop: string) => prop)
        }
        Blank().hitTestBehavior(HitTestMode.None)
        if (this.landscape && this.showChoices()) {
          Row() {
            Column() { this.ActionCards() }.width('30%').padding({ right: 12 })
          }.width('100%').justifyContent(FlexAlign.End).hitTestBehavior(HitTestMode.None)
        }
        if (this.notice.length > 0) {
          Text(this.notice).fontSize(12).fontColor(ACCENT)
            .padding({ left: 16, right: 16, bottom: 6 })
        }
        Column() {
          if (this.showChoices() && !this.landscape) {
            this.ActionCards()
          }
          if (this.asideActor === '' && this.openableDocs().length > 0 &&
            this.revealed >= currentLine(this.progress).text.length) {
            this.EvidenceCards()
          }
          ForEach([this.asideActor !== '' ? 'aside-' + this.asideActor : voiceKey(this.progress)], () => {
            this.Bubble()
          }, (key: string) => key)
          this.DialogueControls()
        }
        .width('100%').padding({ left: this.landscape ? '6%' : 16, right: this.landscape ? '6%' : 16 })
        .hitTestBehavior(HitTestMode.None)
      }
      .width('100%').height('100%').hitTestBehavior(HitTestMode.None)

      if (this.asideActor !== '') {
        Column()
          .width('100%').height('100%').id('dismiss-aside')
          .hitTestBehavior(HitTestMode.Block)
          .onClick((): void => { this.closeAside(); })
      }
    }
    .width('100%').height('100%').backgroundColor(INK)
    .constraintSize({ maxWidth: this.landscape ? '100%' : 560 })
  }

  @Builder
  private Introduction() {
    Column({ space: 5 }) {
      Text(this.speakerName(this.introActor)).fontSize(20).fontColor(PAPER)
      Text(this.introActor === 'xu' ? '末期节目负责人 · 想核对旧录音' : '当年值班员 · 想先确认公开范围')
        .fontSize(13).fontColor(ACCENT)
    }
    .padding({ left: 17, right: 17, top: 10, bottom: 11 })
    .backgroundColor(PANEL_DEEP).borderRadius(16).id('actor-introduction')
    .onClick((): void => { this.closeIntroduction(); })
  }

  @Builder
  private SheetButton(label: string, action: () => void) {
    Button(label, { type: ButtonType.Normal })
      .width('100%').height(43).borderRadius(9)
      .fontSize(14).fontColor(PAPER).backgroundColor('#284047')
      .onClick(action)
  }

  @Builder
  private RoleSection(label: string, text: string) {
    Column({ space: 5 }) {
      Text(label).fontSize(12).fontColor(ACCENT).width('100%')
      Text(text).fontSize(15).lineHeight(24).fontColor(PAPER).width('100%')
    }
    .width('100%')
  }

  private characterNotes(): CharacterNotes {
    return notesFor(this.progress.node, this.progress.line, this.roleActor);
  }

  @Builder
  private DetailSheet() {
    Column() {
      Blank().layoutWeight(1).width('100%')
        .onClick((): void => { this.closeDetail(); })
      Column({ space: 12 }) {
        Row() {
          Text(this.showSettings ? '播放设置' : this.speakerName(this.roleActor))
            .fontSize(21).fontWeight(FontWeight.Medium).fontColor(PAPER)
          Blank()
          Button('关闭', { type: ButtonType.Normal }).fontSize(13).fontColor(ACCENT)
            .height(36).backgroundColor('#0015252B')
            .onClick((): void => { this.closeDetail(); })
        }.width('100%')
        if (this.showSettings) {
          this.SheetButton(this.auto ? '关闭自动播放' : '开启自动播放', (): void => {
            this.auto = !this.auto;
          })
          this.SheetButton(this.muted ? '开启声音' : '静音', (): void => {
            this.muted = !this.muted;
            if (this.audio !== undefined) {
              this.audio.setMuted(this.muted);
            }
          })
          this.SheetButton(this.landscape ? '返回竖屏' : '预览横屏', (): void => {
            this.adjustOrientation(!this.landscape);
          })
        } else {
          Scroll() {
            Column({ space: 14 }) {
              this.RoleSection('此刻想要什么', this.characterNotes().goal)
              this.RoleSection('不能接受什么', this.characterNotes().boundary)
              this.RoleSection('何时会改变做法', this.characterNotes().reconsider)
            }.width('100%')
          }.width('100%').layoutWeight(1).scrollBar(BarState.Auto).align(Alignment.TopStart)
        }
      }
      .width('100%').height(this.showSettings ? 245 : '50%').constraintSize({ maxWidth: 560 })
      .padding({ left: 22, right: 22, top: 15, bottom: 24 })
      .backgroundColor(PANEL_DEEP).borderRadius({ topLeft: 22, topRight: 22 })
      .border({ width: { top: 1 }, color: '#33E7B27C' })
      .transition(TransitionEffect.OPACITY.animation({ duration: 200 }))
    }
    .width('100%').height('100%')
    .backgroundColor('#99091519')
  }

  @Builder
  private LogSheet() {
    Column({ space: 0 }) {
      Row() {
        Text('对白记录').fontSize(16).fontColor(PAPER).letterSpacing(1)
        Blank()
        Text('关闭').fontSize(13).fontColor(ACCENT)
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .onClick((): void => {
            this.showLog = false;
            this.resumeReading();
          })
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
  private HomeTitle() {
    Column({ space: 0 }) {
      Text('RELATELAB').fontSize(11).fontColor(ACCENT).letterSpacing(5)
      Text('停播前一小时').fontSize(40).fontWeight(FontWeight.Bold).fontColor(PAPER)
        .margin({ top: 12 })
      Column().width(34).height(1).backgroundColor('#88E7B27C').margin({ top: 18, bottom: 18 })
      Text('最后一次直播还没开始。一盘旧录音，让你重新决定今晚该留下些什么。')
        .fontSize(14).lineHeight(24).fontColor(DIM)
        .textAlign(TextAlign.Center)
    }
    .width('100%').margin({ bottom: 13 })
  }

  @Builder
  private Home() {
    Stack({ alignContent: Alignment.Bottom }) {
      Image($rawfile('studio.jpg')).width('100%').height('100%').objectFit(ImageFit.Cover)
      Column()
        .width('100%').height('100%')
        .linearGradient({ direction: GradientDirection.Bottom, colors: [
          ['#22101D22', 0], ['#990D191E', 0.40], ['#FF0D191E', 0.86]
        ] })
      Column({ space: 10 }) {
        this.HomeTitle()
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
      if (this.landscape && !this.wideBackgrounds) {
        Column({ space: 18 }) {
          Text('横屏素材准备中，请竖屏游玩')
            .textAlign(TextAlign.Center).fontColor(PAPER).fontSize(18).id('landscape-assets-needed')
          Button('返回竖屏').fontSize(14).height(42)
            .backgroundColor('#284047').fontColor(PAPER)
            .onClick((): void => { this.adjustOrientation(false); })
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      } else if (this.screen === 'chapter') {
        this.Chapter()
      } else {
        this.Home()
      }
      if (this.showLog && (!this.landscape || this.wideBackgrounds)) {
        this.LogSheet()
      }
      if ((this.roleActor !== '' || this.showSettings) && (!this.landscape || this.wideBackgrounds)) {
        this.DetailSheet()
      }
      if (this.evidenceIndex !== -1 && (!this.landscape || this.wideBackgrounds)) {
        if (this.progress.node === 'prologue') {
          this.EvidenceSheet(this.openableDocs()[this.evidenceIndex])
        } else {
          Stack() {
            PropPaper({
              document: evidencePaper(this.openableDocs()[this.evidenceIndex].id),
              animateOpen: this.unfoldPaper, onClose: () => this.closeEvidence()
            })
          }.width('100%').height('100%').backgroundColor('#66091519')
        }
      }
      if (this.tapeVisible && (!this.landscape || this.wideBackgrounds)) {
        this.TapeOverlay()
      }
      if (this.introActor !== '' && (!this.landscape || this.wideBackgrounds)) {
        this.Introduction()
      }
      if (this.showEnding && (!this.landscape || this.wideBackgrounds)) {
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
