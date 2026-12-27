import { HoboStatus } from '../../data/HoboModels';
import { HoboFormat } from '../../utils/HoboFormat';
import { HoboAvatar } from './HoboAvatar';
import { HoboImageGrid } from './HoboImageGrid';
import { HoboRichText } from './HoboRichText';
import { HoboFont, HoboRadius, HoboSpace } from './HoboCommon';

@Component
export struct HoboStatusCard {
  status: HoboStatus = new HoboStatus();
  @Prop cardVersion: number = 0;
  @StorageLink('hoboFontScale') fontScale: number = 100;
  @StorageLink('hoboAccentColor') accent: string = '#FF8200';
  textOverride: string = '';
  detailMode: boolean = false;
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
  onOpenRetweeted: () => void = () => {
  };
  onOpenRetweetedUser: () => void = () => {
  };
  onOpenRetweetedImage: (index: number) => void = () => {
  };
  onOpenRetweetedVideo: () => void = () => {
  };
  onLike: () => void = () => {
  };
  onComment: () => void = () => {
  };
  onRepost: () => void = () => {
  };
  onFavorite: () => void = () => {
  };
  onExpand: () => void = () => {
  };
  onLongPress: () => void = () => {
  };

  private scaled(base: number): number {
    return base * this.fontScale / 100;
  }

  private hasRetweetedVideo(): boolean {
    const retweeted = this.status.retweeted;
    return retweeted !== null && retweeted.media.streamUrl.length > 0;
  }

  private retweetedCover(): string {
    const retweeted = this.status.retweeted;
    return retweeted === null ? '' : retweeted.media.coverUrl;
  }

  @Builder
  genderBadge() {
    if (this.status.user.gender === 'm') {
      Text('♂')
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .width(16)
        .height(16)
        .textAlign(TextAlign.Center)
        .borderRadius(8)
        .backgroundColor('#4C8DFF')
    } else if (this.status.user.gender === 'f') {
      Text('♀')
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .width(16)
        .height(16)
        .textAlign(TextAlign.Center)
        .borderRadius(8)
        .backgroundColor('#FF7BA9')
    }
  }

