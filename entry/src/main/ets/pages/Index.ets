@Entry
@Component
struct Index {
  build() {
    Column({ space: 12 }) {
      Text('RelateLab').fontSize(34).fontColor('#FFD3A5')
      Text('停播前一小时').fontSize(20).fontColor(Color.White)
    }
    .justifyContent(FlexAlign.Center)
    .width('100%').height('100%').backgroundColor('#101D22')
  }
}
