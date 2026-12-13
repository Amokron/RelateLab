import type { Expression } from '../game/Performance';
import { emotionSymbol } from '../game/Performance';

@Component
export struct StageActor {
  @Prop actor: string = '';
  @Prop label: string = '';
  @Prop @Watch('portraitChanged') portrait: string = '';
  @Prop @Watch('expressionChanged') expression: Expression = 'neutral';
  @Prop focused: boolean = false;
  @Prop listening: boolean = false;
  onTap: () => boolean = (): boolean => false;
  onHold: () => void = (): void => {};

  @State private front: string = '';
  @State private back: string = '';
  @State private frontOpacity: number = 1;
  @State private breath: number = 1;
  @State private attention: number = 1;
  @State private symbol: string = '';
  @State private symbolScale: number = 0.6;
  @State private symbolOpacity: number = 0;
  private symbolTimer: number = -1;
  private attentionTimer: number = -1;

  aboutToAppear(): void {
    this.front = this.portrait;
    this.back = this.portrait;
    this.expressionChanged();
  }

  aboutToDisappear(): void {
    clearTimeout(this.symbolTimer);
    clearTimeout(this.attentionTimer);
  }

  private portraitChanged(): void {
    if (this.portrait === this.front) {
      return;
    }
    this.back = this.front;
    this.front = this.portrait;
    this.frontOpacity = 0;
    this.getUIContext().animateTo({ duration: 140, curve: Curve.EaseInOut }, (): void => {
      this.frontOpacity = 1;
    });
  }

  private expressionChanged(): void {
    clearTimeout(this.symbolTimer);
    this.symbol = emotionSymbol(this.expression);
    this.symbolOpacity = 0;
    this.symbolScale = 0.6;
    if (this.symbol === '') {
      return;
    }
    this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseInOut }, (): void => {
      this.symbolScale = 1;
      this.symbolOpacity = 1;
    });
    this.symbolTimer = setTimeout((): void => {
      this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseInOut }, (): void => {
        this.symbolOpacity = 0;
      });
    }, 1380);
  }

  private acknowledge(): void {
    if (!this.onTap()) {
      return;
    }
    clearTimeout(this.attentionTimer);
    this.getUIContext().animateTo({ duration: 60, curve: Curve.EaseInOut }, (): void => {
      this.attention = 1.02;
    });
    this.attentionTimer = setTimeout((): void => {
      this.getUIContext().animateTo({ duration: 60, curve: Curve.EaseInOut }, (): void => {
        this.attention = 1;
      });
    }, 60);
  }

  private horizontalNudge(): number {
    const inward = this.actor === 'xu' ? 1 : -1;
    return this.focused ? 6 * inward : (this.listening ? -2 * inward : 0);
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Stack({ alignContent: Alignment.Bottom }) {
        Stack() {
          Stack({ alignContent: Alignment.Bottom }) {
            Image($rawfile(this.back))
              .width('100%').height('100%').objectFit(ImageFit.Cover)
              .draggable(false).hitTestBehavior(HitTestMode.None)
            Image($rawfile(this.front))
              .width('100%').height('100%').objectFit(ImageFit.Cover)
              .draggable(false).opacity(this.frontOpacity).hitTestBehavior(HitTestMode.None)
          }
          .width('100%').height('100%')
          .scale({ x: 1, y: this.breath, centerY: '100%' })
          .animation({ duration: 3600, iterations: -1, playMode: PlayMode.Alternate, curve: Curve.EaseInOut })
          .onAppear((): void => { this.breath = 1.01; })
        }
        .width('100%').height('100%')
        .scale({ x: this.attention, y: this.attention, centerY: '70%' })
      }
      .width('100%').height('100%')
      .opacity(this.listening ? 0.45 : 1)
      .translate({ x: this.horizontalNudge() })
      .animation({ duration: 260, curve: Curve.EaseInOut })
      .hitTestBehavior(HitTestMode.None)

      Text(this.symbol)
        .width(28).height(28).textAlign(TextAlign.Center)
        .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#231910')
        .backgroundColor('#E7B27C').borderRadius(14)
        .scale({ x: this.symbolScale, y: this.symbolScale })
        .opacity(this.symbolOpacity)
        .translate({ x: this.actor === 'xu' ? 28 : -28, y: 4 })
        .hitTestBehavior(HitTestMode.None)

      // Separate the hit target from the full-height bitmap, leaving an area above it to advance.
      Column()
        .width('100%').height('78%')
        .position({ x: 0, y: '22%' })
        .accessibilityText(this.label)
        .id('actor-' + this.actor)
        .hitTestBehavior(HitTestMode.Block)
        .gesture(GestureGroup(GestureMode.Exclusive,
          LongPressGesture({ duration: 500, repeat: false }).onAction((): void => { this.onHold(); }),
          TapGesture().onAction((): void => { this.acknowledge(); })
        ))
    }
    .width('50%').height('100%').clip(true)
    .transition(TransitionEffect.OPACITY.animation({ duration: 260, curve: Curve.EaseInOut }))
    .hitTestBehavior(HitTestMode.None)
  }
}
