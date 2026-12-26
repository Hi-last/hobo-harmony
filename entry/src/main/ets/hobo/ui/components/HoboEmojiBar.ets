@Component
export struct HoboEmojiBar {
  onSelect: (value: string) => void = () => {};
  private emojis: string[] = [
    '😀', '😁', '😂', '🤣', '😊', '😍', '😘', '😎',
    '🤔', '😅', '😭', '😡', '👍', '👎', '👏', '🙏',
    '❤️', '💔', '🎉', '🔥', '🌹', '🍺', '☕', '🐶'
  ];

  build() {
    Scroll() {
      Row({ space: 6 }) {
        ForEach(this.emojis, (emoji: string, index: number) => {
          Text(emoji)
            .fontSize(24)
            .width(38)
            .height(38)
            .textAlign(TextAlign.Center)
            .borderRadius(8)
            .onClick(() => {
              this.onSelect(emoji);
            })
        }, (emoji: string, index: number): string => index.toString())
      }
      .padding({ left: 10, right: 10 })
    }
    .width('100%')
    .height(46)
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .backgroundColor($r('app.color.hobo_bg_secondary'))
  }
}
