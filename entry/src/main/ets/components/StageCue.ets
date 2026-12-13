@Component
export struct StageCue {
  @Prop cue: string = '';
  @State private progress: number = 0;

  build() {
    Row({ space: 8 }) {
      if (this.cue === 'mark') {
        Stack({ alignContent: Alignment.Start }) {
          Rect().width(27).height(2).fill('#53736E')
          Rect().width(27 * this.progress).height(2).fill('#E7B27C')
        }.width(27).height(14)
        Text('已记下两处时间').fontSize(12).fontColor('#F4EADE')
      } else if (this.cue === 'fader') {
        Stack({ alignContent: Alignment.Center }) {
          Rect().width(2).height(18).fill('#687974')
          Rect().width(12).height(4).radius(2).fill('#E7B27C')
            .translate({ y: -6 + 12 * this.progress })
        }.width(19).height(20)
        Text('推子拉下').fontSize(12).fontColor('#F4EADE')
      } else {
        Circle().width(9).height(9).fill('#E07B65')
          .opacity(this.cue === 'lamp-on' ? 0.2 + this.progress * 0.8 : 1 - 0.7 * this.progress)
        Text(this.cue === 'lamp-on' ? '直播开始' : '直播结束').fontSize(12).fontColor('#F4EADE')
      }
    }
    .padding({ left: 12, right: 12, top: 6, bottom: 6 })
    .backgroundColor('#E6122026').borderRadius(16)
    .id('stage-cue-' + this.cue)
    .hitTestBehavior(HitTestMode.None)
    .onAppear((): void => {
      this.getUIContext().animateTo({ duration: 300, curve: Curve.EaseOut }, (): void => {
        this.progress = 1;
      });
    })
    .transition(TransitionEffect.OPACITY.animation({ duration: 160, curve: Curve.EaseOut }))
  }
}
