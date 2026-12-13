import { common } from '@kit.AbilityKit';
import { mediaquery, window } from '@kit.ArkUI';
import { OpeningFilm } from '../components/OpeningFilm';
import { StageActor } from '../components/StageActor';
import { StageAtmosphere } from '../components/StageAtmosphere';
import { StageCue } from '../components/StageCue';
import { StageImage } from '../components/StageImage';
import { PropPaper } from '../components/PropPaper';
import { TapeDeck } from '../components/TapeDeck';
import { SynopsisView } from '../components/SynopsisView';
import { AudioDirector } from '../game/Audio';
import { FACTS } from '../game/Facts';
import type { ActorAction, CharacterNotes, Expression } from '../game/Performance';
import { actorPresent, notesFor } from '../game/Performance';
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
const LIN_ACCENT: string = '#B6D2C7';
const DIALOGUE_TAP_INTERVAL: number = 320;

type Screen = 'home' | 'film' | 'synopsis' | 'briefing' | 'chapter';
type SynopsisReturn = 'briefing' | 'home';
type AdvanceSource = 'stage' | 'dialogue' | 'control';

@Entry
@Component
struct Index {
  @State private progress: GameState = newGame();
  @State private screen: Screen = 'home';
  @State private synopsisBackRequest: number = 0;
  private synopsisReturn: SynopsisReturn = 'home';
  private filmSeen: boolean = false;
  @State private ready: boolean = false;
  @State private hasSave: boolean = false;
  @State private busy: boolean = true;
  @State private notice: string = '';
  @State private revealed: number = 0;
  @State private voicePlaying: boolean = false;
  @State private auto: boolean = false;
  @State private muted: boolean = false;
  @State private showLog: boolean = false;
  @State private showEnding: boolean = false;
  @State private xuExpr: Expression = 'neutral';
  @State private ningExpr: Expression = 'neutral';
  @State private speaking: string = '';
  @State private focusActor: string = '';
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
  private voiceStarted: boolean = false;
  private voiceCompleted: boolean = false;
  private typeTimer: number = -1;
  private autoTimer: number = -1;
  private lastDialogueTap: number = 0;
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
    this.resumeReading();
  }

  onPageHide(): void {
    this.foreground = false;
    this.clearTimers();
    this.audio?.stopVoice();
  }

  aboutToDisappear(): void {
    this.orientation?.off('change');
    this.clearTimers();
    this.clearFocus();
    clearTimeout(this.introTimer);
    this.audio?.stopVoice();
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
      this.filmSeen = await this.slot.hasSeenFilm();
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
      this.openNewGame();
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '重新开始？',
      message: '新的一轮会覆盖当前进度。已解锁的结局会保留。',
      primaryButton: { value: '取消', action: (): void => {} },
      secondaryButton: { value: '重新开始', action: (): void => { this.openNewGame(); } }
    });
  }

  private openNewGame(): void {
    if (this.filmSeen) {
      this.screen = 'briefing';
    } else {
      this.openFilm('briefing');
    }
  }

  private openFilm(returnTo: SynopsisReturn): void {
    this.synopsisReturn = returnTo;
    this.screen = 'film';
  }

  private openSynopsis(returnTo: SynopsisReturn): void {
    this.synopsisReturn = returnTo;
    this.screen = 'synopsis';
  }

  private finishSynopsis(): void {
    if (!this.filmSeen && (this.screen === 'film' || this.synopsisReturn === 'briefing')) {
      this.filmSeen = true;
      this.slot?.markFilmSeen().catch((): void => {});
    }
    this.screen = this.synopsisReturn;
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
    this.audio?.stopVoice();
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
    this.revealed = 0;
    this.clearTimers();
    this.audio?.stopVoice();
    this.voiceStarted = false;
    this.voiceCompleted = false;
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
    if (!this.introduce(line.speaker)) {
      this.resumeReading();
    }
    if (isEnding(this.progress.node) && this.unlocked !== this.progress.node) {
      this.unlockEnding(this.progress.node);
    }
  }

  private playCurrentVoice(): void {
    this.clearAutoTimer();
    this.voiceStarted = true;
    this.voiceCompleted = false;
    const key = voiceKey(this.progress);
    this.audio?.playVoice(key, (completed: boolean): void => {
      this.voicePlaying = false;
      this.voiceCompleted = completed;
      this.scheduleAuto();
    });
    this.voicePlaying = this.audio?.isVoiceActive() === true;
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
      this.revealed = Math.min(this.revealed + 1, length);
      if (this.revealed === length) {
        this.clearTypeTimer();
        this.scheduleAuto();
      }
    }, 19);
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
    const length = currentLine(this.progress).text.length;
    if (!this.auto || this.screen !== 'chapter' || !this.stageActive() || this.voicePlaying ||
      this.revealed < length || canChoose(this.progress) || this.awaitingEvidence()) {
      return;
    }
    const delay: number = this.voiceCompleted ? 340 : Math.max(650, length * 55);
    this.autoTimer = setTimeout((): void => {
      this.autoTimer = -1;
      this.tapNext();
    }, delay);
  }

  private tapDialogue(): void {
    const now: number = Date.now();
    if (now - this.lastDialogueTap >= DIALOGUE_TAP_INTERVAL) {
      this.lastDialogueTap = now;
      this.tapNext('dialogue');
    }
  }

  private tapNext(source: AdvanceSource = 'control'): void {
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
    if (source !== 'dialogue' && this.revealed < line.text.length) {
      this.revealed = line.text.length;
      this.clearTypeTimer();
      this.scheduleAuto();
      return;
    }
    if (source === 'stage' && this.voicePlaying) {
      return;
    }
    const choicePending: boolean = canChoose(this.progress);
    if (choicePending || this.awaitingEvidence()) {
      if (source === 'dialogue') {
        this.revealed = line.text.length;
        this.clearTypeTimer();
      }
      if (this.voicePlaying && (choicePending || source === 'dialogue')) {
        this.audio?.stopVoice();
      }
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
    if (this.screen !== 'chapter' || !this.stageActive() || (this.landscape && !this.wideBackgrounds)) {
      return;
    }
    if (!this.voiceStarted) {
      this.playCurrentVoice();
    }
    const length = currentLine(this.progress).text.length;
    if (this.revealed < length && this.typeTimer === -1) {
      this.startReveal(length);
    } else if (this.revealed >= length) {
      this.scheduleAuto();
    }
  }

  private showChoices(): boolean {
    return this.asideActor === '' && !this.voicePlaying && canChoose(this.progress) &&
      this.revealed >= currentLine(this.progress).text.length;
  }

  onBackPress(): boolean {
    if (this.screen === 'film') {
      this.screen = 'home';
      return true;
    }
    if (this.screen === 'synopsis') {
      this.synopsisBackRequest++;
      return true;
    }
    if (this.screen === 'briefing') {
      this.goHome();
      return true;
    }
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

  private dualStage(): boolean {
    return actorPresent(this.progress.node, this.progress.line, 'xu') &&
      actorPresent(this.progress.node, this.progress.line, 'ning');
  }

  private columnWidth(wide: boolean, actor: string): string {
    if (wide || this.dualStage()) {
      return wide ? '28%' : '50%';
    }
    return actorPresent(this.progress.node, this.progress.line, actor) ? '100%' : '0%';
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
        .onClick((): void => { this.tapNext('stage'); })
      Row() {
        Stack() {
          if (actorPresent(this.progress.node, this.progress.line, 'xu')) {
            StageActor({
              wide: wide, dual: this.dualStage(),
              actor: 'xu',
              label: '许舟',
              raised: !wide && (this.showChoices() || this.awaitingEvidence()),
              action: this.xuAction, active: this.stageActive(),
              expression: this.xuExpr,
              focused: this.focusActor === 'xu',
              listening: (this.speaking !== '' || this.asideActor !== '') && this.focusActor !== 'xu',
              onTap: () => this.openAside('xu'),
              onHold: () => this.openRole('xu')
            })
          }
        }.width(this.columnWidth(wide, 'xu')).height('100%').clip(true).hitTestBehavior(HitTestMode.None)
        if (wide) {
          Blank().width('44%').hitTestBehavior(HitTestMode.None)
        }
        Stack() {
          if (actorPresent(this.progress.node, this.progress.line, 'ning')) {
            StageActor({
              wide: wide, dual: this.dualStage(),
              actor: 'ning',
              label: '林宁',
              raised: !wide && (this.showChoices() || this.awaitingEvidence()),
              action: this.ningAction, active: this.stageActive(),
              expression: this.ningExpr,
              focused: this.focusActor === 'ning',
              listening: (this.speaking !== '' || this.asideActor !== '') && this.focusActor !== 'ning',
              onTap: () => this.openAside('ning'),
              onHold: () => this.openRole('ning')
            })
          }
        }.width(this.columnWidth(wide, 'ning')).height('100%').clip(true).hitTestBehavior(HitTestMode.None)
      }
      .width('100%').height('82%').alignItems(VerticalAlign.Bottom)
      .hitTestBehavior(HitTestMode.None)
    }
    .width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  private bubbleSpeaker(): string {
    return this.asideActor !== '' ? this.asideActor : this.speaking;
  }

  private dialogueHint(): string {
    if (this.asideActor !== '') {
      return '轻点返回对白';
    }
    if (this.showChoices()) {
      return '选择一个行动';
    }
    if (this.awaitingEvidence() && this.revealed >= currentLine(this.progress).text.length) {
      return this.progress.node === 'prologue' ? '先翻开交接册' : '先查看两份记录';
    }
    if (this.voicePlaying) {
      return '点对白跳过语音';
    }
    return this.auto ? '自动播放中' : '点对白继续';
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

      Row({ space: 10 }) {
        Scroll() {
          Text(this.asideActor === '' ? this.visibleText(currentLine(this.progress)) : this.asideText)
            .fontSize(this.bubbleSpeaker() === '' ? 16 : 17)
            .lineHeight(this.bubbleSpeaker() === '' ? 27 : 30)
            .letterSpacing(0.4)
            .fontColor(this.bubbleSpeaker() === '' ? '#C9D2CE' : PAPER)
            .width('100%').textAlign(TextAlign.Start)
        }
        .layoutWeight(1).constraintSize({ maxHeight: this.bubbleSpeaker() === '' ? 81 : (this.landscape ? 90 : 120) })
        .scrollBar(BarState.Auto)
        .align(Alignment.TopStart)
        if (!this.showChoices() && !this.awaitingEvidence()) {
          Text('›').fontSize(23).fontColor(this.voicePlaying ? '#8D9D98' : ACCENT)
            .hitTestBehavior(HitTestMode.None)
        }
      }
      .width('100%').constraintSize({ maxHeight: 208 })
      .padding({ top: 18, left: 21, right: 17, bottom: 16 })
      .backgroundColor(BUBBLE)
      .border({ width: 1, color: this.bubbleSpeaker() === 'ning' ? '#6396B8AD' : '#59C79B73', radius: 18 })
      .shadow({ radius: 14, color: '#50040C0E', offsetY: 5 })
      .margin({ top: 8 })
      .onClick((): void => { this.tapDialogue(); })

      if (this.bubbleSpeaker() !== '') {
        Row() {
          Text(this.speakerName(this.bubbleSpeaker()))
            .fontSize(12).fontWeight(FontWeight.Medium).fontColor('#182021')
            .padding({ top: 5, bottom: 5, left: 13, right: 13 })
            .backgroundColor(this.bubbleSpeaker() === 'ning' ? LIN_ACCENT : ACCENT).borderRadius(10)
        }
        .width('100%')
        .justifyContent(this.bubbleSpeaker() === 'ning' ? FlexAlign.End : FlexAlign.Start)
        .padding({ left: 69, right: 69 }).margin({ top: this.showChoices() && !this.landscape ? -4 : -14 })
        .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .id('dialogue-bubble')
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private ActionCards() {
    Column({ space: 6 }) {
      Text('你的决定').fontSize(12).fontWeight(FontWeight.Medium).fontColor(ACCENT)
        .width('100%').letterSpacing(1).padding({ left: 4 })
      ForEach(sceneFor(this.progress.node).choices, (choice: Choice, index: number) => {
        Row({ space: 10 }) {
          Column().width(3).height(22).borderRadius(2).backgroundColor('#CA9F77')
          Column({ space: this.landscape ? 2 : 3 }) {
            Text(choice.label).fontSize(this.landscape ? 14 : 15)
              .fontWeight(FontWeight.Medium).fontColor(PAPER).width('100%')
            Text(choice.hint).fontSize(11).lineHeight(this.landscape ? 14 : 16).fontColor('#C3D0C9').width('100%')
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text('›').width(25).height(25).textAlign(TextAlign.Center)
            .fontSize(18).fontColor(ACCENT).backgroundColor('#273D43').borderRadius(8)
        }
        .width('100%').constraintSize({ minHeight: this.landscape ? 44 : 47 })
        .padding({ left: 12, right: 10, top: 5, bottom: 5 })
        .linearGradient({ direction: GradientDirection.Right, colors: [['#FC25383D', 0], ['#F2182A30', 1]] })
        .border({ width: 1, color: '#5F777D70', radius: 13 })
        .stateStyles({ pressed: { .opacity(0.76) } })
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
          .width('100%').height(46)
          .fontSize(15).fontColor(this.readEvidence.includes(evidence.id) ? LIN_ACCENT : PAPER)
          .backgroundColor('#F022363C')
          .border({ width: 1, color: '#66798774', radius: 12 })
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
  private DialogueTool(label: string, id: string, action: () => void) {
    Button(label, { type: ButtonType.Normal })
      .constraintSize({ minWidth: 44 }).height(44).padding({ left: 7, right: 7 })
      .fontSize(12).fontColor('#E5C09A').backgroundColor('#182B30').borderRadius(10)
      .id(id).onClick(action)
  }

  @Builder
  private DialogueControls() {
    Row({ space: 6 }) {
      Text(this.dialogueHint())
        .fontSize(12).fontColor('#BFCAC4').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .height('100%').id('dialogue-next')
        .onClick((): void => { this.tapNext(); })
      Blank()
      if (!this.muted && this.asideActor === '' && this.introActor === '') {
        this.DialogueTool('重听', 'replay-voice', (): void => { this.playCurrentVoice(); })
      }
      this.DialogueTool('记录', 'open-dialogue-log', (): void => { this.openLog(); })
      this.DialogueTool('设置', 'open-playback-settings', (): void => { this.openSettings(); })
    }
    .width('100%').height(50).padding({ left: 7, right: 4 })
    .backgroundColor('#D90D191E').borderRadius(12).margin({ top: 3 })
  }

  @Builder
  private DialogueArea() {
    Column() {
      if (this.asideActor === '' && this.openableDocs().length > 0 &&
        this.revealed >= currentLine(this.progress).text.length) {
        this.EvidenceCards()
      }
      ForEach([this.asideActor !== '' ? 'aside-' + this.asideActor : voiceKey(this.progress)], () => {
        this.Bubble()
      }, (key: string) => key)
      this.DialogueControls()
    }.width('100%').hitTestBehavior(HitTestMode.None)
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
        if (this.notice.length > 0) {
          Text(this.notice).fontSize(12).fontColor(ACCENT)
            .padding({ left: 16, right: 16, bottom: 6 })
        }
        if (this.landscape && this.showChoices()) {
          Row({ space: 14 }) {
            Column() { this.DialogueArea() }.layoutWeight(1).hitTestBehavior(HitTestMode.None)
            Scroll() {
              this.ActionCards()
            }.width('39%').constraintSize({ maxWidth: 360, maxHeight: 230 }).scrollBar(BarState.Auto)
              .id('wide-choices')
          }
          .alignItems(VerticalAlign.Bottom).width('100%').padding({ left: '5%', right: '5%', bottom: 4 })
          .hitTestBehavior(HitTestMode.None)
        } else {
          Column() {
            if (this.showChoices()) {
              this.ActionCards()
            }
            this.DialogueArea()
          }
          .width('100%').padding({ left: this.landscape ? '6%' : 16, right: this.landscape ? '6%' : 16 })
          .hitTestBehavior(HitTestMode.None)
        }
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
      .width('100%').height(44)
      .fontSize(14).fontColor(PAPER).backgroundColor('#22383E')
      .border({ width: 1, color: '#52758277', radius: 12 })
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
          this.SheetButton(this.landscape ? '返回竖屏' : '切换横屏', (): void => {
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
      Text('停播前一小时').fontSize(this.landscape ? 34 : 38).fontWeight(FontWeight.Bold).fontColor(PAPER)
        .margin({ top: 9 }).textAlign(this.landscape ? TextAlign.Start : TextAlign.Center)
      Column().width(34).height(1).backgroundColor('#88E7B27C').margin({ top: 15, bottom: 13 })
      Text('六年前，有一段声音没能播出去。\n今晚，你来决定最后一期节目里会留下什么。')
        .fontSize(14).lineHeight(23).fontColor('#D5DAD2')
        .textAlign(this.landscape ? TextAlign.Start : TextAlign.Center)
    }
    .width('100%').margin({ bottom: 12 })
    .alignItems(this.landscape ? HorizontalAlign.Start : HorizontalAlign.Center)
  }

  @Builder
  private Home() {
    Stack({ alignContent: this.landscape ? Alignment.Start : Alignment.Bottom }) {
      Image($rawfile(this.landscape ? 'bg_wide/studio.jpg' : 'studio.jpg'))
        .width('100%').height('100%').objectFit(ImageFit.Cover)
      Column()
        .width('100%').height('100%')
        .linearGradient(this.landscape ? { direction: GradientDirection.Right, colors: [
          ['#FF0D191E', 0], ['#D40D191E', 0.43], ['#22101D22', 0.92]
        ] } : { direction: GradientDirection.Bottom, colors: [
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
            .fontSize(15).fontColor(PAPER).backgroundColor('#AA1B2D33')
            .border({ width: 1, color: '#64766F', radius: 15 })
            .onClick((): void => { this.confirmNewGame(); })
        } else {
          Button('进入广播站', { type: ButtonType.Normal })
            .width('100%').height(50).borderRadius(15)
            .fontSize(16).fontColor('#241A12').backgroundColor(ACCENT)
            .enabled(this.ready && !this.busy)
            .onClick((): void => { this.confirmNewGame(); })
        }
        Row({ space: 7 }) {
          Text('结局 ' + this.endings.length + ' / 3').fontSize(12).fontColor(DIM)
          Blank()
          Button('看片头', { type: ButtonType.Normal })
            .height(44).padding({ left: 5, right: 5 }).fontSize(12).fontColor(ACCENT).backgroundColor('#00000000')
            .enabled(this.ready && !this.busy).id('open-opening')
            .onClick((): void => { this.openFilm('home'); })
          Button('故事梗概', { type: ButtonType.Normal })
            .padding({ left: 5, right: 5 })
            .height(44).fontSize(12).fontColor(ACCENT).backgroundColor('#00000000')
            .enabled(this.ready && !this.busy).id('open-synopsis')
            .onClick((): void => { this.openSynopsis('home'); })
          if (this.wideBackgrounds) {
            Button(this.landscape ? '切换竖屏' : '切换横屏', { type: ButtonType.Normal })
              .height(38).padding({ left: 8, right: 8 }).fontSize(12).fontColor(ACCENT).backgroundColor('#28000000')
              .onClick((): void => { this.adjustOrientation(!this.landscape); })
          }
        }.width('100%')
        if (this.notice.length > 0) {
          Text(this.notice).fontSize(12).fontColor(ACCENT).textAlign(TextAlign.Center)
        }
      }
      .width(this.landscape ? '53%' : '100%').constraintSize({ maxWidth: 460 })
      .padding({ left: this.landscape ? 34 : 24, right: 24, bottom: this.landscape ? 0 : 24 })
    }
    .width('100%').height('100%').backgroundColor(INK)
  }

  @Builder
  private OpeningBriefing() {
    Stack({ alignContent: Alignment.Center }) {
      Image($rawfile(this.landscape ? 'bg_wide/hall.jpg' : 'hall.jpg'))
        .width('100%').height('100%').objectFit(ImageFit.Cover)
      Column().width('100%').height('100%').backgroundColor('#77091519')
      Scroll() {
        Column({ space: 12 }) {
          Row({ space: 8 }) {
            Circle().width(7).height(7).fill('#D88868')
            Text('校园广播站 · 交接便笺').fontSize(12).fontColor(ACCENT)
            Blank()
            Text(FACTS.powerCut + ' 断电').fontSize(12).fontColor(PAPER)
          }.width('100%')
          Text('事故原因　＿＿＿＿').fontSize(25).fontWeight(FontWeight.Bold).fontColor(PAPER)
            .width('100%').id('opening-hook')
          Text('你是今晚负责交接的实习值班员。六年前的直播突然断线，这一栏空到了今天。许舟带来一卷当晚的原带，林宁也回来了。')
            .fontSize(15).lineHeight(23).fontColor('#D4DCD6').width('100%')
          Text('断电前，听录音、核对记录、问当事人。最后一期该播什么，由你落笔。')
            .fontSize(15).lineHeight(23).fontColor(PAPER).width('100%')
            .padding({ top: 9 }).border({ width: { top: 1 }, color: '#557B8172' })
          Row({ space: 10 }) {
            Button('返回首页', { type: ButtonType.Normal })
              .height(44).fontSize(13).fontColor(PAPER).backgroundColor('#263C43').borderRadius(10)
              .onClick((): void => { this.goHome(); })
            Button('接过钥匙', { type: ButtonType.Normal }).layoutWeight(1)
              .height(44).fontSize(15).fontColor('#241A12').backgroundColor(ACCENT).borderRadius(10)
              .id('accept-briefing').onClick((): void => { this.begin(); })
          }.width('100%')
        }
        .width('100%').padding(this.landscape ? 18 : 22)
        .backgroundColor('#F014252B').borderRadius(17).border({ width: 1, color: '#657E7867' })
      }
      .width(this.landscape ? '74%' : '90%').constraintSize({ maxWidth: 580, maxHeight: '92%' })
      .scrollBar(BarState.Auto).id('opening-briefing')
    }
    .width('100%').height('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.screen === 'film') {
        OpeningFilm({
          landscape: this.landscape, foreground: this.foreground, muted: this.muted,
          onComplete: () => { this.finishSynopsis(); },
          onFailure: () => { this.openSynopsis(this.synopsisReturn); }
        })
      } else if (this.screen === 'synopsis') {
        SynopsisView({
          landscape: this.landscape, foreground: this.foreground, muted: this.muted,
          backRequest: this.synopsisBackRequest,
          onFinish: () => this.finishSynopsis(), onSkip: () => this.finishSynopsis(),
          onCancel: () => { this.screen = this.synopsisReturn; }
        })
      } else if (this.landscape && !this.wideBackgrounds) {
        Column({ space: 18 }) {
          Text('横屏素材准备中，请竖屏游玩')
            .textAlign(TextAlign.Center).fontColor(PAPER).fontSize(18).id('landscape-assets-needed')
          Button('返回竖屏').fontSize(14).height(42)
            .backgroundColor('#284047').fontColor(PAPER)
            .onClick((): void => { this.adjustOrientation(false); })
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      } else if (this.screen === 'chapter') {
        this.Chapter()
      } else if (this.screen === 'briefing') {
        this.OpeningBriefing()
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
