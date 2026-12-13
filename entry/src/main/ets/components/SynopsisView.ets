import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { AudioDirector } from '../game/Audio';
import { SYNOPSIS } from '../game/Synopsis';
import type { SynopsisCard } from '../game/Synopsis';

@Component
export struct SynopsisView {
  @Prop landscape: boolean = false;
  @Prop muted: boolean = false;
  @Prop @Watch('foregroundChanged') foreground: boolean = true;
  @Prop @Watch('backRequested') backRequest: number = 0;
  onFinish: () => void = () => {};
  onSkip: () => void = () => {};
  onCancel: () => void = () => {};
  @State private page: number = 0;
  @State private zoom: number = 1;
  private zoomTimer: number = -1;
  private mounted: boolean = false;
  private audio?: AudioDirector;
  private rotationWindow?: window.Window;
  private voiceFiles: string[] = [];

  aboutToAppear(): void {
    this.mounted = true;
    this.zoomTimer = setTimeout((): void => { this.zoom = 1.03; }, 0);
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.followDeviceRotation(context);
    if (!this.muted) {
      this.loadVoices(context);
    }
  }

  aboutToDisappear(): void {
    this.mounted = false;
    clearTimeout(this.zoomTimer);
    this.audio?.stopVoice();
    this.rotationWindow?.setPreferredOrientation(window.Orientation.UNSPECIFIED).catch((): void => {});
  }

  private async followDeviceRotation(context: common.UIAbilityContext): Promise<void> {
    try {
      const mainWindow = await window.getLastWindow(context);
      if (this.mounted && mainWindow.getPreferredOrientation() === window.Orientation.UNSPECIFIED) {
        this.rotationWindow = mainWindow;
        await mainWindow.setPreferredOrientation(window.Orientation.AUTO_ROTATION_RESTRICTED);
      }
    } catch (error) {
      // An unavailable orientation service still leaves the current layout readable.
    }
  }

  private async loadVoices(context: common.UIAbilityContext): Promise<void> {
    try {
      const files = await context.resourceManager.getRawFileList('voice/v4');
      if (this.mounted) {
        this.voiceFiles = files;
        this.audio = new AudioDirector(context);
        this.playPage();
      }
    } catch (error) {
      // The synopsis remains readable without packaged narration.
    }
  }

  private playPage(): void {
    const key = SYNOPSIS[this.page].voiceKey;
    if (this.foreground && this.voiceFiles.includes(key + '.wav')) {
      this.audio?.playVoice(key, (): void => {});
    } else {
      this.audio?.stopVoice();
    }
  }

  private foregroundChanged(): void {
    if (!this.foreground) {
      this.audio?.stopVoice();
    }
  }

  private forward(): void {
    if (this.page === SYNOPSIS.length - 1) {
      this.onFinish();
      return;
    }
    this.page++;
    this.playPage();
  }

  private backRequested(): void {
    if (this.page === 0) {
      this.onCancel();
      return;
    }
    this.page--;
    this.playPage();
  }

  @Builder
  private Card(card: SynopsisCard) {
    Column({ space: 14 }) {
      Text(card.kicker).fontSize(12).fontColor('#E7B27C').letterSpacing(4).id('synopsis-kicker')
      Text(card.text).fontSize(24).lineHeight(40).textAlign(TextAlign.Center).fontColor('#F4EADE')
        .width('100%').maxLines(this.page === SYNOPSIS.length - 1 ? 3 : 2)
        .minFontSize(20).maxFontSize(24).heightAdaptivePolicy(TextHeightAdaptivePolicy.MAX_LINES_FIRST)
        .accessibilityText(card.text).id('synopsis-text')
    }
    .width('100%')
    .transition(TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 10 }))
        .animation({ duration: 220, curve: Curve.EaseOut }), TransitionEffect.IDENTITY))
    .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Image($rawfile('studio.jpg')).width('100%').height('100%').objectFit(ImageFit.Cover).blur(18)
        .scale({ x: this.zoom, y: this.zoom })
        .animation({ duration: 12000, iterations: -1, playMode: PlayMode.Alternate, curve: Curve.EaseInOut })
        .hitTestBehavior(HitTestMode.None)
      Column().width('100%').height('100%').backgroundColor('#E60A1418').hitTestBehavior(HitTestMode.None)
      Column().width('100%').height('100%').onClick((): void => { this.forward(); })
      Column() {
        ForEach([SYNOPSIS[this.page]], (card: SynopsisCard) => {
          this.Card(card)
        }, (card: SynopsisCard) => card.voiceKey)
      }
      .width(this.landscape ? '56%' : '78%').constraintSize({ maxWidth: this.landscape ? 640 : 560 })
      .hitTestBehavior(HitTestMode.None)
      Column() {
        Row() {
          Blank()
          Button('跳过', { type: ButtonType.Normal }).fontSize(13).fontColor('#F4EADE')
            .backgroundColor('#0017252B').height(44).constraintSize({ minWidth: 54 })
            .id('synopsis-skip').onClick((): void => { this.onSkip(); })
        }.width('100%').hitTestBehavior(HitTestMode.None)
        Blank().layoutWeight(1).hitTestBehavior(HitTestMode.None)
        Stack({ alignContent: Alignment.End }) {
          Row({ space: 8 }) {
            ForEach(SYNOPSIS, (card: SynopsisCard, index: number) => {
              Circle().width(6).height(6).fill(index === this.page ? '#E7B27C' : '#4A5B60')
            }, (card: SynopsisCard) => card.voiceKey)
          }.width('100%').justifyContent(FlexAlign.Center)
          if (this.page === SYNOPSIS.length - 1) {
            Text('轻点继续').fontSize(11).fontColor('#9FACA8')
          }
        }.width('100%').height(30).hitTestBehavior(HitTestMode.None)
      }
      .width('100%').height('100%').padding({ left: 18, right: 18, top: 6, bottom: 16 })
      .hitTestBehavior(HitTestMode.None)
    }
    .width('100%').height('100%').clip(true).id('synopsis')
  }
}
