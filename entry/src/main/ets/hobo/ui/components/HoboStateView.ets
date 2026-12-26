@Component
export struct HoboStateView {
  loading: boolean = false;
  errorMessage: string = '';
  emptyText: ResourceStr = $r('app.string.hobo_empty');
  onRetry: () => void = () => {};

  build() {
    Column({ space: 12 }) {
      if (this.loading) {
        LoadingProgress()
          .width(30)
          .height(30)
          .color($r('app.color.hobo_accent'))
        Text($r('app.string.hobo_loading'))
          .fontSize(13)
          .fontColor($r('app.color.hobo_text_secondary'))
      } else if (this.errorMessage.length > 0) {
        Text('加载失败')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.hobo_text'))
        Text(this.errorMessage)
          .fontSize(12)
          .fontColor($r('app.color.hobo_text_secondary'))
          .textAlign(TextAlign.Center)
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Button($r('app.string.hobo_retry'))
          .fontSize(13)
          .height(36)
          .borderRadius(18)
          .backgroundColor($r('app.color.hobo_surface'))
          .fontColor($r('app.color.hobo_accent'))
          .onClick(() => {
            this.onRetry();
          })
      } else {
        Text(this.emptyText)
          .fontSize(14)
          .fontColor($r('app.color.hobo_text_secondary'))
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .padding(24)
  }
}
