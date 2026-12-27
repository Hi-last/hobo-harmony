import { HoboPic, HoboStatus } from '../../data/HoboModels';
import { HoboFormat } from '../../utils/HoboFormat';
import { HoboAvatar } from './HoboAvatar';
import { HoboRichText } from './HoboRichText';

@Component
export struct HoboWaterfallCard {
  status: HoboStatus = new HoboStatus();
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  onOpenStatus: () => void = () => {
  };
  onOpenUser: () => void = () => {
  };
  onOpenImage: (index: number) => void = () => {
  };
  onOpenVideo: () => void = () => {
  };
  onOpenLink: (url: string) => void = () => {
  };
  onLike: () => void = () => {
  };
  onRepost: () => void = () => {
  };
  onMore: () => void = () => {
  };
  onOpenRetweeted: () => void = () => {
  };
  onOpenRetweetedUser: () => void = () => {
  };
  onOpenRetweetedImage: (index: number) => void = () => {
  };
  onOpenRetweetedVideo: () => void = () => {
  };

  private retweetedPics(): HoboPic[] {
    const retweeted: HoboStatus | null = this.status.retweeted;
    return retweeted === null ? [] : retweeted.pics;
  }

  private retweetedRows(): HoboPic[][] {
    const result: HoboPic[][] = [];
    const pics: HoboPic[] = this.retweetedPics();
    for (let index = 0; index < pics.length && index < 9; index += 3) {
      const row: HoboPic[] = [];
      for (let offset = 0; offset < 3; offset++) {
        const position: number = index + offset;
        if (position < pics.length && position < 9) {
          row.push(pics[position]);
        }
      }
      result.push(row);
    }
    return result;
  }

  private retweetedCover(): string {
    const retweeted: HoboStatus | null = this.status.retweeted;
    return retweeted === null ? '' : retweeted.media.coverUrl;
  }

  private hasRetweetedVideo(): boolean {
    const retweeted: HoboStatus | null = this.status.retweeted;
    return retweeted !== null && retweeted.media.streamUrl.length > 0;
  }

  private cardCoverUrl(): string {
    if (this.status.pics.length > 0) {
      const first = this.status.pics[0];
      return first.large.length > 0 ? first.large : first.url;
    }
    if (this.status.media.coverUrl.length > 0) {
      return this.status.media.coverUrl;
    }
    return '';
  }

  private cardMediaRatio(): number {
    let width: number = 0;
    let height: number = 0;
    if (this.status.pics.length > 0) {
      width = this.status.pics[0].width;
      height = this.status.pics[0].height;
    }
    if (width <= 0 || height <= 0) {
      return 1.3;
    }
    const ratio: number = width / height;
    if (ratio < 0.65) {
      return 0.65;
    }
    if (ratio > 1.6) {
      return 1.6;
    }
    return ratio;
  }

  private cardMediaWidth(): string {
    const ratio: number = this.cardMediaRatio();
    if (ratio >= 1.2) {
      return '100%';
    }
    if (ratio >= 0.9) {
      return '78%';
    }
    return '62%';
  }

  private durationText(raw: number): string {
    let total: number = Math.floor(raw);
    if (total >= 10000) {
      total = Math.floor(total / 1000);
    }
    const minutes: number = Math.floor(total / 60);
    const seconds: number = total % 60;
    return minutes.toString() + ':' + (seconds < 10 ? '0' : '') + seconds.toString();
  }

  @Builder
  waterfallMedia() {
    if (this.cardCoverUrl().length > 0) {
      Stack({ alignContent: Alignment.Center }) {
        Image(this.cardCoverUrl())
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
        if (this.status.media.streamUrl.length > 0) {
          Column() {
            Text('▶')
              .fontSize(16)
              .fontColor(Color.White)
              .margin({ left: 2 })
          }
          .width(34)
          .height(34)
          .borderRadius(17)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#4D000000')

          if (this.status.media.duration > 0) {
            Row() {
              Text(this.durationText(this.status.media.duration))
                .fontSize(10)
                .fontColor(Color.White)
                .backgroundColor('#66000000')
                .borderRadius(6)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.End)
            .alignItems(VerticalAlign.Bottom)
            .padding(6)
            .hitTestBehavior(HitTestMode.None)
          }
        }
      }
      .width(this.cardMediaWidth())
      .aspectRatio(this.cardMediaRatio())
      .borderRadius(10)
      .clip(true)
      .backgroundColor($r('app.color.hobo_bg_secondary'))
      .onClick(() => {
        if (this.status.media.streamUrl.length > 0) {
          this.onOpenVideo();
        } else if (this.status.pics.length > 0) {
          this.onOpenImage(0);
        } else {
          this.onOpenStatus();
        }
      })
    }
  }

