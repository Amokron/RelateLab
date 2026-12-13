@AnimatableExtend(Image)
function modulateImageLight(amount: number) {
  .colorFilter(new ColorFilter([
    amount, 0, 0, 0, 0,
    0, amount, 0, 0, 0,
    0, 0, amount, 0, 0,
    0, 0, 0, 1, 0
  ]))
}

@Component
export struct StageImage {
  @Prop @Watch('changeSource') source: string = '';
  @Prop @Watch('changeFocus') listening: boolean = false;
  @Prop fadeOutMs: number = 60;
  @Prop fadeInMs: number = 100;
  @Prop dimBrightness: number = 0.60;
  @Prop testId: string = '';

  @State private visibleSource: string = '';
  @State private imageBrightness: number = 1;
  @State private focusBrightness: number = 1;
  private mounted: boolean = false;
  private fading: boolean = false;

  aboutToAppear(): void {
    this.visibleSource = this.source;
    this.focusBrightness = this.listening ? 0.55 : 1;
    this.mounted = true;
  }

  aboutToDisappear(): void {
    this.mounted = false;
  }

  private changeFocus(): void {
    if (!this.mounted) {
      return;
    }
    this.getUIContext().animateTo({ duration: 260, curve: Curve.EaseInOut }, (): void => {
      this.focusBrightness = this.listening ? 0.55 : 1;
    });
  }

  private changeSource(): void {
    if (!this.mounted || this.fading || this.visibleSource === this.source) {
      return;
    }
    this.fading = true;
    this.getUIContext().animateTo({
      duration: this.fadeOutMs,
      curve: Curve.EaseIn,
      onFinish: (): void => { this.revealSource(); }
    }, (): void => {
      this.imageBrightness = this.dimBrightness;
    });
  }

  private revealSource(): void {
    if (!this.mounted) {
      return;
    }
    // Change the single image at its dimmest point, using the latest request.
    this.visibleSource = this.source;
    this.getUIContext().animateTo({
      duration: this.fadeInMs,
      curve: Curve.EaseOut,
      onFinish: (): void => {
        this.fading = false;
        this.changeSource();
      }
    }, (): void => {
      this.imageBrightness = 1;
    });
  }

  build() {
    Image($rawfile(this.visibleSource))
      .width('100%').height('100%').objectFit(ImageFit.Cover)
      .syncLoad(true).draggable(false)
      .modulateImageLight(this.imageBrightness * this.focusBrightness)
      .id(this.testId).hitTestBehavior(HitTestMode.None)
  }
}
