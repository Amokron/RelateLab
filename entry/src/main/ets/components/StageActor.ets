import type { ActorAction, Expression } from '../game/Performance';
import { emotionSymbol, portraitFor } from '../game/Performance';
import { PortraitLayers } from './PortraitLayers';

@Component
export struct StageActor {
  @Prop actor: string = '';
  @Prop label: string = '';
  @Prop wide: boolean = false;
  @Prop dual: boolean = false;
  @Prop raised: boolean = false;
  @Prop @Watch('onCoverChange') active: boolean = true;
  @Prop @Watch('changeAction') action: ActorAction = 'steady';
  @Prop @Watch('expressionChanged') expression: Expression = 'neutral';
  @Prop focused: boolean = false;
  @Prop listening: boolean = false;
  onTap: () => boolean = (): boolean => false;
  onHold: () => void = (): void => {};

  @State private lift: number = 0;
  @State private symbolY: number = 4;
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
      clearTimeout(this.attentionTimer);
      clearTimeout(this.symbolTimer);
      this.symbolOpacity = 0;
      this.attention = 1;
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
    const action = this.action;
    if (!this.active || action === 'steady') {
      this.animateMotion('steady', 400);
      return;
    }
    const quick = action === 'recoil' || action === 'pressKey';
    const reach = action === 'handOver' || action === 'turnAway';
    this.animateMotion(action, quick ? 145 : (reach ? 345 : 245));
    this.motionTimer = setTimeout((): void => {
      this.animateMotion('steady', action === 'pressKey' ? 235 : 440);
    }, quick ? 275 : (reach ? 780 : 490));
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

  private framing(): number {
    return this.wide ? 1 : (this.dual ? 1.36 : 0.91);
  }

  private motionX(): number {
    const inward = this.actor === 'xu' ? 1 : -1;
    switch (this.motion) {
      case 'handOver': return 6 * inward;
      case 'pressKey': return 2 * inward;
      case 'lean': return 5 * inward;
      case 'recoil': return -6 * inward;
      case 'withdraw': return -4 * inward;
      case 'turnAway': return -3 * inward;
      default: return 0;
    }
  }

  private motionY(): number {
    if (this.motion === 'pressKey') {
      return 5;
    }
    if (this.motion === 'recoil') {
      return -3;
    }
    return this.motion === 'handOver' || this.motion === 'withdraw' ? 2 : 0;
  }

  private motionAngle(): number {
    const inward = this.actor === 'xu' ? 1 : -1;
    if (this.motion === 'turnAway' || this.motion === 'withdraw') {
      return -1.35 * inward;
    }
    return this.motion === 'lean' || this.motion === 'handOver' ? 1.45 * inward : 0;
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Stack({ alignContent: Alignment.Bottom }) {
        PortraitLayers({
          source: portraitFor(this.actor, this.expression), cropped: this.dual && !this.wide,
          listening: this.listening, active: this.active, actor: this.actor, identity: 'portrait-' + this.actor
        })
        .width('100%').height('100%')
        .scale({ x: this.framing() * this.attention * (this.motion === 'recoil' ? 0.99 : 1),
          y: this.framing() * this.attention * (this.motion === 'recoil' ? 0.99 : 1), centerY: '50%' })
        .rotate({ angle: this.motionAngle(), centerY: '74%' })
        .translate({ x: this.motionX(), y: this.motionY() })
        .opacity(this.motion === 'turnAway' ? 0.9 : 1)
      }
      .width('100%').height('100%')
      .translate({ x: this.horizontalNudge(), y: this.raised ? -this.lift : 0 })
      .animation({ duration: 260, curve: Curve.EaseInOut })
      .hitTestBehavior(HitTestMode.None)

      Text(this.symbol)
        .width(28).height(28).textAlign(TextAlign.Center)
        .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#231910')
        .backgroundColor('#E7B27C').borderRadius(14)
        .scale({ x: this.symbolScale, y: this.symbolScale })
        .opacity(this.symbolOpacity)
        .translate({ x: (this.actor === 'xu' ? 1 : -1) * (this.wide ? 36 : (this.dual ? 50 : 68)), y: this.symbolY - (this.raised ? this.lift : 0) })
        .hitTestBehavior(HitTestMode.None)

      // Separate the hit target from the full-height bitmap, leaving an area above it to advance.
      Column()
        .width(this.wide || this.dual ? '100%' : '75%').height(this.wide ? '78%' : '70%')
        .position({ x: this.wide || this.dual ? 0 : '12.5%', y: this.wide ? '22%' : (this.raised ? '4%' : '16%') })
        .accessibilityText(this.label)
        .id('actor-' + this.actor)
        .hitTestBehavior(HitTestMode.Block)
        .gesture(GestureGroup(GestureMode.Exclusive,
          LongPressGesture({ duration: 500, repeat: false }).onAction((): void => { this.onHold(); }),
          TapGesture().onAction((): void => { this.acknowledge(); })
        ))
    }
    .width('100%').height('100%').clip(true)
    .onAreaChange((_old: Area, area: Area): void => {
      const w = Number(area.width);
      const h = Number(area.height);
      const top = Math.max(0, (h - Math.min(w, h) * this.framing()) / 2);
      this.lift = Math.min(top * 0.84, h * 0.175);
      this.symbolY = Math.max(4, top - 14);
    })
    .zIndex(this.focused ? 2 : 1)
    .transition(TransitionEffect.asymmetric(TransitionEffect.OPACITY.animation({ duration: 230, curve: Curve.EaseOut }),
      TransitionEffect.IDENTITY))
    .hitTestBehavior(HitTestMode.None)
  }
}
