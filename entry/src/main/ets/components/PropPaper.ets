import type { PropDoc, PropRow } from '../game/Props';

@Component
export struct PropPaper {
  @Prop document: PropDoc = { id: '', kind: 'paper', title: '', subtitle: '', table: [], footer: '' };
  @Prop animateOpen: boolean = false;
  onClose: () => void = (): void => {};
  @State private spread: number = 1;
  private paper: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));

  aboutToAppear(): void {
    this.spread = this.animateOpen ? 0.15 : 1;
  }

  private drawPaper(): void {
    const width = this.paper.width;
    const height = this.paper.height;
    this.paper.clearRect(0, 0, width, height);
    this.paper.fillStyle = this.document.id === 'control' ? '#D9DFD7' : '#ECE0C5';
    this.paper.fillRect(0, 0, width, height);
    this.paper.fillStyle = 'rgba(86,71,48,0.08)';
    for (let grain = 0; grain < 180; grain++) {
      this.paper.fillRect(grain * 17.91 % width, grain * 43.13 % height, 1, 0.7);
    }
    this.paper.fillStyle = 'rgba(255,255,255,0.38)';
    const mark = this.document.id === 'control' ? width * 0.28 : width * 0.56;
    this.paper.fillRect(mark, 0, 1, height);
  }

  private close(): void {
    this.getUIContext().animateTo({
      duration: 160, curve: Curve.EaseIn, onFinish: this.onClose
    }, (): void => { this.spread = 0.15; });
  }

  @Builder
  private Cell(label: string, weight: number) {
    Text(label)
      .layoutWeight(weight).fontSize(13).minFontSize(11)
      .fontColor(this.document.id === 'control' ? '#254C67' : '#453827')
      .padding({ left: 5, right: 4, top: 8, bottom: 8 })
      .border({ width: { right: this.document.id === 'control' ? 0.8 : 0 }, color: '#627686' })
  }

  @Builder
  private RowOf(row: PropRow) {
    Row() {
      this.Cell(row.time, 1)
      this.Cell(row.action, 2.15)
      this.Cell(row.signer, 1)
      this.Cell(row.note, 2)
    }.width('100%').border({ width: { bottom: 0.7 }, color: '#967F67' })
  }

  build() {
    Column() {
      Blank().layoutWeight(1)
      Stack({ alignContent: Alignment.TopStart }) {
        Canvas(this.paper).width('100%').height('100%').onReady((): void => { this.drawPaper(); })
          .onAreaChange((): void => { this.drawPaper(); }).hitTestBehavior(HitTestMode.None)
        Column({ space: 9 }) {
          Text(this.document.title).fontSize(23).fontColor('#2E2E25').width('100%')
          Text(this.document.subtitle).fontSize(11).fontColor('#584F3D').width('100%')
          Row() {
            this.Cell('时间', 1)
            this.Cell(this.document.id === 'control' ? '事项' : '操作', 2.15)
            this.Cell(this.document.id === 'control' ? '签字' : '操作人', 1)
            this.Cell('备注', 2)
          }.width('100%').border({ width: { bottom: 1 }, color: '#68655A' })
          ForEach(this.document.table, (row: PropRow) => {
            this.RowOf(row)
          }, (row: PropRow) => row.time)
          Text(this.document.footer)
            .fontSize(13).fontStyle(FontStyle.Italic).fontColor('#5F4940').width('100%')
        }.width('100%').padding(15)
      }
      .width('100%').height(this.document.id === 'control' ? 220 : 248)
      .backgroundColor('#E6DABE')
      .borderRadius(3).clip(true)
      .shadow({ radius: 4 + 13 * this.spread, color: '#88241911', offsetY: 4 })
      .scale({ x: this.spread, y: 1 }).rotate({ angle: -2 * (1 - this.spread) })
      .onAppear((): void => {
        if (this.animateOpen) {
          this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut }, (): void => { this.spread = 1; });
        }
      })
      .id('paper-' + this.document.id)
      Button('返回核对', { type: ButtonType.Normal }).height(45).width('100%')
        .borderRadius(10).backgroundColor('#284047').fontSize(14).fontColor('#F4EADE')
        .margin({ top: 12 }).onClick((): void => { this.close(); })
    }
    .width('100%').height('100%').constraintSize({ maxWidth: 560 })
    .padding({ left: 16, right: 16, bottom: 16 })
  }
}
