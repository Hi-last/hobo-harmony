import { HoboHtmlParser, HoboTextSegment } from '../../data/HoboHtmlText';

@Component
export struct HoboRichText {
  @Prop @Watch('onTextChanged') textHtml: string = '';
  @Prop fontSizeValue: number = 15;
  copyable: boolean = false;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  onOpenLink: (url: string) => void = () => {};
  @State private segments: HoboTextSegment[] = [];

  aboutToAppear(): void {
    this.rebuild();
  }

  onTextChanged(): void {
    this.rebuild();
  }

  private emojiSize(): number {
    return this.fontSizeValue * 1.35;
  }

  private rebuild(): void {
    this.segments = HoboHtmlParser.parse(this.textHtml);
  }

  build() {
    Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
      ForEach(this.segments, (seg: HoboTextSegment, idx: number) => {
        if (seg.kind === 'emoji' && seg.url.length > 0) {
          Image(seg.url)
            .width(this.emojiSize())
            .height(this.emojiSize())
            .objectFit(ImageFit.Contain)
            .margin({ left: 1, right: 1 })
        } else if (seg.text.length > 0) {
          if (seg.kind === 'link' && seg.url.length > 0) {
            Text(seg.text)
              .fontSize(this.fontSizeValue)
              .fontColor(this.accent)
              .lineHeight(this.fontSizeValue * 1.55)
              .wordBreak(WordBreak.BREAK_ALL)
              .constraintSize({ maxWidth: '100%' })
              .onClick(() => {
                this.onOpenLink(seg.url);
              })
          } else {
            Text(seg.text)
              .fontSize(this.fontSizeValue)
              .fontColor($r('app.color.hobo_text'))
              .lineHeight(this.fontSizeValue * 1.55)
              .wordBreak(WordBreak.BREAK_ALL)
              .constraintSize({ maxWidth: '100%' })
          }
        }
      }, (seg: HoboTextSegment, idx: number) => `${idx}-${seg.kind}-${seg.text}`)
    }
    .width('100%')
    .clip(true)
  }
}
