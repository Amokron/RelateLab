@AnimatableExtend(Image)
function portraitLight(amount: number) {
  .colorFilter(new ColorFilter([
    amount, 0, 0, 0, 0,
    0, amount, 0, 0, 0,
    0, 0, amount, 0, 0,
    0, 0, 0, 1, 0
  ]))
}

@Component
export struct PortraitLayers {
  @Prop @Watch('retarget') source: string = '';
  @Prop @Watch('settleWhenCovered') active: boolean = true;
  @Prop listening: boolean = false;
  @Prop identity: string = '';
  @State private base: string = '';
  @State private incoming: string = '';
  @State private blend: number = 0;
  private generation: number = 0;

  aboutToAppear(): void {
    this.settle();
  }

  aboutToDisappear(): void {
    this.generation++;
  }

  private settle(): void {
    this.generation++;
    this.base = this.source;
    this.incoming = '';
    this.blend = 0;
  }

  private settleWhenCovered(): void {
    if (!this.active) {
      this.settle();
    }
  }

  private retarget(): void {
    if (!this.active || this.source === this.base) {
      this.settle();
      return;
    }
    if (this.incoming !== '') {
      this.base = this.incoming;
    }
    this.incoming = this.source;
    this.blend = 0;
    const generation = ++this.generation;
    this.getUIContext().animateTo({
      duration: 120, curve: Curve.EaseInOut,
      onFinish: (): void => {
        if (generation === this.generation) {
          this.settle();
        }
      }
    }, (): void => { this.blend = 1; });
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Image($rawfile(this.base))
        .width('100%').height('100%').objectFit(ImageFit.Contain)
        .syncLoad(true).draggable(false)
        .opacity(1 - this.blend)
        .portraitLight(this.listening ? 0.55 : 1).hitTestBehavior(HitTestMode.None)
      if (this.incoming !== '') {
        Image($rawfile(this.incoming))
          .width('100%').height('100%').objectFit(ImageFit.Contain)
          .syncLoad(true).draggable(false)
          .opacity(this.blend)
          .portraitLight(this.listening ? 0.55 : 1).hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%').height('100%')
    .id(this.identity).hitTestBehavior(HitTestMode.None)
  }
}