  @Builder
  userRow() {
    Row({ space: 10 }) {
      HoboAvatar({
        avatarUrl: this.status.user.avatar,
        sizeValue: 40,
        onOpen: () => {
          this.onOpenUser();
        }
      })
      Column({ space: 3 }) {
        Row({ space: 5 }) {
          Text(this.status.user.screenName)
            .fontSize(this.scaled(HoboFont.NAME))
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: 160 })
            .textAlign(TextAlign.Start)
          this.genderBadge()
          if (this.status.user.verified) {
            Text('V')
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .width(16)
              .height(16)
              .textAlign(TextAlign.Center)
              .borderRadius(8)
              .backgroundColor('#5B7CC4')
          }
        }

        Text(HoboFormat.metaLine(this.status.createdAt, this.status.source, this.status.region))
          .fontSize(this.scaled(HoboFont.META))
          .fontColor($r('app.color.hobo_text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  @Builder
  retweetVideoBlock() {
    if (this.hasRetweetedVideo()) {
      Stack({ alignContent: Alignment.Center }) {
        Image(this.retweetedCover())
          .width('100%')
          .height(150)
          .objectFit(ImageFit.Cover)
          .borderRadius(HoboRadius.MEDIA)
          .backgroundColor($r('app.color.hobo_bg_secondary'))
        Column() {
          Text('▶')
            .fontSize(22)
            .fontColor(Color.White)
            .margin({ left: 3 })
        }
        .width(58)
        .height(58)
        .borderRadius(29)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#4D000000')
        .border({ width: 1, color: '#66FFFFFF' })
      }
      .width('100%')
      .onClick(() => {
        this.onOpenRetweetedVideo();
      })
    }
  }

  @Builder
  retweetBlock() {
    if (this.status.retweeted !== null) {
      Column({ space: 6 }) {
        Text('@' + this.status.retweeted.user.screenName)
          .fontSize(this.scaled(15))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.accent)
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Start)
          .onClick(() => {
            this.onOpenRetweetedUser();
          })
        HoboRichText({
          textHtml: this.status.retweeted.text,
          fontSizeValue: this.scaled(16),
          onOpenLink: (url: string) => {
            this.onOpenLink(url);
          }
        })
        if (this.status.retweeted.pics.length > 0) {
          HoboImageGrid({
            pics: this.status.retweeted.pics,
            onOpen: (index: number) => {
              this.onOpenRetweetedImage(index);
            }
          })
        }
        this.retweetVideoBlock()
      }
      .width('100%')
      .padding(12)
      .borderRadius(HoboRadius.BLOCK)
      .backgroundColor($r('app.color.hobo_bg'))
      .margin({ top: 2 })
      .clip(true)
      .onClick(() => {
        this.onOpenRetweeted();
      })
    }
  }

  @Builder
  videoBlock() {
    if (this.status.media.streamUrl.length > 0) {
      Stack({ alignContent: Alignment.Center }) {
        Image(this.status.media.coverUrl)
          .width('100%')
          .height(150)
          .objectFit(ImageFit.Cover)
          .borderRadius(HoboRadius.MEDIA)
          .backgroundColor($r('app.color.hobo_bg'))
        Column() {
          Text('▶')
            .fontSize(22)
            .fontColor(Color.White)
            .margin({ left: 3 })
        }
        .width(58)
        .height(58)
        .borderRadius(29)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#4D000000')
        .border({ width: 1, color: '#66FFFFFF' })
      }
      .width('100%')
      .onClick(() => {
        this.onOpenVideo();
      })
    }
  }

  @Builder
  actionItem(icon: Resource, active: boolean, label: string, action: () => void) {
    Row({ space: 6 }) {
      SymbolGlyph(icon)
        .fontSize(20)
        .fontColor([active ? this.accent : $r('app.color.hobo_text_secondary')])
      Text(label)
        .fontSize(this.scaled(HoboFont.META))
        .fontColor(active ? this.accent : $r('app.color.hobo_text_secondary'))
    }
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .onClick(action)
  }

  @Builder
  detailAction(icon: Resource, label: string, count: string, active: boolean,
    action: () => void) {
    Row({ space: 7 }) {
      SymbolGlyph(icon)
        .fontSize(21)
        .fontColor([active ? this.accent : $r('app.color.hobo_text')])
      Text(count.length > 0 ? label + ' ' + count : label)
        .fontSize(this.scaled(15))
        .fontColor(active ? this.accent : $r('app.color.hobo_text'))
    }
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .onClick(action)
  }

  @Builder
  detailActionBar() {
    Row() {
      this.detailAction($r('sys.symbol.arrow_2_circlepath'), '转发',
        HoboFormat.compactNumber(this.status.repostsCount), false, () => {
          this.onRepost();
        })
      this.detailAction($r('sys.symbol.ellipsis_message'), '评论',
        HoboFormat.compactNumber(this.status.commentsCount), false, () => {
          this.onComment();
        })
      this.detailAction(this.status.liked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'),
        '赞', HoboFormat.compactNumber(this.status.attitudesCount), this.status.liked, () => {
          this.onLike();
        })
      this.detailAction($r('sys.symbol.bookmark'), '收藏', '', this.status.favorited, () => {
        this.onFavorite();
      })
    }
    .width('100%')
    .height(40)
    .margin({ top: 2 })
  }

  @Builder
  actionBar() {
    if (this.detailMode) {
      this.detailActionBar()
    } else {
      Row() {
        this.actionItem($r('sys.symbol.arrow_2_circlepath'), false,
          HoboFormat.compactNumber(this.status.repostsCount), () => {
            this.onRepost();
          })
        this.actionItem($r('sys.symbol.ellipsis_message'), false,
          HoboFormat.compactNumber(this.status.commentsCount), () => {
            this.onComment();
          })
        this.actionItem(this.status.liked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'),
          this.status.liked, HoboFormat.compactNumber(this.status.attitudesCount), () => {
            this.onLike();
          })
      }
      .width('100%')
      .height(34)
      .margin({ top: 2 })
    }
  }

  build() {
    Column({ space: 10 }) {
      this.userRow()
      HoboRichText({
        textHtml: this.textOverride.length > 0 ? this.textOverride : this.status.text,
        fontSizeValue: this.scaled(HoboFont.BODY),
        copyable: this.detailMode,
        onOpenLink: (url: string) => {
          this.onOpenLink(url);
        }
      })
      if (this.status.isLongText && this.textOverride.length === 0) {
        Text('展开全文')
          .fontSize(this.scaled(HoboFont.META))
          .fontColor(this.accent)
          .onClick(() => {
            this.onExpand();
          })
      }
      if (this.status.pics.length > 0) {
        HoboImageGrid({
          pics: this.status.pics,
          onOpen: (index: number) => {
            this.onOpenImage(index);
          }
        })
      }
      this.videoBlock()
      this.retweetBlock()
      this.actionBar()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(HoboSpace.CARD_PAD)
    .borderRadius(HoboRadius.CARD)
    .backgroundColor($r('app.color.hobo_surface'))
    .clip(true)
    .onClick(() => {
      this.onOpenStatus();
    })
    .gesture(
      LongPressGesture()
        .onAction(() => {
          this.onLongPress();
        })
    )
  }
}
