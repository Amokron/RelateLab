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
  @Prop @Watch('coverChanged') active: boolean = true;
  @Prop @Watch('shotChanged') shot: string = '';
  @Prop fadeOutMs: number = 60;
  @Prop fadeInMs: number = 100;
  @Prop dimBrightness: number = 0.60;
  @Prop fit: ImageFit = ImageFit.Cover;
  @Prop listenerLight: number = 0.55;
  @Prop testId: string = '';

  @State private visibleSource: string = '';
  @State private imageBrightness: number = 1;
  @State private focusBrightness: number = 1;
  @State private zoom: number = 1;
  private mounted: boolean = false;
  private generation: number = 0;
  private zoomTimer: number = -1;

  aboutToAppear(): void {
    this.visibleSource = this.source;
    this.focusBrightness = this.listening ? this.listenerLight : 1;
    this.mounted = true;
  }

  aboutToDisappear(): void {
    this.mounted = false;
    clearTimeout(this.zoomTimer);
    this.generation++;
  }

  private shotChanged(): void {
    clearTimeout(this.zoomTimer);
    this.zoom = 1;
    if (this.shot !== '') {
      this.zoomTimer = setTimeout((): void => { this.zoom = 1.035; }, 0);
    }
  }

  private coverChanged(): void {
    if (!this.active) {
      this.generation++;
      this.visibleSource = this.source;
      this.imageBrightness = 1;
    }
  }

  private changeFocus(): void {
    if (!this.mounted) {
      return;
    }
    this.getUIContext().animateTo({ duration: 260, curve: Curve.EaseInOut }, (): void => {
      this.focusBrightness = this.listening ? this.listenerLight : 1;
    });
  }

  private changeSource(): void {
    if (!this.mounted) {
      return;
    }
    const generation = ++this.generation;
    if (!this.active || this.visibleSource === this.source) {
      this.visibleSource = this.source;
      this.imageBrightness = 1;
      return;
    }
    this.getUIContext().animateTo({
      duration: this.fadeOutMs,
      curve: Curve.EaseIn,
      onFinish: (): void => {
        if (generation === this.generation) {
          this.revealSource();
        }
      }
    }, (): void => {
      this.imageBrightness = this.dimBrightness;
    });
  }

  private revealSource(): void {
    if (!this.mounted) {
      return;
    }
    this.visibleSource = this.source;
    this.getUIContext().animateTo({
      duration: this.fadeInMs, curve: Curve.EaseOut
    }, (): void => {
      this.imageBrightness = 1;
    });
  }

  build() {
    Stack() {
      Image($rawfile(this.visibleSource))
        .width('100%').height('100%').objectFit(this.fit)
        .syncLoad(true).draggable(false)
        .modulateImageLight(this.imageBrightness * this.focusBrightness)
        .hitTestBehavior(HitTestMode.None)
    }
      .width('100%').height('100%')
      .scale({ x: this.zoom, y: this.zoom })
      .animation({ duration: 14000, iterations: this.shot === '' ? 1 : -1, playMode: PlayMode.Alternate,
        curve: Curve.EaseInOut })
      .onAppear((): void => { this.shotChanged(); })
      .id(this.testId).hitTestBehavior(HitTestMode.None)
  }
}