  @Builder
  retweetedImageGrid() {
    if (this.retweetedPics().length > 0) {
      Column({ space: 4 }) {
        ForEach(this.retweetedRows(), (row: HoboPic[], rowIndex: number) => {
          Row({ space: 4 }) {
            ForEach(row, (pic: HoboPic, colIndex: number) => {
              Stack({ alignContent: Alignment.Center }) {
                Image(pic.large.length > 0 ? pic.large : pic.url)
                  .width('100%')
                  .height('100%')
                  .objectFit(ImageFit.Cover)
                if (rowIndex * 3 + colIndex === 8 && this.retweetedPics().length > 9) {
                  Column() {
                    Text('+' + (this.retweetedPics().length - 9).toString())
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                  }
                  .width('100%')
                  .height('100%')
                  .justifyContent(FlexAlign.Center)
                  .backgroundColor('#66000000')
                }
              }
              .width('32%')
              .aspectRatio(1)
              .borderRadius(8)
              .clip(true)
              .backgroundColor($r('app.color.hobo_bg_secondary'))
              .onClick(() => {
                this.onOpenRetweetedImage(rowIndex * 3 + colIndex);
              })
            }, (pic: HoboPic, colIndex: number): string => pic.pid + colIndex.toString())
          }
          .width('100%')
        }, (row: HoboPic[], rowIndex: number): string => rowIndex.toString())
      }
      .width('100%')
    }
  }

  @Builder
  retweetedVideoBlock() {
    if (this.hasRetweetedVideo()) {
      Stack({ alignContent: Alignment.Center }) {
        Image(this.retweetedCover())
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
        Column() {
          Text('▶')
            .fontSize(18)
            .fontColor(Color.White)
            .margin({ left: 3 })
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#4D000000')
      }
      .width('100%')
      .aspectRatio(1.4)
      .borderRadius(8)
      .clip(true)
      .backgroundColor($r('app.color.hobo_bg_secondary'))
      .onClick(() => {
        this.onOpenRetweetedVideo();
      })
    }
  }

  @Builder
  retweetedBlock() {
    if (this.status.retweeted !== null) {
      Column({ space: 6 }) {
        Row({ space: 4 }) {
          Text('@' + this.status.retweeted.user.screenName)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.accent)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: 150 })
          if (this.status.retweeted.user.verified) {
            Text('V')
              .fontSize(9)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .width(14)
              .height(14)
              .textAlign(TextAlign.Center)
              .borderRadius(7)
              .backgroundColor('#E8A33D')
          }
        }
        .width('100%')
        .onClick(() => {
          this.onOpenRetweetedUser();
        })

        HoboRichText({
          textHtml: this.status.retweeted.text,
          fontSizeValue: 12,
          onOpenLink: (url: string) => {
            this.onOpenLink(url);
          }
        })
        this.retweetedImageGrid()
        this.retweetedVideoBlock()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(10)
      .borderRadius(12)
      .backgroundColor($r('app.color.hobo_bg'))
      .clip(true)
      .onClick(() => {
        this.onOpenRetweeted();
      })
    }
  }

  @Builder
  waterfallAction(icon: Resource, count: string, active: boolean, action: () => void) {
    Row({ space: 4 }) {
      SymbolGlyph(icon)
        .fontSize(16)
        .fontColor([active ? this.accent : $r('app.color.hobo_text_secondary')])
      if (count.length > 0) {
        Text(count)
          .fontSize(11)
          .fontColor(active ? this.accent : $r('app.color.hobo_text_secondary'))
      }
    }
    .onClick(action)
  }

  @Builder
  waterfallActions() {
    Row() {
      this.waterfallAction($r('sys.symbol.arrow_2_circlepath'),
        HoboFormat.compactNumber(this.status.repostsCount), false, () => {
          this.onRepost();
        })
      this.waterfallAction($r('sys.symbol.ellipsis_message'),
        HoboFormat.compactNumber(this.status.commentsCount), false, () => {
          this.onOpenStatus();
        })
      this.waterfallAction(this.status.liked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'),
        HoboFormat.compactNumber(this.status.attitudesCount), this.status.liked, () => {
          this.onLike();
        })
    }
    .width('100%')
    .height(28)
    .justifyContent(FlexAlign.SpaceBetween)
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        HoboAvatar({
          avatarUrl: this.status.user.avatar,
          sizeValue: 30,
          onOpen: () => {
            this.onOpenUser();
          }
        })
        Column({ space: 2 }) {
          Text(this.status.user.screenName.length > 0 ? this.status.user.screenName : '微博')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
          Text(HoboFormat.metaLine(this.status.createdAt, this.status.source, this.status.region))
            .fontSize(10)
            .fontColor($r('app.color.hobo_text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Start)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Text('…')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.hobo_text_tertiary'))
          .width(22)
          .height(22)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.onMore();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      HoboRichText({
        textHtml: this.status.text.length > 0 ? this.status.text : ' ',
        fontSizeValue: 13,
        onOpenLink: (url: string) => {
          this.onOpenLink(url);
        }
      })

      if (this.status.isLongText) {
        Text('展开全文')
          .fontSize(12)
          .fontColor(this.accent)
          .onClick(() => {
            this.onOpenStatus();
          })
      }

      this.retweetedBlock()
      this.waterfallMedia()
      this.waterfallActions()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(10)
    .borderRadius(16)
    .backgroundColor($r('app.color.hobo_surface'))
    .clip(true)
    .onClick(() => {
      this.onOpenStatus();
    })
  }
}
