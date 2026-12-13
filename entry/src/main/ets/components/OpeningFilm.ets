@Component
export struct OpeningFilm {
  @Prop landscape: boolean = false;
  @Prop muted: boolean = false;
  @Prop @Watch('visibilityChanged') foreground: boolean = true;
  onComplete: () => void = (): void => {};
  onFailure: () => void = (): void => {};

  private controller: VideoController = new VideoController();
  @State private paused: boolean = false;
  private ready: boolean = false;
  private closed: boolean = false;

  aboutToDisappear(): void {
    this.closed = true;
    this.controller.stop();
  }

  private visibilityChanged(): void {
    if (this.closed || !this.ready) {
      return;
    }
    if (this.foreground && !this.paused) {
      this.controller.start();
    } else {
      this.controller.pause();
    }
  }

  private close(failed: boolean): void {
    if (this.closed) {
      return;
    }
    this.closed = true;
    if (failed) {
      this.onFailure();
    } else {
      this.onComplete();
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Video({
        src: $rawfile(this.landscape ? 'opening_wide.mp4' : 'opening.mp4'),
        controller: this.controller
      })
        .width('100%').height('100%').objectFit(ImageFit.Contain)
        .controls(false).autoPlay(false).muted(this.muted)
        .onPrepared((): void => {
          this.ready = true;
          this.visibilityChanged();
        })
        .onFinish((): void => { this.close(false); })
        .onError((): void => { this.close(true); })
        .id('opening-video')

      Row({ space: 8 }) {
        Button(this.paused ? '播放' : '暂停')
          .height(40).fontSize(13).fontColor('#FFF3DA').backgroundColor('#9C07151B')
          .id('opening-pause')
          .onClick((): void => {
            this.paused = !this.paused;
            this.visibilityChanged();
          })
        Button('跳过')
          .height(40).fontSize(13).fontColor('#FFD399').backgroundColor('#9C07151B')
          .id('opening-skip')
          .onClick((): void => { this.close(false); })
      }
      .padding({ top: 12, right: 16 })
    }
    .width('100%').height('100%').backgroundColor('#030B10')
  }
}
