import { StageImage } from './StageImage';

// A single image slot. A new expression replaces the whole drawing while dimmed.
// No voice callbacks, idle timer or independent facial layers in the chapter.
@Component
export struct PortraitLayers {
  @Prop actor: string = '';
  @Prop source: string = '';
  @Prop identity: string = '';
  @Prop cropped: boolean = false;
  @Prop active: boolean = true;
  @Prop listening: boolean = false;
  @State private portraitSide: number = 0;

  build() {
    Stack() {
      StageImage({
        source: this.source, listening: this.listening, active: this.active,
        fit: ImageFit.Contain, listenerLight: 0.76, dimBrightness: 0.84,
        fadeOutMs: 55, fadeInMs: 135, testId: this.identity
      })
      Column()
        .width(this.portraitSide).height(this.portraitSide)
        .linearGradient({ direction: GradientDirection.Bottom, colors: [
          ['#FFFFFFFF', 0], ['#FFFFFFFF', 0.71], ['#00FFFFFF', 0.97]
        ] })
        .blendMode(BlendMode.DST_IN)
      if (this.cropped) {
        // Keep the centre seam soft when both portrait shots extend past their slots.
        Column()
          .width('100%').height('100%')
          .linearGradient({ direction: this.actor === 'xu' ? GradientDirection.Right : GradientDirection.Left,
            colors: [['#FFFFFFFF', 0], ['#FFFFFFFF', 0.785], ['#00FFFFFF', 0.856]] })
          .blendMode(BlendMode.DST_IN)
      }
    }
    .width('100%').height('100%')
    .blendMode(BlendMode.SRC_OVER, BlendApplyType.OFFSCREEN)
    .onAreaChange((_old: Area, area: Area): void => {
      this.portraitSide = Math.min(Number(area.width), Number(area.height));
    })
    .hitTestBehavior(HitTestMode.None)
  }
}
