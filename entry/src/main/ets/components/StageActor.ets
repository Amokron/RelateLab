import type { ActorAction, Expression } from '../game/Performance';
import { emotionSymbol, fallbackMotion } from '../game/Performance';
import { PortraitLayers } from './PortraitLayers';
import { StageImage } from './StageImage';

@Component
export struct StageActor {
  @Prop actor: string = '';
  @Prop label: string = '';
  @Prop portrait: string = '';
  @Prop aligned: boolean = false;
  @Prop @Watch('onCoverChange') active: boolean = true;
  @Prop @Watch('changeAction') action: ActorAction = 'steady';
  @Prop @Watch('expressionChanged') expression: Expression = 'neutral';
  @Prop focused: boolean = false;
  @Prop listening: boolean = false;
  onTap: () => boolean = (): boolean => false;
  onHold: () => void = (): void => {};

  @State private breath: number = 1;
  @State private attention: number = 1;
  @State private symbol: string = '';
  @State private symbolScale: number = 0.6;
  @State private symbolOpacity: number = 0;
  @State private motion: ActorAction = 'steady';
  private symbolTimer: number = -1;
  private attentionTimer: number = -1;
  private motionTimer: number = -1;

  aboutToAppear(): void {
    this.expressionChanged();
    this.changeAction();
  }

  aboutToDisappear(): void {
    clearTimeout(this.symbolTimer);
    clearTimeout(this.attentionTimer);
    clearTimeout(this.motionTimer);
  }

  private onCoverChange(): void {
    if (!this.active) {
      clearTimeout(this.motionTimer);
      this.motion = 'steady';
    }
  }

  private animateMotion(action: ActorAction, duration: number): void {
    this.getUIContext().animateTo({ duration: duration, curve: Curve.EaseInOut }, (): void => {
      this.motion = action;
    });
  }

  private changeAction(): void {
    clearTimeout(this.motionTimer);
    const action = fallbackMotion(this.action);
    if (!this.active || action === 'steady') {
      this.animateMotion('steady', 400);
      return;
    }
    this.animateMotion(action, action === 'lean' ? 240 : (action === 'recoil' ? 160 : 300));
    this.motionTimer = setTimeout((): void => { this.animateMotion('steady', 400); }, 600);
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
    return this.focused ? 2 * inward : (this.listening ? -2 * inward : 0);
  }

  private motionX(): number {
    const inward = this.actor === 'xu' ? 1 : -1;
    return this.motion === 'lean' ? 10 * inward : (this.motion === 'recoil' ? -8 * inward : 0);
  }

  private motionAngle(): number {
    const inward = this.actor === 'xu' ? 1 : -1;
    return this.motion === 'lean' ? 1.2 * inward : (this.motion === 'turnAway' ? -2 * inward : 0);
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Stack({ alignContent: Alignment.Bottom }) {
        Stack() {
          Stack({ alignContent: Alignment.Bottom }) {
            if (this.aligned) {
              PortraitLayers({
                source: this.portrait, listening: this.listening, active: this.active,
                identity: 'portrait-' + this.actor
              })
            } else {
              StageImage({
                source: this.portrait, listening: this.listening, active: this.active,
                fadeOutMs: 48, fadeInMs: 72, testId: 'portrait-' + this.actor
              })
            }
          }
          .width('100%').height('100%')
          .scale({ x: 1, y: this.breath, centerY: '100%' })
          .animation({ duration: 3600, iterations: -1, playMode: PlayMode.Alternate, curve: Curve.EaseInOut })
          .onAppear((): void => { this.breath = 1.01; })
        }
        .width('100%').height('100%')
        .scale({ x: this.attention * (this.motion === 'recoil' ? 0.99 : 1),
          y: this.attention * (this.motion === 'recoil' ? 0.99 : 1), centerY: '70%' })
        .rotate({ angle: this.motionAngle(), centerY: '70%' })
        .translate({ x: this.motionX() })
        .opacity(this.motion === 'turnAway' ? 0.9 : 1)
      }
      .width('100%').height('100%')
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
    .width('100%').height('100%').clip(true)
    .zIndex(this.focused ? 2 : 1)
    .transition(TransitionEffect.OPACITY.animation({ duration: 260, curve: Curve.EaseInOut }))
    .hitTestBehavior(HitTestMode.None)
  }
}
