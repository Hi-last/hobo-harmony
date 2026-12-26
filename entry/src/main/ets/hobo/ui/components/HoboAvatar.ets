@Component
export struct HoboAvatar {
  avatarUrl: string = '';
  sizeValue: number = 40;
  onOpen: () => void = () => {};

  build() {
    Image(this.avatarUrl)
      .width(this.sizeValue)
      .height(this.sizeValue)
      .borderRadius(this.sizeValue / 2)
      .objectFit(ImageFit.Cover)
      .backgroundColor($r('app.color.hobo_bg_secondary'))
      .alt($r('app.media.startIcon'))
      .onClick(() => {
        this.onOpen();
      })
  }
}
